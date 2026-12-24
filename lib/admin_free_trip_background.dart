import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'admin_module_ui.dart' show AdminDialogHeader, AdminFields, adminTitlePadding;
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'banner_calendar_field.dart';
import 'core/admin_friendly_error.dart';
import 'core/supabase_client.dart';
import 'core/admin_zone_clock.dart';

const freeTripBackgroundStyles = <(String, String, String)>[
  ('blue', 'Azul', 'El de siempre, con el regalo.'),
  ('christmas', 'Navidad', 'Luces, nieve, pinos y el pasajero con gorro.'),
  ('image', 'Mi imagen', 'Una foto o diseño tuyo. Medida ideal: 1280 × 400 px.'),
];

/// null = se puede guardar.
String? validateFreeTripBackground({
  required String style,
  required bool hasImage,
  DateTime? start,
  DateTime? end,
}) {
  if (style == 'image' && !hasImage) return 'Sube la imagen del fondo.';
  if (start != null && end != null && !start.isBefore(end)) {
    return 'La fecha de fin debe ser posterior a la de inicio.';
  }
  return null;
}

/// El último día elegido cuenta completo: el fondo se quita al empezar el siguiente.
DateTime? freeTripBackgroundEnd(DateTime? day) =>
    day == null ? null : DateTime(day.year, day.month, day.day + 1);

/// Fondo de la barra «Tu próximo viaje es gratis» del Inicio, por zona y entorno.
class AdminFreeTripBackgroundDialog extends StatefulWidget {
  final String channel;
  final String zoneId;
  const AdminFreeTripBackgroundDialog(
      {super.key, required this.channel, required this.zoneId});

  @override
  State<AdminFreeTripBackgroundDialog> createState() =>
      _AdminFreeTripBackgroundDialogState();
}

class _AdminFreeTripBackgroundDialogState
    extends State<AdminFreeTripBackgroundDialog> {
  bool _loading = true, _saving = false, _loaded = false;
  String? _error;
  String _style = 'blue';
  String _imageUrl = '';
  Uint8List? _bytes;
  String _filename = '';
  DateTime? _start, _end;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final raw = await supabase.rpc('admin_free_trip_background_get_v1',
          params: {'p_zone_id': widget.zoneId, 'p_channel': widget.channel});
      if (!mounted) return;
      final row = raw is Map ? raw : const {};
      final end = zoneParse(row['ends_at']);
      setState(() {
        _style = row['style']?.toString() ?? 'blue';
        _imageUrl = row['image_url']?.toString() ?? '';
        _start = zoneParse(row['starts_at']);
        _end = end?.subtract(const Duration(minutes: 1));
        _loaded = true;
      });
    } catch (error) {
      if (mounted) setState(() => _error = friendlyError(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pick() async {
    try {
      final file = await ImagePicker().pickImage(
          source: ImageSource.gallery, maxWidth: 1600, imageQuality: 86);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        if (bytes.lengthInBytes > 5 * 1024 * 1024) {
          _error = 'La imagen debe pesar menos de 5 MB.';
        } else {
          _bytes = bytes;
          _filename = file.name.toLowerCase();
          _error = null;
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'No pudimos cargar la imagen. Inténtalo otra vez.');
      }
    }
  }

  Future<void> _save() async {
    final end = freeTripBackgroundEnd(_end);
    final error = validateFreeTripBackground(
        style: _style,
        hasImage: _bytes != null || _imageUrl.startsWith('https://'),
        start: _start,
        end: end);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_style == 'image' && _bytes != null) {
        final ext = _filename.endsWith('.png')
            ? 'png'
            : _filename.endsWith('.webp')
                ? 'webp'
                : 'jpg';
        final path =
            '${widget.channel}/${widget.zoneId}/viaje-gratis-${DateTime.now().microsecondsSinceEpoch}.$ext';
        final bucket = supabase.storage.from('express-landing-banners');
        await bucket.uploadBinary(path, _bytes!,
            fileOptions: FileOptions(
                contentType: ext == 'jpg' ? 'image/jpeg' : 'image/$ext',
                upsert: false));
        _imageUrl = bucket.getPublicUrl(path);
        _bytes = null;
      }
      await supabase.rpc('admin_free_trip_background_save_v1', params: {
        'p_zone_id': widget.zoneId,
        'p_channel': widget.channel,
        'p_style': _style,
        'p_image_url': _style == 'image' ? _imageUrl : null,
        'p_starts_at': _start == null ? null : zoneInstant(_start!).toIso8601String(),
        'p_ends_at': end == null ? null : zoneInstant(end).toIso8601String(),
      });
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = friendlyError(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_saving,
        child: AlertDialog(
          titlePadding: adminTitlePadding(context), title: AdminDialogHeader(busy: _saving, child: const Text('Fondo de «Tu próximo viaje es gratis»')),
          content: SizedBox(
            width: 512,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      'Se ve en el Inicio del pasajero cuando ganó un viaje gratis, en esta zona y en ${widget.channel == 'production' ? 'Producción' : 'Pruebas'}.'),
                  const SizedBox(height: 10),
                  if (_loading) const LinearProgressIndicator(),
                  if (_loaded) ...[
                    for (final (key, name, help) in freeTripBackgroundStyles)
                      ListTile(
                        key: ValueKey('fondo-$key'),
                        contentPadding: EdgeInsets.zero,
                        enabled: !_saving,
                        leading: Icon(_style == key
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off),
                        title: Text(name),
                        subtitle: _style == key ? Text(help) : null,
                        onTap: () => setState(() {
                          _style = key;
                          _error = null;
                        }),
                      ),
                    if (_style == 'image') ...[
                      if (_bytes != null || _imageUrl.isNotEmpty)
                        AspectRatio(
                          aspectRatio: 354 / 112,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: _bytes != null
                                ? Image.memory(_bytes!, fit: BoxFit.cover)
                                : Image.network(_imageUrl,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => const Icon(
                                        Icons.broken_image_outlined)),
                          ),
                        ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: _saving ? null : _pick,
                        icon: const Icon(Icons.add_photo_alternate_outlined),
                        label: Text(_bytes != null || _imageUrl.isNotEmpty
                            ? 'Cambiar imagen'
                            : 'Subir imagen'),
                      ),
                    ],
                    if (_style != 'blue') ...[
                      const SizedBox(height: 14),
                      AdminFields([
                        BannerCalendarField(
                            label: 'Desde (opcional)',
                            value: _start,
                            onChanged: (value) => setState(() => _start = value)),
                        BannerCalendarField(
                            label: 'Hasta, incluido (opcional)',
                            value: _end,
                            onChanged: (value) => setState(() => _end = value)),
                      ]),
                      const SizedBox(height: 6),
                      const Text('Fuera de esas fechas se ve el azul.'),
                    ],
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(_error!,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error)),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: _saving ? null : () => Navigator.pop(context, false),
                child: const Text('Cancelar')),
            if (!_loaded && !_loading)
              FilledButton(onPressed: _load, child: const Text('Reintentar'))
            else
              FilledButton(
                  onPressed: _saving || !_loaded ? null : _save,
                  child: Text(_saving ? 'Guardando…' : 'Guardar')),
          ],
        ),
      );
}
