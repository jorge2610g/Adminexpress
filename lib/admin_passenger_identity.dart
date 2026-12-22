import 'package:flutter/material.dart';

import 'core/admin_friendly_error.dart';
import 'core/supabase_client.dart';

/// Documentos de identidad de un pasajero (carnet, selfie y foto comparada) para la ficha de Clientes.
/// Solo lo ve la administración; el pasajero nunca ve sus datos. Nunca bloquea al pasajero: aquí solo se
/// aprueba a mano o se le vuelve a pedir. Desde el 2026-12-22 la app nueva pide solo una selfie (sin carnet), que
/// queda como foto de perfil. Si el pasajero la cambia y no se parece a la anterior, se revisa aquí.
Future<void> showAdminPassengerIdentity(
  BuildContext context, {
  required String userId,
  required String name,
  bool readOnly = false,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760, maxHeight: 760),
        child: AdminPassengerIdentity(userId: userId, name: name, readOnly: readOnly),
      ),
    ),
  );
}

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

class AdminPassengerIdentity extends StatefulWidget {
  const AdminPassengerIdentity({
    super.key,
    required this.userId,
    required this.name,
    this.readOnly = false,
  });

  final String userId;
  final String name;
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
      for (final key in ['front_path', 'back_path', 'selfie_path', 'reference_path', 'pending_photo_path']) {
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

  /// Foto nueva del Perfil: aprobarla la pone como foto de perfil y como referencia.
  Future<void> _reviewPhoto(bool approve) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final res = await supabase.functions.invoke(
        'passenger-photo-check',
        body: {'action': 'review', 'user_id': widget.userId, 'approve': approve},
      );
      final data = res.data;
      if (data is! Map || data['ok'] != true) throw StateError('No se pudo guardar');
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

  Widget _field(String label, String value) => SizedBox(
        width: 220,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF667085))),
            const SizedBox(height: 2),
            Text(value.isEmpty ? '—' : value,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          ],
        ),
      );

  Widget _photo(String label, String key) {
    final url = _urls[key];
    return SizedBox(
      width: 220,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF667085))),
          const SizedBox(height: 4),
          Container(
            height: 150,
            decoration: BoxDecoration(
              color: const Color(0xFFF2F4F7),
              borderRadius: BorderRadius.circular(10),
            ),
            clipBehavior: Clip.antiAlias,
            alignment: Alignment.center,
            child: url == null
                ? const Text('Sin foto', style: TextStyle(color: Color(0xFF667085)))
                : InkWell(
                    onTap: () => showDialog<void>(
                      context: context,
                      builder: (_) => Dialog(child: InteractiveViewer(child: Image.network(url))),
                    ),
                    child: Image.network(url, fit: BoxFit.cover, width: 220, height: 150,
                        errorBuilder: (_, __, ___) => const Text('No se pudo cargar')),
                  ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final exists = data?['exists'] == true;
    final status = data?['status']?.toString();
    final reasons = (data?['reasons'] as List?)?.map((e) => e.toString()).toList() ?? const <String>[];
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Text('Documentos de ${widget.name}',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            ),
            IconButton(
              tooltip: 'Cerrar',
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close),
            ),
          ]),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(_error!, style: const TextStyle(color: Color(0xFFB42318))),
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : !exists
                    ? Center(
                        child: Text(data?['enabled'] == true
                            ? 'Este cliente todavía no se tomó su foto.'
                            : 'Todavía no hay documentos. La verificación está apagada en el panel.'),
                      )
                    : SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(spacing: 16, runSpacing: 12, children: [
                              _field('Estado', passengerIdentityStatusLabel(status)),
                              _field('Nombre en el carnet', data?['read_full_name']?.toString() ?? ''),
                              _field('Tipo de documento', data?['document_type']?.toString() ?? ''),
                              _field('Número', data?['document_number']?.toString() ?? ''),
                              _field('Nacimiento', _date(data?['birth_date'])),
                              _field('Emisión', _date(data?['issue_date'])),
                              _field('Vencimiento',
                                  '${_date(data?['expiry_date'])}${data?['expired'] == true ? ' (vencido)' : ''}'),
                              _field('Subido / aceptó términos', _date(data?['consent_at'])),
                              _field('Versión de términos', data?['consent_version']?.toString() ?? ''),
                              _field('Última selfie', _date(data?['last_selfie_on'])),
                              _field('Verificado', _date(data?['verified_at'])),
                              _field('Parecido de cara',
                                  data?['similarity'] == null ? '' : '${((double.tryParse('${data?['similarity']}') ?? 0) * 100).round()} %'),
                            ]),
                            if (reasons.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              for (final reason in reasons)
                                Text('• ${passengerIdentityReasonLabel(reason)}',
                                    style: const TextStyle(color: Color(0xFFB54708))),
                            ],
                            if (data?['pending_photo_path'] != null) ...[
                              const SizedBox(height: 16),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFFBEB),
                                  border: Border.all(color: const Color(0xFFFDE68A)),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Foto de perfil nueva por revisar',
                                        style: TextStyle(fontWeight: FontWeight.w800)),
                                    const SizedBox(height: 4),
                                    const Text(
                                      'Es una persona real, pero no se parece a su foto anterior. Compárala con la foto verificada.',
                                      style: TextStyle(fontSize: 12, color: Color(0xFF667085)),
                                    ),
                                    const SizedBox(height: 10),
                                    Wrap(spacing: 16, runSpacing: 12, children: [
                                      _photo('Foto nueva', 'pending_photo_path'),
                                      _photo('Foto verificada', 'reference_path'),
                                    ]),
                                    if (!widget.readOnly) ...[
                                      const SizedBox(height: 12),
                                      Wrap(spacing: 10, runSpacing: 8, children: [
                                        FilledButton(
                                          onPressed: _saving ? null : () => _reviewPhoto(true),
                                          child: const Text('Aprobar foto nueva'),
                                        ),
                                        OutlinedButton(
                                          onPressed: _saving ? null : () => _reviewPhoto(false),
                                          child: const Text('Rechazar foto nueva'),
                                        ),
                                      ]),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),
                            Wrap(spacing: 16, runSpacing: 12, children: [
                              _photo('Carnet, frente', 'front_path'),
                              _photo('Carnet, reverso', 'back_path'),
                              _photo('Selfie comparada', 'selfie_path'),
                              _photo('Foto verificada de referencia', 'reference_path'),
                            ]),
                          ],
                        ),
                      ),
          ),
          if (exists && !widget.readOnly) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 10, runSpacing: 8, children: [
              FilledButton(
                onPressed: _saving || status == 'approved' ? null : () => _set('approve'),
                child: const Text('Aprobar'),
              ),
              OutlinedButton(
                onPressed: _saving ? null : () => _set('retry'),
                child: const Text('Pedir de nuevo'),
              ),
            ]),
          ],
        ],
      ),
    );
  }
}

