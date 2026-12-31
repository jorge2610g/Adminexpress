import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'admin_detail_dialogs.dart' show showAdminTripDetail;
import 'admin_module_ui.dart';
import 'core/admin_map_tiles.dart';
import 'core/admin_controls.dart';
import 'admin_people_board.dart';
import 'admin_services_dialogs.dart' show SvChip, SvNote;
import 'admin_services_model.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_friendly_labels.dart';
import 'core/admin_money.dart';
import 'core/supabase_client.dart';

// Pestañas de Alertas solo para el super admin: viajes sospechosos, conductores
// sancionados, sombrillas de Moto Plus y avisos enviados.

/// Motivos de una irregularidad, en español claro para quien revisa.
const Map<String, String> _reasonLabels = {
  'termino_antes_de_lo_previsto': 'Terminó antes de lo previsto',
  'inicio_lejos_del_origen': 'Empezó lejos del punto de origen',
  'fin_lejos_del_destino': 'Terminó lejos del destino',
  'recorrido_mucho_menor_a_la_ruta': 'Recorrió mucho menos que la ruta',
  'velocidad_imposible': 'Velocidad imposible (salto de ubicación)',
  'origen_y_destino_casi_iguales': 'Origen y destino casi iguales',
  'misma_pareja_repetida': 'Mismo pasajero repetido muchas veces',
  'muchos_viajes_cortos_seguidos': 'Muchos viajes cortos seguidos',
  'en_curso_muy_corto':
      'Viaje en curso de menos de 90 segundos con una ruta de más de 500 m',
  'sin_movimiento_gps':
      'El conductor casi no se movió (menos de 100 m) en un viaje de más de 500 m',
  'viaje_historico_muy_corto':
      'Terminó en menos de 5 minutos con una distancia larga (revisión del historial)',
};

String _reasonLabel(String key) {
  final known = _reasonLabels[key];
  if (known != null) return known;
  // Un código nuevo sin traducir no debe verse crudo: se muestra legible.
  final text = key.replaceAll('_', ' ').trim();
  return text.isEmpty ? key : text[0].toUpperCase() + text.substring(1);
}

String _statusLabel(String status) => switch (status) {
      'open' => 'Por revisar',
      'cleared' => 'Descartado',
      'confirmed' => 'Confirmado',
      _ => status,
    };

List<Map<String, dynamic>> _rows(Object? raw) =>
    raw is List ? raw.whereType<Map>().map((x) => Map<String, dynamic>.from(x)).toList() : <Map<String, dynamic>>[];

String _when(Object? raw) {
  final d = serviceDate(raw);
  if (d == null) return '';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
}

/// «Hoy 10:20» o «20/12 14:05».
String _short(Object? raw) {
  final d = serviceDate(raw);
  if (d == null) return '';
  final text = serviceClock(d);
  return text.length == 5 ? 'Hoy $text' : text;
}

/// Redondea a 2 decimales y quita ceros sobrantes (3.1290999999 → 3,13).
String _n(Object? v) {
  final d = v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '');
  if (d == null) return v?.toString() ?? '—';
  return d.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '').replaceAll('.', ',');
}

void _say(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

/// Carga de una pestaña: vuelve a consultar al cambiar la revisión del panel, la ciudad o los datos.
abstract class _AlertsTab extends StatefulWidget {
  const _AlertsTab({super.key, required this.channel, required this.zoneId, required this.revision, required this.canEdit});

  final String channel;
  final String zoneId;
  final int revision;
  final bool canEdit;
}

abstract class _AlertsTabState<W extends _AlertsTab, T> extends State<W> {
  late Future<T> future = load();

  Future<T> load();

  void reload() => setState(() {
        future = load();
      });

  @override
  void didUpdateWidget(covariant W oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision || oldWidget.channel != widget.channel || oldWidget.zoneId != widget.zoneId) {
      future = load();
    }
  }

  Map<String, dynamic> get scope => {'p_zone_id': widget.zoneId, 'p_channel': widget.channel};

  Widget loaded(Widget Function(T data) builder) => FutureBuilder<T>(
        future: future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const AdminModulePage(children: [AdminCard(children: [PeopleSkeleton()])]);
          }
          if (snap.hasError) {
            return AdminModulePage(children: [
              AdminCard(children: [
                SvNote('No se pudo cargar: ${friendlyError(snap.error)}', svRed, Icons.cloud_off_rounded),
                Center(child: TextButton(onPressed: reload, child: const Text('Reintentar'))),
              ]),
            ]);
          }
          return builder(snap.data as T);
        },
      );
}

