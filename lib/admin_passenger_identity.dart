import 'package:flutter/material.dart';

import 'core/admin_friendly_error.dart';
import 'core/supabase_client.dart';

String passengerIdentityStatusLabel(String? status) => switch (status) {
      'approved' => 'Aprobado',
      'manual_review' => 'En revisión manual',
      'retry' => 'Se le vuelve a pedir',
      'pending' => 'Procesando',
      _ => 'Sin documentos',
    };

String passengerIdentityReasonLabel(String reason) => switch (reason) {
      'not_identity_document' => 'La foto no parece un documento de identidad',
      'expired' => 'El carnet está vencido',
      'not_bolivian' => 'El carnet no es boliviano',
      'country_unknown' => 'No se pudo saber de qué país es el carnet',
      'name_unreadable' => 'No se pudo leer el nombre',
      'reader_unavailable' => 'El lector no pudo leer el carnet',
      'face_unavailable' => 'No se pudo comparar la cara',
      'face_mismatch' => 'La cara no coincide con el carnet',
      'liveness_failed' => 'La selfie no parece de una persona real',
      'selfie_mismatch' => 'La selfie de hoy no coincide con la foto verificada',
      'selfie_liveness_failed' => 'La selfie de hoy no parece de una persona real',
      'admin_requested_again' => 'La administración pidió los documentos de nuevo',
      _ => reason,
    };

/// Documentos de identidad de un pasajero (carnet, selfie y foto comparada) para la ficha de Clientes.
/// Solo lo ve la administración; el pasajero nunca ve sus datos. Nunca bloquea al pasajero: aquí solo se
/// aprueba a mano o se le vuelve a pedir. Desde el 2026-12-22 la app nueva pide solo una selfie (sin carnet), que
/// queda como foto de perfil. Las fotos del pasajero no se revisan: al tercer
/// intento sin coincidir, la última queda como foto de perfil. Solo los conductores quedan pendientes.
class AdminPassengerIdentity extends StatefulWidget {
  const AdminPassengerIdentity({
    super.key,
    required this.userId,
    this.readOnly = false,
  });

  final String userId;
  final bool readOnly;

  @override
  State<AdminPassengerIdentity> createState() => _AdminPassengerIdentityState();
}