/// Aviso en Clientes: fotos de perfil nuevas que no se parecen a la anterior. No ocupa espacio si no hay ninguna.
class AdminPassengerPhotoReviews extends StatefulWidget {
  const AdminPassengerPhotoReviews({super.key, required this.channel, this.readOnly = false, this.fetch});

  final String channel;
  final bool readOnly;

  /// Solo para pruebas: reemplaza la consulta.
  final Future<Object?> Function(String channel)? fetch;

  @override
  State<AdminPassengerPhotoReviews> createState() => _AdminPassengerPhotoReviewsState();
}

class _AdminPassengerPhotoReviewsState extends State<AdminPassengerPhotoReviews> {
  List<Map<String, dynamic>> _rows = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(AdminPassengerPhotoReviews oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.channel != widget.channel) _load();
  }

  Future<void> _load() async {
    final channel = widget.channel;
    try {
      final raw = await (widget.fetch?.call(channel) ??
          supabase.rpc('admin_passenger_photo_pending_v1', params: {'p_channel': channel}));
      if (!mounted || channel != widget.channel) return;
      setState(() => _rows = [
            for (final row in raw is List ? raw : const [])
              if (row is Map) Map<String, dynamic>.from(row),
          ]);
    } catch (_) {
      // Sin aviso: la ficha del cliente igual muestra la foto por revisar.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_rows.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        border: Border.all(color: const Color(0xFFFDE68A)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Fotos de clientes por revisar: ${_rows.length}',
              style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final row in _rows)
              ActionChip(
                avatar: const Icon(Icons.face_rounded, size: 18),
                label: Text((row['name']?.toString().trim().isNotEmpty ?? false) ? row['name'].toString() : 'Cliente'),
                onPressed: () async {
                  await showAdminPassengerIdentity(
                    context,
                    userId: row['user_id'].toString(),
                    name: row['name']?.toString() ?? 'Cliente',
                    readOnly: widget.readOnly,
                  );
                  if (mounted) _load();
                },
              ),
          ]),
        ],
      ),
    );
  }
}