typedef _Suspects = ({List<Map<String, dynamic>> flags, Map<String, int>? warnings});

/// Viajes marcados por el sistema al completarse (recorrido, tiempo y patrones).
/// Los viajes «por revisar» y «confirmados» no suman al Campeonato Express.
class AdminSuspectTripsTab extends _AlertsTab {
  const AdminSuspectTripsTab({
    super.key,
    required super.channel,
    required super.zoneId,
    required super.revision,
    super.canEdit = true,
    this.onOpenDriver,
    this.onChanged,
    this.canViewTrip = true,
  });

  /// «Ver viaje completo» pide además «Viajes».
  final bool canViewTrip;

  final void Function(String driverId)? onOpenDriver;
  final VoidCallback? onChanged;

  @override
  State<AdminSuspectTripsTab> createState() => _SuspectTripsState();
}

class _SuspectTripsState extends _AlertsTabState<AdminSuspectTripsTab, _Suspects> {
  String _status = 'open';

  @override
  Future<_Suspects> load() async {
    final lists = await Future.wait([
      for (final status in const ['open', 'confirmed', 'cleared'])
        supabase.rpc('admin_trip_integrity_list', params: {...scope, 'p_status': status}).then(_rows),
    ]);
    Map<String, int>? warnings;
    try {
      warnings = {
        for (final d in _rows(await supabase.rpc('admin_driver_integrity_list', params: scope)))
          '${d['driver_id']}': (d['warnings'] as num?)?.toInt() ?? 0,
      };
    } catch (_) {
      warnings = null;
    }
    final flags = [for (final list in lists) ...list]
      ..sort((a, b) => '${b['created_at'] ?? ''}'.compareTo('${a['created_at'] ?? ''}'));
    return (flags: flags, warnings: warnings);
  }