class _AdminPassengerIdentityState extends State<AdminPassengerIdentity> {
  bool _loading = true;
  bool _saving = false;
  String? _error;
  Map<String, dynamic>? _data;
  final Map<String, String> _urls = {};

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
      final raw = await supabase.rpc(
        'admin_passenger_identity_get_v1',
        params: {'p_user': widget.userId},
      );
      final data = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
      final urls = <String, String>{};
      for (final key in ['front_path', 'back_path', 'selfie_path', 'reference_path']) {
        final path = data[key]?.toString();
        if (path == null || path.isEmpty) continue;
        try {
          urls[key] = await supabase.storage
              .from('passenger-verification')
              .createSignedUrl(path, 300);
        } catch (_) {
          // Esa foto no se muestra; las demás sí.
        }
      }
      if (!mounted) return;
      setState(() {
        _data = data;
        _urls
          ..clear()
          ..addAll(urls);
      });
    } catch (error) {
      if (mounted) setState(() => _error = friendlyError(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _set(String action) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final res = await supabase.rpc(
        'admin_passenger_identity_set_v1',
        params: {'p_user': widget.userId, 'p_action': action},
      );
      if (res is Map && res['ok'] != true) {
        throw StateError(res['error']?.toString() ?? 'No se pudo guardar');
      }
      if (action == 'approve') {
        // Deja la selfie aprobada como foto de perfil del pasajero.
        try {
          await supabase.functions.invoke(
            'passenger-identity-run',
            body: {'action': 'finalize', 'user_id': widget.userId},
          );
        } catch (_) {
          // La aprobación ya quedó guardada; la foto de perfil se puede cargar después.
        }
      }
      await _load();
    } catch (error) {
      if (mounted) setState(() => _error = friendlyError(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _date(Object? raw) {
    final text = raw?.toString() ?? '';
    final d = DateTime.tryParse(text);
    if (d == null) return '—';
    final l = d.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(l.day)}/${two(l.month)}/${l.year}';
  }

  /// Dato con la etiqueta arriba (`.ig`).
  Widget _field(String label, String value, double width) => SizedBox(
        width: width,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF667085))),
            Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
          ],
        ),
      );

  /// Tarjeta de foto (`.dc`): la imagen o su icono, y el nombre debajo.
  Widget _photo(String label, String key, double width) {
    final url = _urls[key];
    final icon = ColoredBox(
      color: const Color(0xFFEEF2F7),
      child: Center(
        child: Icon(label.startsWith('Carné') ? Icons.badge_outlined : Icons.person_rounded,
            size: 34, color: url == null ? const Color(0xFFD5DBE7) : const Color(0xFF94A3B8)),
      ),
    );
    return Container(
      width: width,
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFE2E8F0))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              height: 78,
              width: double.infinity,
              child: url == null
                  ? icon
                  : InkWell(
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (_) => Dialog(child: InteractiveViewer(child: Image.network(url))),
                      ),
                      child: Image.network(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => icon),
                    ),
            ),
          ),
          const SizedBox(height: 7),
          Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }

  /// Solo lo que tiene valor: nunca una lista de rayas.
  List<(String, String)> _facts(Map<String, dynamic>? data) {
    final similarity = double.tryParse('${data?['similarity']}');
    final expiry = _date(data?['expiry_date']);
    return [
      ('Parecido de cara', similarity == null ? '' : '${(similarity * 100).round()} %'),
      ('Última selfie', _date(data?['last_selfie_on'])),
      ('Estado', passengerIdentityStatusLabel(data?['status']?.toString())),
      ('Nombre en el carnet', data?['read_full_name']?.toString() ?? ''),
      ('Tipo de documento', data?['document_type']?.toString() ?? ''),
      ('Número', data?['document_number']?.toString() ?? ''),
      ('Nacimiento', _date(data?['birth_date'])),
      ('Emisión', _date(data?['issue_date'])),
      ('Vencimiento', expiry == '—' ? '' : '$expiry${data?['expired'] == true ? ' (vencido)' : ''}'),
      ('Subido / aceptó términos', _date(data?['consent_at'])),
      ('Versión de términos', data?['consent_version']?.toString() ?? ''),
      ('Verificado', _date(data?['verified_at'])),
    ].where((f) => f.$2.isNotEmpty && f.$2 != '—').toList();
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final exists = data?['exists'] == true;
    final status = data?['status']?.toString();
    final reasons = (data?['reasons'] as List?)?.map((e) => e.toString()).toList() ?? const <String>[];
    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(_error!, style: const TextStyle(color: Color(0xFFB42318))),
            ),
          if (_loading)
                const Center(child: CircularProgressIndicator())
          else if (!exists)
                    Center(
                        child: Text(data?['enabled'] == true
                            ? 'Este cliente todavía no se tomó su foto.'
                            : 'Todavía no hay documentos. La verificación está apagada en el panel.'),
                      )
          else
            LayoutBuilder(builder: (context, box) {
              final photoColumns = ((box.maxWidth + 10) / 142).floor().clamp(1, 4);
              final photoWidth = ((box.maxWidth - 10.0 * (photoColumns - 1)) / photoColumns).floorToDouble();
              final columns = box.maxWidth < 450 ? 2 : 4;
              final width = ((box.maxWidth - 14.0 * (columns - 1)) / columns).floorToDouble();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(spacing: 10, runSpacing: 10, children: [
                    _photo('Foto de perfil', 'reference_path', photoWidth),
                    _photo('Selfie', 'selfie_path', photoWidth),
                    _photo('Carné, frente', 'front_path', photoWidth),
                    _photo('Carné, reverso', 'back_path', photoWidth),
                  ]),
                  const SizedBox(height: 13),
                  Wrap(spacing: 14, runSpacing: 11, children: [
                    for (final (label, value) in _facts(data)) _field(label, value, width),
                  ]),
                  if (reasons.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    for (final reason in reasons)
                      Text('• ${passengerIdentityReasonLabel(reason)}',
                          style: const TextStyle(fontSize: 12.5, color: Color(0xFFB54708))),
                  ],
                ],
              );
            }),
          if (exists && !widget.readOnly) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 10, runSpacing: 8, children: [
              FilledButton.icon(
                onPressed: _saving || status == 'approved' ? null : () => _set('approve'),
                icon: const Icon(Icons.check_rounded, size: 18),
                label: const Text('Aprobar'),
              ),
              OutlinedButton(
                onPressed: _saving ? null : () => _set('retry'),
                child: const Text('Pedir de nuevo'),
              ),
            ]),
          ],
        ],
    );
  }
}
