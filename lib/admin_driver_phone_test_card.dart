import 'package:flutter/material.dart';

import 'core/admin_friendly_error.dart';
import 'core/supabase_client.dart';

/// Historial del servicio «Probar mi teléfono» de los conductores. El interruptor está en
/// Conductores › App del conductor. Muestra cada prueba, quién la pidió, cómo se originó y qué respondió.
class AdminDriverPhoneTestCard extends StatefulWidget {
  const AdminDriverPhoneTestCard({super.key, required this.channel, this.zoneId});

  /// Ciudad elegida arriba.
  final String? zoneId;

  final String channel;

  @override
  State<AdminDriverPhoneTestCard> createState() => _AdminDriverPhoneTestCardState();
}

class _AdminDriverPhoneTestCardState extends State<AdminDriverPhoneTestCard> {
  bool _loading = true;
  Map<String, dynamic> _summary = const {};
  List<Map<String, dynamic>> _rows = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AdminDriverPhoneTestCard old) {
    super.didUpdateWidget(old);
    if (old.channel != widget.channel || old.zoneId != widget.zoneId) _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final raw = await supabase.rpc(
        'admin_driver_phone_tests_v1',
        params: {'p_channel': widget.channel, 'p_limit': 50, 'p_zone_id': widget.zoneId},
      );
      final data = Map<String, dynamic>.from(raw as Map);
      if (!mounted) return;
      setState(() {
        _summary = Map<String, dynamic>.from((data['summary'] as Map?) ?? const {});
        _rows = ((data['rows'] as List?) ?? const [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo cargar la prueba de teléfono: ${friendlyError(e)}')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _date(String? iso) {
    final d = DateTime.tryParse(iso ?? '')?.toLocal();
    if (d == null) return '—';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)} ${two(d.hour)}:${two(d.minute)}';
  }

  String _state(Map<String, dynamic> r) => switch (r['state']) {
        'heard' => 'Le llegó y sonó',
        'not_heard' => 'No le llegó o no sonó',
        _ => 'Sin respuesta',
      };

  Color _color(Map<String, dynamic> r) => switch (r['state']) {
        'heard' => const Color(0xFF15803D),
        'not_heard' => const Color(0xFFB91C1C),
        _ => const Color(0xFF64748B),
      };

  @override
  Widget build(BuildContext context) {
    int n(String k) => (_summary[k] as num?)?.toInt() ?? 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Últimas pruebas de teléfono',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          const Text(
            'Máximo 1 cada 30 segundos y 10 al día.',
          ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            Wrap(spacing: 8, runSpacing: 6, children: [
              Chip(label: Text('${n('total')} pruebas')),
              Chip(label: Text('${n('heard')} le llegó y sonó')),
              Chip(label: Text('${n('not_heard')} con problema')),
              Chip(label: Text('${n('no_answer')} sin respuesta')),
            ]),
            const SizedBox(height: 8),
            if (_rows.isEmpty)
              const Text('Todavía no hay pruebas.')
            else
              for (final r in _rows)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    '${r['name'] ?? 'Conductor'}'
                    '${(r['phone'] ?? '').toString().isEmpty ? '' : ' · ${r['phone']}'}',
                  ),
                  subtitle: Text(
                    '${_date(r['created_at']?.toString())} · pedida por el conductor desde la app'
                    '${r['has_push_token'] == true ? '' : ' · sin token de notificaciones'}'
                    '${r['delivery'] == null ? '' : ' · envío: ${r['delivery']}'}',
                  ),
                  trailing: Text(_state(r),
                      style: TextStyle(color: _color(r), fontWeight: FontWeight.w700)),
                ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Actualizar'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