  Future<void> _review(Map<String, dynamic> flag, String decision) async {
    final controller = TextEditingController();
    final confirm = decision == 'confirmed';
    final undo = !confirm && flag['review_status'] == 'confirmed';
    // Volver a confirmar una irregularidad que se había descartado.
    final redo = confirm && flag['review_status'] == 'cleared';
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => _Owns([controller], AlertDialog(
        title: Text(confirm
            ? (redo ? 'Volver a confirmar la irregularidad' : 'Confirmar irregularidad')
            : undo
                ? 'Corregir: el viaje sí fue normal'
                : 'Descartar aviso'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(confirm
                  ? (redo
                      ? 'Si el viaje nunca generó aviso, ahora se le envía al conductor. El viaje vuelve a quedar confirmado como irregular y no suma al campeonato. Si al descartarlo se había levantado una advertencia, vuelve a contarse. Una suspensión no se reaplica sola: si corresponde, aplícala desde las acciones del conductor.'
                      : 'El viaje queda confirmado como irregular y no suma al campeonato. Recién ahora se le envía al conductor el aviso o la sanción que le corresponda según sus avisos anteriores.')
                  : undo
                      ? 'Se deshace la confirmación: el viaje queda como normal, vuelve a sumar al campeonato y se revierte el aviso o la sanción que generó (si se suspendió al conductor, se levanta y se le avisa).'
                      : 'El viaje queda como normal y vuelve a sumar al campeonato. Al conductor no se le notifica nada (solo si tenía una suspensión por este viaje, se le avisa que se levantó).'),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Nota (opcional)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(confirm ? (redo ? 'Sí, confirmar' : 'Confirmar') : undo ? 'Sí, descartar' : 'Descartar')),
        ],
      )),
    );
    // El diálogo libera el control al cerrarse: se lee ahora.
    final note = controller.text.trim();
    if (ok != true || !mounted) return;
    try {
      final result = await supabase.rpc('admin_trip_integrity_review', params: {
        'p_flag_id': flag['id'],
        'p_decision': decision,
        'p_note': note,
      });
      if (!mounted) return;
      reload();
      widget.onChanged?.call();
      final hadAction = flag['action_taken'] != null;
      final action = result is Map ? result['action']?.toString() : null;
      final notified = !hadAction && const {'warning', 'suspension', 'escalation'}.contains(action);
      final confirmText = notified
          ? 'Irregularidad confirmada. Se notificó al conductor.'
          : 'Irregularidad confirmada. No se envió aviso al conductor '
              '(ya estaba suspendido, en revisión o el viaje es antiguo).';
      _say(context,
          confirm
              ? (redo && hadAction ? 'Irregularidad confirmada de nuevo.' : confirmText)
              : undo
                  ? 'Confirmación deshecha: el viaje quedó como normal.'
                  : 'Aviso descartado.');
    } catch (e) {
      if (mounted) _say(context, 'No se pudo guardar: ${friendlyError(e)}');
    }
  }

  Future<void> _showTrail(Map<String, dynamic> flag) async {
    final trail = () async {
      final raw = await supabase.rpc('admin_trip_integrity_trail', params: {'p_flag_id': flag['id']});
      return raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    }();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Recorrido de ${flag['driver_name'] ?? 'conductor'}'),
        content: SizedBox(
          width: 640,
          height: 460,
          child: FutureBuilder<Map<String, dynamic>>(
            future: trail,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snap.hasError) {
                return Text('No se pudo cargar el recorrido: ${friendlyError(snap.error)}');
              }
              return _TrailMap(data: snap.data ?? const {});
            },
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cerrar'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => loaded((data) {
        const tabs = [('open', 'Por revisar'), ('confirmed', 'Confirmado'), ('cleared', 'Descartado'), ('all', 'Todos')];
        bool match(Map f, String s) => s == 'all' || f['review_status'] == s;
        final list = data.flags.where((f) => match(f, _status)).toList();
        return AdminModulePage(children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: CountTabs(
              tabs: [for (final (key, label) in tabs) (key, label, data.flags.where((f) => match(f, key)).length)],
              value: _status,
              onChanged: (v) => setState(() => _status = v),
            ),
          ),
          if (list.isEmpty)
            const AdminCard(children: [PeopleEmpty('Nada en esta lista.', icon: Icons.task_alt_rounded)])
          else
            for (final f in list) _card(f, data.warnings),
          const SvNote(
              'Al marcar «Es irregular» se avisa al conductor y el viaje no suma al campeonato. '
              'Mientras está por revisar tampoco suma. El conductor solo se entera si confirmas la irregularidad.',
              svGray,
              Icons.info_outline_rounded),
        ]);
      });

  Widget _box(String label, String value, String of) => Expanded(
        child: Container(
          constraints: const BoxConstraints(minHeight: 70),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(fontSize: 11.5, color: svGray, fontWeight: FontWeight.w700)),
            Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: svInk)),
            if (of.isNotEmpty) Text(of, style: const TextStyle(fontSize: 11, color: svGray)),
          ]),
        ),
      );

  Widget _card(Map<String, dynamic> f, Map<String, int>? warnings) {
    final high = f['severity'] == 'high';
    final status = '${f['review_status'] ?? ''}';
    final m = f['metrics'] is Map ? Map<String, dynamic>.from(f['metrics'] as Map) : <String, dynamic>{};
    final reasons = [for (final r in (f['reasons'] is List ? f['reasons'] as List : const [])) _reasonLabel('$r')];
    final noTrail = m['sin_recorrido'] == true;
    final extra = <String>[
      if (m['metros_fin_vs_destino'] != null && !noTrail) 'Terminó a ${m['metros_fin_vs_destino']} m del destino',
      if (m['velocidad_maxima_kmh'] is num && (m['velocidad_maxima_kmh'] as num) > 0) 'Velocidad máx. ${_n(m['velocidad_maxima_kmh'])} km/h',
      if (m['velocidad_implicita_kmh'] != null)
        'Velocidad implícita ${_n(m['velocidad_implicita_kmh'])} km/h (${_n(m['km_ruta'])} km en ${_n(m['minutos_reales'])} min)',
      if (noTrail) 'Sin recorrido GPS guardado',
    ];
    final driver = '${f['driver_name'] ?? 'Conductor'}';
    final route = '${friendlyAddress('${f['pickup'] ?? '—'}')} → ${friendlyAddress('${f['destination'] ?? '—'}')}';
    return AdminCard(children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        PersonAvatar(driver),
        const SizedBox(width: 11),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(driver, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: svInk)),
            Text(
                [route, _short(f['completed_at']), adminMoney(f['fare'], f['currency']?.toString())]
                    .where((e) => e.isNotEmpty)
                    .join(' · '),
                style: const TextStyle(fontSize: 12, color: svGray)),
            Text('${friendlyService('${f['service_key'] ?? ''}')} · Pasajero: ${f['passenger_name'] ?? '—'}',
                style: const TextStyle(fontSize: 12, color: svGray)),
          ]),
        ),
        const SizedBox(width: 8),
        Wrap(spacing: 6, runSpacing: 4, alignment: WrapAlignment.end, children: [
          SvChip(_statusLabel(status), status == 'confirmed' ? svRed : status == 'cleared' ? svGray : svAmber),
          SvChip(high ? 'Prioridad alta' : 'Prioridad media', high ? svRed : svAmber),
        ]),
      ]),
      const SizedBox(height: 10),
      Text(reasons.join(' · '), style: const TextStyle(fontWeight: FontWeight.w800, color: svInk)),
      const SizedBox(height: 8),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _box('Duró', m['minutos_reales'] == null ? '—' : '${_n(m['minutos_reales'])} min',
            m['minutos_estimados'] == null ? '' : 'de ${_n(m['minutos_estimados'])} min'),
        const SizedBox(width: 8),
        _box('Recorrió', m['km_recorridos'] == null || noTrail ? '—' : '${_n(m['km_recorridos'])} km',
            m['km_ruta'] == null ? '' : 'de ${_n(m['km_ruta'])} km'),
        if (warnings != null) ...[
          const SizedBox(width: 8),
          _box('Avisos previos', '${warnings['${f['driver_id']}'] ?? 0}', 'de 3'),
        ],
      ]),
      for (final line in [
        if (extra.isNotEmpty) extra.join(' · '),
        if ((f['open_flags_driver'] as num? ?? 0) > 1) 'Este conductor tiene ${f['open_flags_driver']} viajes por revisar.',
        if (svText(f['review_note']).isNotEmpty) 'Nota: ${f['review_note']}',
      ])
        Padding(padding: const EdgeInsets.only(top: 6), child: Text(line, style: const TextStyle(fontSize: 12, color: svGray))),
      const SizedBox(height: 12),
      AdminSmallButtons(child: Wrap(spacing: 8, runSpacing: 8, children: [
        if (widget.canEdit && status == 'open') ...[
          FilledButton.icon(
              onPressed: () => _review(f, 'confirmed'),
              icon: const Icon(Icons.gpp_bad_outlined, size: 18),
              label: const Text('Es irregular')),
          OutlinedButton.icon(
              onPressed: () => _review(f, 'cleared'),
              icon: const Icon(Icons.check_circle_outline, size: 18),
              label: const Text('Fue normal')),
        ],
        if (widget.canEdit && status == 'confirmed')
          OutlinedButton.icon(
              onPressed: () => _review(f, 'cleared'),
              icon: const Icon(Icons.undo, size: 18),
              label: const Text('Descartar (fue un error)')),
        if (widget.canEdit && status == 'cleared')
          OutlinedButton.icon(
              onPressed: () => _review(f, 'confirmed'),
              icon: const Icon(Icons.gpp_bad_outlined, size: 18),
              label: const Text('Volver a confirmar')),
        TextButton.icon(
            onPressed: () => _showTrail(f), icon: const Icon(Icons.map_outlined, size: 18), label: const Text('Ver recorrido')),
        if (widget.canViewTrip) TextButton.icon(
            onPressed: f['trip_id'] == null
                ? null
                : () => showAdminTripDetail(context, f['trip_id'].toString(), channel: widget.channel),
            icon: const Icon(Icons.receipt_long_outlined, size: 18),
            label: const Text('Ver viaje completo')),
        if (widget.onOpenDriver != null && f['driver_id'] != null)
          TextButton.icon(
              onPressed: () => widget.onOpenDriver!('${f['driver_id']}'),
              icon: const Icon(Icons.person_outline_rounded, size: 18),
              label: const Text('Conductor')),
      ])),
    ]);
  }
}

