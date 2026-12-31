import 'package:flutter/material.dart';

import 'core/admin_controls.dart';
import 'admin_module_ui.dart';
import 'admin_people_board.dart' show PersonAvatar;
import 'admin_money_common.dart' show MoneyRpc, moneyError, moneyRpc;
import 'admin_services_dialogs.dart' show SvChip;
import 'core/admin_friendly_error.dart';

/// Niveles de conductor (fase 1): Inicio, Pro y Élite, con los últimos 30 días. Solo informa:
/// no cambia quién recibe las solicitudes ni mueve dinero.
const Color _blue = Color(0xFF2563EB);
const Color _muted = Color(0xFF64748B);
const Color _line = Color(0xFFE7ECF3);
const Color _amber = Color(0xFFB45309);
const Color _violet = Color(0xFF7C3AED);

class AdminDriverLevelsRpc {
  static const list = 'admin_driver_levels_v1';
  static const settingsGet = 'admin_driver_level_settings_get_v1';
  static const settingsUpdate = 'admin_driver_level_settings_update_v1';

  static String label(String? level) => switch (level) {
        'elite' => 'Élite',
        'pro' => 'Pro',
        _ => 'Inicio',
      };

  static Color color(String? level) => switch (level) {
        'elite' => _violet,
        'pro' => _blue,
        _ => _muted,
      };

  /// Criterios que le faltan al conductor para el siguiente nivel, en texto corto.
  static List<String> missing(Map<String, dynamic> driver) {
    final criteria = driver['criteria'];
    if (criteria is! List) return const [];
    final out = <String>[];
    for (final c in criteria.whereType<Map>()) {
      if (c['met'] == true) continue;
      final value = c['value'];
      final target = c['target'];
      final unit = c['unit']?.toString() ?? '';
      final higher = c['higher_is_better'] != false;
      out.add(
        '${c['label']}: ${value ?? '—'}${unit == '%' ? ' %' : ''} '
        '(${higher ? 'mínimo' : 'máximo'} $target${unit == '%' ? ' %' : ''})',
      );
    }
    return out;
  }
}

List<Map<String, dynamic>> _rows(Object? v) => v is List
    ? v.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList()
    : const [];

/// Pestañas de la sección: prioridad de solicitudes (la de siempre) y niveles.
class AdminDriverLevelsPage extends StatefulWidget {
  final String channel;
  final String? zoneId;
  final bool canEditSettings;
  final VoidCallback? onOpenPriority;

  const AdminDriverLevelsPage({
    super.key,
    required this.channel,
    required this.zoneId,
    required this.canEditSettings,
    this.onOpenPriority,
    this.showSettings = false,
    this.rpc,
  });

  final MoneyRpc? rpc;

  /// Mostrar las reglas aunque no se puedan cambiar (operador de zona).
  final bool showSettings;

  @override
  State<AdminDriverLevelsPage> createState() => _AdminDriverLevelsPageState();
}

class _AdminDriverLevelsPageState extends State<AdminDriverLevelsPage> {
  int revision = 0;
  bool saving = false;
  final controllers = <String, TextEditingController>{};
  Map<String, dynamic>? loadedSettings;
  late Future<List<Map<String, dynamic>>> future = _load();
  bool dispatchPriority = true;
  bool passengerBadge = false;

  static const fields = <(String, String)>[
    ('pro_min_trips', 'Viajes Pro'),
    ('elite_min_trips', 'Viajes Élite'),
    ('pro_min_rating', 'Nota Pro'),
    ('elite_min_rating', 'Nota Élite'),
    ('pro_min_response', 'Responde Pro · %'),
    ('elite_min_response', 'Responde Élite · %'),
    ('pro_max_cancel', 'Cancela Pro · %'),
    ('elite_max_cancel', 'Cancela Élite · %'),
    ('window_days', 'Días que cuentan'),
    ('dispatch_tolerance_km', 'Cercanía para dar prioridad (km)'),
  ];

