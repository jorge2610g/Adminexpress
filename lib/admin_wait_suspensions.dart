import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'admin_module_ui.dart';
import 'admin_rules.dart';
import 'admin_services_dialogs.dart';
import 'admin_services_model.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_ui.dart';
import 'core/admin_zone_clock.dart';
import 'core/supabase_client.dart';

// Suspendidos por cancelar: aceptaron esperar a un conductor lejano y después cancelaron.
// Las filas, su orden y quién puede reactivar los decide el servidor.

typedef WaitSuspensionsLoader = Future<List<dynamic>> Function(String channel);
typedef WaitSuspensionLifter = Future<void> Function(String id, String? note, String channel);

String _two(int v) => v.toString().padLeft(2, '0');

String _dayClock(DateTime at) => '${_two(at.day)}/${_two(at.month)} ${_two(at.hour)}:${_two(at.minute)}';

/// Hasta cuándo dura, o cómo terminó.
String waitSuspensionUntil(Map row, [DateTime? now]) {
  if (row['active'] != true) {
    final lifted = serviceDate(row['lifted_at']);
    if (lifted == null) return 'Suspensión terminada';
    final who = svText(row['lifted_by_name']);
    return 'Reactivada el ${_dayClock(lifted)}${who.isEmpty ? '' : ' por $who'}';
  }
  if (row['requires_admin'] == true) return 'Espera tu revisión';
  final at = serviceDate(row['suspended_until']);
  if (at == null) return 'Suspendida';
  final n = now ?? zoneNow();
  final days = DateTime.utc(at.year, at.month, at.day).difference(DateTime.utc(n.year, n.month, n.day)).inDays;
  final clock = '${_two(at.hour)}:${_two(at.minute)}';
  return days == 0 ? 'Hasta hoy $clock' : days == 1 ? 'Hasta mañana $clock' : 'Hasta ${_dayClock(at)}';
}

class AdminWaitSuspensions extends StatefulWidget {
  const AdminWaitSuspensions({
    super.key,
    required this.channel,
    required this.canLift,
    this.zoneName,
    this.revision = 0,
    this.loader,
    this.lifter,
  });

  final String channel;

  /// El mismo permiso que bloquear cuentas.
  final bool canLift;

  /// Ciudad elegida arriba; sin ella se muestran todas.
  final String? zoneName;
  final int revision;
  final WaitSuspensionsLoader? loader;
  final WaitSuspensionLifter? lifter;

  @override
  State<AdminWaitSuspensions> createState() => _AdminWaitSuspensionsState();
}

class _AdminWaitSuspensionsState extends State<AdminWaitSuspensions> {
  List<Map<String, dynamic>>? _rows;
  Object? _error;

  /// La base todavía no tiene la función.
  bool _missing = false;
  String? _lifting;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AdminWaitSuspensions old) {
    super.didUpdateWidget(old);
    if (old.revision != widget.revision) _load();
  }

  static Future<List<dynamic>> _remote(String channel) async =>
      (await supabase.rpc('admin_wait_suspensions_v1', params: {'p_channel': channel}) as List?) ?? const [];

  static Future<void> _liftRemote(String id, String? note, String channel) =>
      supabase.rpc('admin_lift_wait_suspension_v1', params: {'p_id': id, 'p_note': note, 'p_channel': channel});

  Future<void> _load() async {
    setState(() {
      _error = null;
      _missing = false;
    });
    try {
      final data = await (widget.loader ?? _remote)(widget.channel);
      if (!mounted) return;
      setState(() => _rows = [for (final r in data) Map<String, dynamic>.from(r as Map)]);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (e is PostgrestException && (e.code == 'PGRST202' || e.code == '42883')) {
          _missing = true;
        } else {
          _error = e;
        }
      });
    }
  }

  Future<void> _lift(Map<String, dynamic> row) async {
    var note = '';
    final name = _name(row);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Reactivar a $name'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Podrá volver a pedir viajes desde ahora.'),
            const SizedBox(height: 12),
            TextField(
              onChanged: (v) => note = v,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Nota (opcional)'),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Reactivar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final id = svText(row['id']);
    setState(() => _lifting = id);
    String message = '$name puede volver a pedir.';
    try {
      final text = note.trim();
      await (widget.lifter ?? _liftRemote)(id, text.isEmpty ? null : text, widget.channel);
    } catch (e) {
      message = 'No se pudo reactivar: ${friendlyError(e)}';
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    setState(() => _lifting = null);
    await _load();
  }

  static String _name(Map r) => svText(r['passenger_name']).isEmpty ? 'Sin nombre' : svText(r['passenger_name']);

  Widget _row(Map<String, dynamic> r) {
    final active = r['active'] == true;
    final review = active && r['requires_admin'] == true;
    final km = num.tryParse(svText(r['distance_km']));
    final eta = svText(r['eta_minutes']), elapsed = svText(r['elapsed_minutes']);
    final phone = svText(r['passenger_phone']), zone = svText(r['zone_name']);
    final driver = svText(r['driver_name']), reason = svText(r['cancel_reason']);
    final trip = [
      'Conductor: ${driver.isEmpty ? 'sin nombre' : driver}',
      if (km != null) 'a ${km.toStringAsFixed(1).replaceAll('.', ',')} km',
      if (eta.isNotEmpty) '$eta min avisados',
    ].join(' · ');
    return Container(
      key: ValueKey('wait-${r['id']}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: review ? const Color(0xFFFFF7E6) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: review ? svAmber : const Color(0xFFDDE6F0), width: review ? 1.5 : 1),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(_name(r), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: svInk)),
          SvChip('Vez ${r['occurrence'] ?? 1}', active ? svRed : svGray),
          SvChip(waitSuspensionUntil(r), review ? svAmber : active ? svRed : svGray),
        ]),
        const SizedBox(height: 4),
        Text([phone.isEmpty ? 'Sin teléfono' : phone, if (zone.isNotEmpty) zone].join(' · '),
            style: const TextStyle(fontSize: 12.5, color: adminUiMuted)),
        const SizedBox(height: 6),
        Text(trip, style: const TextStyle(fontSize: 12.5, color: svInk)),
        Text(
            [
              elapsed.isEmpty ? 'Canceló' : 'Canceló al minuto $elapsed',
              reason.isEmpty ? 'sin motivo' : reason,
            ].join(' · '),
            style: const TextStyle(fontSize: 12.5, color: svInk)),
        if (active && widget.canLift)
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: _lifting == null ? () => _lift(r) : null,
              icon: const Icon(Icons.check_rounded, size: 18),
              label: const Text('Reactivar'),
            ),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final zone = widget.zoneName ?? '';
    final rows = _rows
        ?.where((r) => zone.isEmpty || svText(r['zone_name']).isEmpty || svText(r['zone_name']) == zone)
        .toList();
    return AdminModulePage(onRefresh: _load, children: [
      if (_missing)
        const AdminRuleNote('Esta lista estará disponible cuando se actualice la base de datos.',
            icon: Icons.info_outline_rounded)
      else if (_error != null)
        AdminRuleCard(title: 'No se pudo cargar la lista', children: [
          Text(friendlyError(_error)),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
                onPressed: _load, icon: const Icon(Icons.refresh_rounded), label: const Text('Reintentar')),
          ),
        ])
      else if (rows == null)
        const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()))
      else if (rows.isEmpty)
        const Padding(
          padding: EdgeInsets.all(30),
          child: Center(child: Text('No hay suspendidos por cancelar.', style: TextStyle(color: adminUiMuted))),
        )
      else
        ...rows.map(_row),
    ]);
  }
}