/// Conductores con avisos o suspendidos por irregularidades.
class AdminSanctionedTab extends _AlertsTab {
  const AdminSanctionedTab({
    super.key,
    required super.channel,
    required super.zoneId,
    required super.revision,
    super.canEdit = true,
    this.canDisable = true,
  });

  /// Inhabilitar la cuenta es «Suspender conductores».
  final bool canDisable;

  @override
  State<AdminSanctionedTab> createState() => _SanctionedState();
}

class _SanctionedState extends _AlertsTabState<AdminSanctionedTab, List<Map<String, dynamic>>> {
  @override
  Future<List<Map<String, dynamic>>> load() async => _rows(await supabase.rpc('admin_driver_integrity_list', params: scope));

  Future<void> _driverAction(Map<String, dynamic> d, String action) async {
    final controller = TextEditingController();
    final days = TextEditingController(text: '7');
    final title = switch (action) {
      'suspend_days' => 'Suspender conductor',
      'reset' => 'Reiniciar avisos',
      'lift' => 'Levantar suspensión',
      'disable' => 'Inhabilitar permanentemente',
      _ => 'Acción',
    };
    final text = switch (action) {
      'suspend_days' => 'El conductor no podrá conectarse durante los días que indiques y recibirá un aviso.',
      'reset' => 'Los avisos vuelven a cero y empieza de nuevo el ciclo de 3 avisos.',
      'lift' => 'El conductor podrá conectarse de inmediato.',
      'disable' => 'La cuenta queda suspendida de forma permanente (estado «suspendido»). Puedes revertirlo desde la ficha del conductor.',
      _ => '',
    };
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => _Owns([controller, days], AlertDialog(
        title: Text('$title · ${d['driver_name']}'),
        content: SizedBox(
          width: 420,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(text),
            if (action == 'suspend_days') ...[
              const SizedBox(height: 12),
              TextField(
                controller: days,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Días de suspensión'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Mensaje para el conductor (opcional)'),
              ),
            ],
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(action == 'disable' ? 'Inhabilitar' : 'Confirmar'),
          ),
        ],
      )),
    );
    final note = controller.text.trim(), length = days.text.trim();
    if (ok != true || !mounted) return;
    try {
      if (action == 'disable') {
        await supabase.rpc('admin_set_driver_approval_v2', params: {
          'p_user_id': d['driver_id'],
          'p_status': 'suspended',
          'p_channel': widget.channel,
        });
      } else {
        await supabase.rpc('admin_driver_integrity_action', params: {
          'p_driver_id': d['driver_id'],
          'p_action': action,
          'p_days': action == 'suspend_days' ? int.tryParse(length) : null,
          'p_note': note,
        });
      }
      if (!mounted) return;
      reload();
      _say(context, 'Listo.');
    } catch (e) {
      if (mounted) _say(context, 'No se pudo aplicar: ${friendlyError(e)}');
    }
  }

  Widget _row(Map<String, dynamic> d, {required bool last}) {
    final cycle = (d['cycle'] as num?)?.toInt() ?? 1;
    final suspended = d['suspended'] == true;
    final under = cycle >= 3;
    final disabled = d['approval_status'] == 'suspended';
    final name = svText(d['driver_name']).isEmpty ? 'Conductor' : svText(d['driver_name']);
    final status = under
        ? 'Espera tu decisión'
        : suspended
            ? 'Suspendido hasta ${_when(d['suspended_until'])}'
            : '${cycle == 2 ? 'Segundo' : 'Primer'} ciclo · ${d['warnings']} de 3 avisos';
    final canDisable = widget.canEdit && widget.canDisable && !disabled;
    return AdminRow(
      leading: PersonAvatar(name),
      title: name,
      subtitle: [status, if (disabled) 'Cuenta inhabilitada'].join(' · '),
      last: last,
      buttons: [
        if (under && widget.canEdit && suspended)
          FilledButton(onPressed: () => _driverAction(d, 'lift'), child: const Text('Levantar')),
        if (under && canDisable)
          OutlinedButton(
              style: OutlinedButton.styleFrom(foregroundColor: svRed),
              onPressed: () => _driverAction(d, 'disable'),
              child: const Text('Inhabilitar')),
      ],
      actions: !widget.canEdit
          ? const []
          : [
              PeopleAction(Icons.schedule_rounded, 'Suspender unos días', () => _driverAction(d, 'suspend_days')),
              if (suspended && !under)
                PeopleAction(Icons.lock_open_rounded, 'Levantar suspensión', () => _driverAction(d, 'lift')),
              PeopleAction(Icons.replay_rounded, 'Volver avisos a cero', () => _driverAction(d, 'reset')),
              if (!under && canDisable)
                PeopleAction(Icons.block_rounded, 'Inhabilitar permanentemente', () => _driverAction(d, 'disable'), danger: true),
            ],
    );
  }

  @override
  Widget build(BuildContext context) => loaded((rows) => AdminModulePage(children: [
        AdminCard(children: [
          if (rows.isEmpty) const PeopleEmpty('No hay conductores con avisos ni sanciones.', icon: Icons.task_alt_rounded),
          for (final (i, d) in rows.indexed) _row(d, last: i == rows.length - 1),
        ]),
        const SvNote(
            'Ciclo 1: 3 avisos y 1 día suspendido. Ciclo 2: otros 3 avisos y lo decides tú.', svGray, Icons.info_outline_rounded),
      ]));
}