  @override
  void dispose() {
    for (final c in controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _toast(Object message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(message is String ? message : friendlyError(message))),
    );
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final zone = widget.zoneId;
    if (zone == null || zone.isEmpty) return const [];
    final rpc = widget.rpc ?? moneyRpc;
    if (widget.canEditSettings || widget.showSettings) {
      final s = await rpc(AdminDriverLevelsRpc.settingsGet, {});
      if (s is Map) {
        loadedSettings = Map<String, dynamic>.from(s);
        dispatchPriority =
            loadedSettings!['dispatch_priority_enabled'] != false;
        passengerBadge = loadedSettings!['passenger_badge_enabled'] == true;
        for (final f in fields) {
          final text = loadedSettings![f.$1]?.toString() ?? '';
          (controllers[f.$1] ??= TextEditingController()).text = text;
        }
      }
    }
    final value = await rpc(AdminDriverLevelsRpc.list, {'p_channel': widget.channel, 'p_zone_id': zone});
    return _rows(value);
  }

  void _reload() => setState(() {
        future = _load();
      });

  @override
  void didUpdateWidget(covariant AdminDriverLevelsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.zoneId != widget.zoneId || oldWidget.channel != widget.channel) _reload();
  }

  Future<bool> _save() async {
    if (saving) return false;
    final payload = <String, dynamic>{};
    for (final f in fields) {
      final text = controllers[f.$1]?.text.trim() ?? '';
      if (text.isEmpty) continue;
      final n = num.tryParse(text.replaceAll(',', '.'));
      if (n == null) {
        _toast('«${f.$2}» no es un número válido.');
        return false;
      }
      payload[f.$1] = n;
    }
    payload['dispatch_priority_enabled'] = dispatchPriority;
    payload['passenger_badge_enabled'] = passengerBadge;
    saving = true;
    try {
      await (widget.rpc ?? moneyRpc)(AdminDriverLevelsRpc.settingsUpdate, {'p': payload});
      if (!mounted) return true;
      _reload();
      _toast('Niveles guardados.');
      return true;
    } catch (e) {
      _toast(e);
      return false;
    } finally {
      saving = false;
    }
  }

  Future<void> _showRules() async {
    // Se abre con lo guardado: lo escrito y cancelado no queda.
    for (final f in fields) {
      (controllers[f.$1] ??= TextEditingController()).text = loadedSettings?[f.$1]?.toString() ?? '';
    }
    dispatchPriority = loadedSettings?['dispatch_priority_enabled'] != false;
    passengerBadge = loadedSettings?['passenger_badge_enabled'] == true;
    var busy = false;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          titlePadding: adminTitlePadding(context), title: const AdminDialogHeader(child: Text('Reglas de los niveles')),
          content: SizedBox(
            width: 600,
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                _levelTable(),
                const SizedBox(height: 12),
                AdminFields([
                  for (final f in fields)
                    TextField(
                      controller: controllers[f.$1],
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setLocal(() {}),
                      decoration: InputDecoration(labelText: f.$2),
                    ),
                ]),
                AdminSwitchTile(
                  contentPadding: EdgeInsets.zero,
                  value: dispatchPriority,
                  onChanged: (v) => setLocal(() => dispatchPriority = v),
                  title: const Text('Dar prioridad por nivel'),
                  subtitle: const Text(
                    'Élite y Pro reciben primero el aviso de precio fijo si están a menos de la franja de cercanía '
                    'del conductor más cercano. Apagado: solo cuenta la distancia.',
                  ),
                ),
                AdminSwitchTile(
                  contentPadding: EdgeInsets.zero,
                  value: passengerBadge,
                  onChanged: (v) => setLocal(() => passengerBadge = v),
                  title: const Text('El pasajero ve el nivel'),
                  subtitle: const Text(
                    'El pasajero ve «Pro» o «Élite» junto a la calificación de su conductor. Apagado: no se muestra.',
                  ),
                ),
                const AdminMoreOptions([
                  AdminWide(Text(
                    'Inicio, Pro y Élite según los últimos 30 días: viajes, calificación, respuesta a solicitudes y cancelaciones. '
                    'El nivel decide quién recibe primero el aviso de precio fijo (entre los conductores casi igual de cerca) '
                    'y cómo se ordena su lista de solicitudes. No da premios en dinero.',
                    style: TextStyle(color: _muted, fontSize: 12),
                  )),
                ]),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancelar')),
            FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      setLocal(() => busy = true);
                      final ok = await _save();
                      if (!dialogContext.mounted) return;
                      if (ok) {
                        Navigator.pop(dialogContext);
                      } else {
                        setLocal(() => busy = false);
                      }
                    },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  String _value(String key) => controllers[key]?.text ?? '—';

  Widget _levelTable() => Table(
        columnWidths: const {0: FlexColumnWidth(2)},
        border: const TableBorder(horizontalInside: BorderSide(color: Color(0xFFEDF1F6))),
        children: [
          for (final (label, pro, elite, unit) in [
            ('', 'Pro', 'Élite', ''),
            ('Viajes en ${_value('window_days')} días', 'pro_min_trips', 'elite_min_trips', ''),
            ('Nota mínima', 'pro_min_rating', 'elite_min_rating', ''),
            ('Responde al menos', 'pro_min_response', 'elite_min_response', ' %'),
            ('Cancela como máximo', 'pro_max_cancel', 'elite_max_cancel', ' %'),
          ])
            TableRow(children: [
              for (final (i, text) in [label, label.isEmpty ? pro : '${_value(pro)}$unit', label.isEmpty ? elite : '${_value(elite)}$unit'].indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(text, style: TextStyle(fontWeight: label.isEmpty || i > 0 ? FontWeight.w800 : FontWeight.w400)),
                ),
            ]),
        ],
      );

  /// «40 viajes · nota 4,5 · responde 50 %», solo con lo que dice la configuración.
  String? _rule(String level) {
    final s = loadedSettings;
    if (s == null) return null;
    String n(Object? v) => '$v'.replaceAll('.', ',');
    final parts = [
      if (s['${level}_min_trips'] != null) '${n(s['${level}_min_trips'])} viajes',
      if (s['${level}_min_rating'] != null) 'nota ${n(s['${level}_min_rating'])}',
      if (s['${level}_min_response'] != null) 'responde ${n(s['${level}_min_response'])} %',
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(
        future: future,
        builder: (context, snap) {
          final waiting = snap.connectionState == ConnectionState.waiting && !snap.hasData;
          final drivers = snap.data ?? const <Map<String, dynamic>>[];
          int count(String level) => drivers.where((d) => d['level'] == level).length;
          final active = drivers
              .where((d) =>
                  ((d['metrics'] as Map?)?['trips'] as num? ?? 0) > 0 ||
                  ((d['metrics'] as Map?)?['notified'] as num? ?? 0) > 0)
              .toList();
          return AdminModulePage(children: [
            if (snap.hasError)
              moneyError(friendlyError(snap.error), _reload)
            else if (waiting)
              const LinearProgressIndicator()
            else ...[
              AdminCard(
                title: 'Niveles de conductor',
                subtitle: 'Quién recibe primero los pedidos de precio fijo.',
                trailing: widget.canEditSettings && loadedSettings != null
                    ? AdminSmallButtons(child: OutlinedButton.icon(
                        onPressed: _showRules,
                        icon: const Icon(Icons.tune_rounded, size: 18),
                        label: const Text('Cambiar reglas'),
                      ))
                    : null,
                children: [
                  LayoutBuilder(builder: (_, box) {
                    final width = box.maxWidth < 620 ? box.maxWidth : (box.maxWidth - 20) / 3;
                    return Wrap(spacing: 10, runSpacing: 10, children: [
                      _LevelBox('Élite', _rule('elite'), count('elite'), _violet, width),
                      _LevelBox('Pro', _rule('pro'), count('pro'), _blue, width),
                      _LevelBox('Inicio', 'Todos los demás', count('inicio'), _muted, width),
                    ]);
                  }),
                  if (widget.onOpenPriority != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: widget.onOpenPriority,
                        icon: const Icon(Icons.low_priority_rounded, size: 18),
                        label: const Text('Prioridad por reputación'),
                      ),
                    ),
                ],
              ),
              AdminCard(children: [
                if (active.isEmpty)
                  const Text('Sin actividad en el periodo.', style: TextStyle(color: _muted))
                else
                  for (final (i, d) in active.indexed) _DriverLevelCard(position: i + 1, driver: d, last: i == active.length - 1),
              ]),
            ],
          ]);
        },
      );
}

class _LevelBox extends StatelessWidget {
  final String label;
  final String? rule;
  final int count;
  final Color color;
  final double width;
  const _LevelBox(this.label, this.rule, this.count, this.color, this.width);

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: _line)),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(height: 4, color: color),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 13),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
              if (rule != null) Text(rule!, style: const TextStyle(color: _muted, fontSize: 12.5)),
              const SizedBox(height: 6),
              Text('$count', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            ]),
          ),
        ]),
      );
}

