import 'package:flutter/material.dart';

import 'core/admin_friendly_error.dart';
import 'core/supabase_client.dart';

/// Interruptor, límite e historial de «Varios mototaxis a la vez».
/// Apagado por defecto. Con la función encendida, un pasajero con un viaje activo
/// puede pedir otro en Moto Express o Moto Plus pagándolo antes por QR.
class AdminExtraMotoTripsCard extends StatefulWidget {
  const AdminExtraMotoTripsCard({super.key, required this.channel});

  final String channel;

  @override
  State<AdminExtraMotoTripsCard> createState() => _AdminExtraMotoTripsCardState();
}

class _AdminExtraMotoTripsCardState extends State<AdminExtraMotoTripsCard> {
  bool _loading = true;
  bool _saving = false;
  bool _enabled = false;
  int _max = 3;
  bool _previewOnly = true;
  Map<String, dynamic> _summary = const {};
  List<Map<String, dynamic>> _rows = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AdminExtraMotoTripsCard old) {
    super.didUpdateWidget(old);
    if (old.channel != widget.channel) _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final raw = await supabase.rpc(
        'admin_extra_moto_trips_v1',
        params: {'p_channel': widget.channel, 'p_limit': 50},
      );
      final data = Map<String, dynamic>.from(raw as Map);
      if (!mounted) return;
      setState(() {
        _enabled = data['enabled'] == true;
        _max = (data['max'] as num?)?.toInt() ?? 3;
        _previewOnly = data['preview_only'] != false;
        _summary = Map<String, dynamic>.from((data['summary'] as Map?) ?? const {});
        _rows = ((data['rows'] as List?) ?? const [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo cargar los viajes adicionales: ${friendlyError(e)}')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save({bool? enabled, int? max, bool? previewOnly}) async {
    setState(() => _saving = true);
    try {
      final raw = await supabase.rpc('admin_extra_moto_trips_set_v1', params: {
        'p_enabled': enabled ?? _enabled,
        'p_max': max ?? _max,
        'p_preview_only': previewOnly ?? _previewOnly,
      });
      final data = Map<String, dynamic>.from(raw as Map);
      if (mounted) {
        setState(() {
          _enabled = data['enabled'] == true;
          _max = (data['max'] as num?)?.toInt() ?? _max;
          _previewOnly = data['preview_only'] != false;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo guardar: ${friendlyError(e)}')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _date(String? iso) {
    final d = DateTime.tryParse(iso ?? '')?.toLocal();
    if (d == null) return '—';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)} ${two(d.hour)}:${two(d.minute)}';
  }

  String _status(Map<String, dynamic> r) => switch (r['status']) {
        'cancelled' => 'Cancelado',
        'searching' || 'offers_received' => 'Buscando conductor',
        'driver_selected' => 'Con conductor',
        _ => r['status']?.toString() ?? '—',
      };

  String _hold(Map<String, dynamic> r) => switch (r['hold_state']) {
        'held' => 'Pago reservado',
        'released' when r['release_reason'] == 'cancelled' => 'Cancelado: el dinero sigue en su billetera',
        'released' => 'Pago aplicado al viaje',
        _ => 'Sin reserva (cuenta de Prueba)',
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
          const Text('Varios mototaxis a la vez',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          const Text(
            'Deja que un pasajero con un viaje activo pida otro mototaxi (solo Moto Express y Moto Plus, '
            'a precio fijo). El segundo y el tercer viaje se pagan antes por QR de Veripagos; si se '
            'cancelan, el dinero queda en la billetera del pasajero. No se aplican cupones a esos viajes.',
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Función activada'),
            subtitle: const Text('Apagado = nadie puede pedir un segundo viaje mientras tenga otro activo.'),
            value: _enabled,
            onChanged: _loading || _saving ? null : (v) => _save(enabled: v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Solo cuentas de Prueba (Preview)'),
            subtitle: const Text(
              'Encendido = solo las cuentas de Prueba pueden pedir viajes adicionales; '
              'Producción no cambia. Apágalo para abrir la función a todos los pasajeros.',
            ),
            value: _previewOnly,
            onChanged: _loading || _saving ? null : (v) => _save(previewOnly: v),
          ),
          Row(children: [
            const Expanded(child: Text('Máximo de viajes a la vez por pasajero')),
            DropdownButton<int>(
              value: _max.clamp(2, 5),
              items: [for (final v in [2, 3, 4, 5]) DropdownMenuItem(value: v, child: Text('$v'))],
              onChanged: _loading || _saving ? null : (v) => v == null ? null : _save(max: v),
            ),
          ]),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 6, children: [
              Chip(label: Text('${n('total')} viajes adicionales')),
              Chip(label: Text('${n('cancelled')} cancelados')),
              Chip(label: Text('${n('held')} con pago reservado')),
            ]),
            const SizedBox(height: 8),
            if (_rows.isEmpty)
              const Text('Todavía no hay viajes adicionales.')
            else
              for (final r in _rows)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    '${r['name'] ?? 'Pasajero'}'
                    '${(r['phone'] ?? '').toString().isEmpty ? '' : ' · ${r['phone']}'}',
                  ),
                  subtitle: Text(
                    '${_date(r['created_at']?.toString())} · ${r['origin'] ?? ''} · '
                    '${r['category'] == 'motorcycle_comfort' ? 'Moto Plus' : 'Moto Express'} · '
                    '${r['fare'] ?? ''}\n${_hold(r)}',
                  ),
                  isThreeLine: true,
                  trailing: Text(_status(r), style: const TextStyle(fontWeight: FontWeight.w700)),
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