/// Moto Plus: quién lo usa y los reportes de «no había sombrilla».
class AdminUmbrellaTab extends _AlertsTab {
  const AdminUmbrellaTab({
    super.key,
    required super.channel,
    required super.zoneId,
    required super.revision,
    super.canEdit = true,
  });

  @override
  State<AdminUmbrellaTab> createState() => _UmbrellaState();
}

class _UmbrellaState extends _AlertsTabState<AdminUmbrellaTab, List<Map<String, dynamic>>> {
  @override
  Future<List<Map<String, dynamic>>> load() async => _rows(await supabase.rpc('admin_moto_comfort_reports_v1', params: scope));

  Future<void> _save(String rpc, Map<String, dynamic> params, String done) async {
    try {
      await supabase.rpc(rpc, params: params);
      if (!mounted) return;
      reload();
      _say(context, done);
    } catch (e) {
      if (mounted) _say(context, 'No se pudo guardar: ${friendlyError(e)}');
    }
  }

  void _dismiss(String reportId, bool dismissed) => _save('admin_moto_umbrella_dismiss_v1',
      {'p_report_id': reportId, 'p_dismissed': dismissed},
      dismissed ? 'Reporte descartado: no cuenta como oportunidad.' : 'Reporte restaurado.');

  void _setBlocked(String driverId, bool blocked) => _save('admin_moto_comfort_set_blocked_v1',
      {'p_driver_id': driverId, 'p_blocked': blocked},
      blocked ? 'Moto Plus quitado al conductor.' : 'Moto Plus habilitado de nuevo.');