class _DriverLevelCard extends StatelessWidget {
  final int position;
  final bool last;
  final Map<String, dynamic> driver;
  const _DriverLevelCard({required this.position, required this.driver, this.last = false});

  @override
  Widget build(BuildContext context) {
    final level = driver['level']?.toString();
    final m = driver['metrics'] is Map
        ? Map<String, dynamic>.from(driver['metrics'] as Map)
        : <String, dynamic>{};
    final missing = AdminDriverLevelsRpc.missing(driver);
    final color = AdminDriverLevelsRpc.color(level);
    final name = driver['name']?.toString() ?? 'Conductor';
    final cancel = num.tryParse('${m['cancel_rate'] ?? 0}') ?? 0;
    final flags = num.tryParse('${m['integrity_flags'] ?? 0}') ?? 0;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(border: last ? null : const Border(bottom: BorderSide(color: _line))),
      child: Row(children: [
        SizedBox(width: 22, child: Text('$position', style: const TextStyle(fontWeight: FontWeight.w800))),
        const SizedBox(width: 10),
        PersonAvatar(name,
            size: 40,
            dot: switch (driver['online']?.toString()) {
              null => null,
              'online' => const Color(0xFF14804A),
              'busy' => _blue,
              _ => const Color(0xFFCBD5E1),
            }),
        const SizedBox(width: 11),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
            // La nota y los avisos completos quedan al mantener pulsado.
            Tooltip(
              message: '${m['rating_count'] ?? 0} calificaciones · ${m['notified'] ?? 0} avisos · '
                  'cancela ${m['cancel_rate'] ?? 0} %',
              child: Text(
                [
                  '${m['trips'] ?? 0} viajes',
                  '★ ${'${m['rating'] ?? '—'}'.replaceAll('.', ',')}',
                  'responde ${m['response_rate'] == null ? '—' : '${m['response_rate']} %'}',
                  if (cancel > 0) 'cancela $cancel %',
                  if (flags > 0) 'sospechosos abiertos $flags',
                ].join(' · '),
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _muted),
              ),
            ),
            if (missing.isNotEmpty)
              Text(
                'Para ${AdminDriverLevelsRpc.label(driver['next_level']?.toString())} le falta: ${missing.join(' · ')}',
                style: const TextStyle(fontSize: 12, color: _amber, fontWeight: FontWeight.w600),
              ),
          ]),
        ),
        const SizedBox(width: 8),
        SvChip(AdminDriverLevelsRpc.label(level), color),
      ]),
    );
  }
}