  Widget _row(Map<String, dynamic> row, {required bool last}) {
    final blocked = row['blocked'] == true;
    final reports = _rows(row['reports']);
    final name = svText(row['name']).isEmpty ? 'Conductor' : svText(row['name']);
    final mode = blocked
        ? 'Inhabilitado: debe contactar a soporte'
        : row['suspended_until'] != null
            ? 'Suspendido hasta mañana 6:00'
            : row['mode'] == 'comfort'
                ? 'Conectado como Plus'
                : 'Express';
    return AdminRow(
      icon: blocked ? Icons.block : Icons.beach_access_outlined,
      color: blocked ? svRed : svBlue,
      title: name,
      subtitle: '${row['comfort_trips'] ?? 0} viajes Moto Plus · ${row['strikes'] ?? 0} de 3 oportunidades usadas · $mode\n'
          '${reports.isEmpty ? 'Sin reportes de «sin sombrilla».' : 'Reportes: ${[
              for (final r in reports) '${_short(r['created_at'])}${r['dismissed'] == true ? ' (descartado)' : ''}'
            ].join(', ')}'}',
      last: last,
      actions: !widget.canEdit
          ? const []
          : [
              for (final r in reports)
                PeopleAction(
                    r['dismissed'] == true ? Icons.restore_rounded : Icons.undo,
                    '${r['dismissed'] == true ? 'Restaurar' : 'Descartar'} reporte del ${_short(r['created_at'])}',
                    () => _dismiss('${r['id']}', r['dismissed'] != true)),
              blocked
                  ? PeopleAction(Icons.replay_rounded, 'Habilitar de nuevo', () => _setBlocked('${row['driver_id']}', false))
                  : PeopleAction(Icons.block_rounded, 'Quitar Moto Plus', () => _setBlocked('${row['driver_id']}', true), danger: true),
            ],
    );
  }

  @override
  Widget build(BuildContext context) => loaded((rows) => AdminModulePage(children: [
        AdminCard(children: [
          if (rows.isEmpty)
            const PeopleEmpty('Todavía no hay conductores en Moto Plus ni reportes.', icon: Icons.beach_access_outlined),
          for (final (i, r) in rows.indexed) _row(r, last: i == rows.length - 1),
        ]),
        const SvNote(
            'Cada día con un reporte de pasajero sin sombrilla gasta una oportunidad (3); con el cuarto queda inhabilitado hasta que soporte lo habilite.',
            svGray,
            Icons.info_outline_rounded),
      ]));
}

/// Avisos personales que el sistema envió a conductores por sus viajes.
class AdminSentNoticesTab extends _AlertsTab {
  const AdminSentNoticesTab({
    super.key,
    required super.channel,
    required super.zoneId,
    required super.revision,
    super.canEdit = true,
  });

  @override
  State<AdminSentNoticesTab> createState() => _SentNoticesState();
}

class _SentNoticesState extends _AlertsTabState<AdminSentNoticesTab, List<Map<String, dynamic>>> {
  String _filter = 'all';

  @override
  Future<List<Map<String, dynamic>>> load() async =>
      _rows(await supabase.rpc('admin_trip_integrity_notifications', params: scope));

  static String _alertLabel(Object? raw) => switch (raw?.toString()) {
        'trip_integrity_warning' => 'Aviso por irregularidad',
        'trip_integrity_suspension' => 'Suspensión',
        'trip_integrity_review' => 'Cuenta en revisión',
        'trip_integrity_cleared' => 'Aviso actualizado',
        _ => 'Alerta automática',
      };

  void _open(Map<String, dynamic> row) => showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(svText(row['title']).isEmpty ? 'Alerta de viaje' : svText(row['title'])),
          content: SizedBox(
            width: 420,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${row['driver_name'] ?? 'Conductor'} · ${_when(row['created_at'])}',
                  style: const TextStyle(fontSize: 12, color: svGray)),
              if (svText(row['body']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(svText(row['body']))),
              if (svText(row['trip_id']).isNotEmpty)
                Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: SelectableText('Viaje: ${row['trip_id']}', style: const TextStyle(fontSize: 11, color: svGray))),
            ]),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cerrar'))],
        ),
      );

  @override
  Widget build(BuildContext context) => loaded((all) {
        final read = all.where((r) => r['is_read'] == true).length;
        final drivers = all.map((r) => r['driver_id']?.toString()).whereType<String>().toSet().length;
        final rows = [
          for (final r in all)
            if (_filter == 'all' || (r['is_read'] == true) == (_filter == 'read')) r,
        ];
        return AdminModulePage(children: [
          AdminFigures([
            ('Enviados', '${all.length}', null),
            ('Leídos', '$read', svGreen),
            ('Sin leer', '${all.length - read}', svAmber),
            ('Conductores avisados', '$drivers', null),
          ]),
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: CountTabs(
              tabs: [('all', 'Todos', all.length), ('unread', 'Sin leer', all.length - read), ('read', 'Leídos', read)],
              value: _filter,
              onChanged: (v) => setState(() => _filter = v),
            ),
          ),
          AdminCard(children: [
            if (rows.isEmpty)
              PeopleEmpty(all.isEmpty ? 'Todavía no hay avisos para conductores en esta ciudad.' : 'No hay avisos en este filtro.',
                  icon: Icons.notifications_none_rounded),
            for (final (i, r) in rows.indexed)
              AdminRow(
                leading: PersonAvatar('${r['driver_name'] ?? 'Conductor'}'),
                title: '${r['driver_name'] ?? 'Conductor'}',
                subtitle: '${_alertLabel(r['alert_kind'])} · ${_short(r['created_at'])}',
                value: r['is_read'] == true ? const SvChip('Leído', svGreen) : const SvChip('Sin leer', svAmber),
                onTap: () => _open(r),
                last: i == rows.length - 1,
              ),
          ]),
          const SvNote(
              'El registro confirma que la alerta quedó en la app. El estado indica si el conductor la leyó; no representa una confirmación de entrega push.',
              svGray,
              Icons.info_outline_rounded),
        ]);
      });
}

/// Mapa con el origen, el destino y el recorrido real del conductor.
class _TrailMap extends StatelessWidget {
  const _TrailMap({required this.data});
  final Map<String, dynamic> data;

  static double? _d(Object? v) =>
      v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '');

  @override
  Widget build(BuildContext context) {
    final points = (data['points'] is List)
        ? (data['points'] as List).whereType<Map>().toList()
        : <Map>[];
    final trip = <LatLng>[];
    final approach = <LatLng>[];
    for (final p in points) {
      final lat = _d(p['lat']);
      final lng = _d(p['lng']);
      if (lat == null || lng == null) continue;
      (p['status'] == 'in_progress' ? trip : approach).add(LatLng(lat, lng));
    }
    final pickup = data['pickup'] is Map ? Map<String, dynamic>.from(data['pickup'] as Map) : <String, dynamic>{};
    final dest = data['destination'] is Map ? Map<String, dynamic>.from(data['destination'] as Map) : <String, dynamic>{};
    final pickupPoint = (_d(pickup['lat']) != null && _d(pickup['lng']) != null)
        ? LatLng(_d(pickup['lat'])!, _d(pickup['lng'])!)
        : null;
    final destPoint = (_d(dest['lat']) != null && _d(dest['lng']) != null)
        ? LatLng(_d(dest['lat'])!, _d(dest['lng'])!)
        : null;
    final all = [...approach, ...trip, if (pickupPoint != null) pickupPoint, if (destPoint != null) destPoint];
    if (all.isEmpty) {
      return const Center(child: Text('Este viaje no tiene recorrido guardado.'));
    }
    final options = all.length >= 2
        ? MapOptions(
            initialCameraFit: CameraFit.bounds(
              bounds: LatLngBounds.fromPoints(all),
              padding: const EdgeInsets.all(48),
              maxZoom: 17,
            ),
          )
        : MapOptions(initialCenter: all.first, initialZoom: 15);
    return Column(children: [
      Expanded(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: FlutterMap(
            options: options,
            children: [
              const AdminMapTiles(),
              PolylineLayer(polylines: [
                if (approach.length >= 2)
                  Polyline(points: approach, strokeWidth: 3, color: const Color(0xFF98A2B3)),
                if (trip.length >= 2)
                  Polyline(points: trip, strokeWidth: 5, color: const Color(0xFF2563EB)),
                if (pickupPoint != null && destPoint != null)
                  Polyline(
                      points: [pickupPoint, destPoint],
                      strokeWidth: 2,
                      color: const Color(0x66D92D20)),
              ]),
              MarkerLayer(markers: [
                if (pickupPoint != null)
                  Marker(
                      point: pickupPoint,
                      width: 36,
                      height: 36,
                      child: const Icon(Icons.trip_origin_rounded,
                          color: Color(0xFF16A34A), size: 30)),
                if (destPoint != null)
                  Marker(
                      point: destPoint,
                      width: 40,
                      height: 40,
                      child: const Icon(Icons.location_on_rounded,
                          color: Color(0xFFD92D20), size: 36)),
                if (trip.isNotEmpty)
                  Marker(
                      point: trip.last,
                      width: 28,
                      height: 28,
                      child: const Icon(Icons.flag_rounded,
                          color: Color(0xFF101828), size: 24)),
              ]),
              const AdminMapAttribution(),
            ],
          ),
        ),
      ),
      const SizedBox(height: 8),
      const Text(
          'Verde: origen · Rojo: destino · Azul: recorrido real con pasajero · Gris: camino hacia el origen · '
          'Línea roja tenue: recta origen–destino · Bandera: dónde terminó',
          style: TextStyle(fontSize: 11, color: Color(0xFF667085))),
    ]);
  }
}

/// Libera los campos de un diálogo cuando este desaparece (no antes: la salida
/// animada todavía los usa).
class _Owns extends StatefulWidget {
  final List<TextEditingController> controllers;
  final Widget child;
  const _Owns(this.controllers, this.child);

  @override
  State<_Owns> createState() => _OwnsState();
}

class _OwnsState extends State<_Owns> {
  @override
  void dispose() {
    for (final c in widget.controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
