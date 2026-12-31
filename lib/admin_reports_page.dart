import 'package:flutter/material.dart';

import 'admin_config_pages.dart' show AdminSettingsRpc;
import 'admin_csv_download.dart';
import 'admin_module_ui.dart';
import 'admin_services_board.dart' show SvPills;
import 'admin_services_dialogs.dart' show SvNote;
import 'admin_services_model.dart';
import 'core/admin_controls.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_money.dart';
import 'core/admin_ui.dart';
import 'core/admin_zone_clock.dart';
import 'core/supabase_client.dart';

const reportServiceNames = {'viaje': 'Viaje', 'envio': 'Envío', 'rest': 'Restaurante', 'super': 'Súper'};
const reportReasons = {
  'sin_conductor': 'No hubo conductor',
  'cliente': 'Canceló el cliente',
  'conductor': 'Canceló el conductor',
  'local': 'Canceló el local',
  'administracion': 'Canceló administración',
  'otro': 'Sin motivo guardado',
};

typedef ReportCity = ({String name, Map<String, dynamic> data});

int _n(Object? v) => v is num ? v.round() : int.tryParse('${v ?? ''}') ?? 0;
List<Map<String, dynamic>> _list(Object? v) =>
    [for (final e in (v as List? ?? const [])) Map<String, dynamic>.from(e as Map)];

/// «84 %» de lo que ya terminó; lo que sigue abierto no cuenta.
String reportCompletion(Map<String, dynamic> d) {
  final done = _n(d['completed']), closed = done + _n(d['cancelled']);
  return closed == 0 ? '—' : '${(done * 100 / closed).round()} %';
}

String _day(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

/// Las cifras que se ven, en una planilla. Cada ciudad en su moneda.
String reportsCsv(List<ReportCity> cities, Map<String, dynamic> all) {
  String cell(Object? v) {
    final text = '${v ?? ''}'.replaceAll('"', '""');
    return text.startsWith(RegExp('[=@]')) ? '"\'$text"' : '"$text"';
  }

  final lines = <List<Object?>>[
    ['Ciudad', 'Dato', 'Valor'],
    for (final c in cities) ...[
      [c.name, 'Pedidos', c.data['total']],
      [c.name, 'Completados', c.data['completed']],
      [c.name, 'Cancelados', c.data['cancelled']],
      [c.name, 'Clientes nuevos', c.data['new_customers'] ?? '—'],
      [c.name, 'Pagado por clientes (${c.data['currency'] ?? ''})', c.data['amount'] ?? '—'],
      for (final s in _list(c.data['by_service'])) [c.name, 'Pedidos · ${reportServiceNames[s['service']] ?? 'Otro'}', s['total']],
      for (final d in _list(c.data['by_day'])) [c.name, 'Pedidos del ${d['day']}', d['total']],
      for (final w in _list(c.data['why'])) [c.name, reportReasons[w['reason']] ?? 'Sin motivo guardado', w['total']],
    ],
    for (final (label, key) in _allCities)
      if (all.containsKey(key)) ['Todas las ciudades', label, all[key]],
  ];
  return '\uFEFF${lines.map((l) => l.map(cell).join(';')).join('\n')}';
}

const _allCities = [
  ('Viajes', 'trips_total'),
  ('Viajes completados', 'trips_completed'),
  ('Viajes cancelados', 'trips_cancelled'),
  ('Delivery', 'delivery_total'),
  ('Delivery completados', 'delivery_completed'),
  ('Delivery cancelados', 'delivery_cancelled'),
  ('Usuarios nuevos', 'new_users'),
  ('Emergencias', 'emergencies'),
];

/// El resumen llega completo o es un error; nunca se rellena con ceros.
Map<String, dynamic> _checked(Object? raw, List<String> numbers, [List<String> lists = const []]) {
  if (raw is Map && numbers.every((k) => raw[k] is num) && lists.every((k) => raw[k] is List)) {
    return Map<String, dynamic>.from(raw);
  }
  throw StateError('El resumen llegó incompleto');
}

/// Reportes · Resultados. Con [zoneId] muestra esa ciudad; sin ella, cada una por separado.
class AdminReportsPage extends StatefulWidget {
  final String channel;
  final String? zoneId;
  final Future<List<Map<String, dynamic>>> Function() cities;

  /// Detalle por ciudad: administrador central y el operador en la suya.
  final bool detail;
  final VoidCallback? onCancelled;
  final AdminSettingsRpc? rpc;
  const AdminReportsPage(
      {super.key, required this.channel, required this.zoneId, required this.cities, this.detail = true, this.onCancelled, this.rpc,
      this.canExport = true});

  /// El operador exporta solo con su permiso.
  final bool canExport;

  @override
  State<AdminReportsPage> createState() => _AdminReportsPageState();
}

class _AdminReportsPageState extends State<AdminReportsPage> {
  String period = 'Semana';
  DateTimeRange? custom;
  List<ReportCity>? cities;
  Map<String, dynamic> all = const {};
  Object? error;
  int request = 0;

  /// Ciudades sin hora conocida y con qué hora se cuentan los totales.
  List<String> unknown = const [];
  String? totalsNote;

  /// Con una ciudad elegida no se mezclan los totales de las demás. Quien no recibe el detalle
  /// por ciudad sigue viendo los totales, lo único que el servidor le entrega.
  bool get _totals => widget.zoneId == null || !widget.detail;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Primer y último día (sin incluir) con la hora de [country], que tiene que conocerse.
  (DateTime, DateTime) _range(String country) {
    final utc = DateTime.now().toUtc();
    final now = utc.add(zoneOffset(utc, country)!);
    final start = custom?.start ?? DateTime(now.year, now.month, now.day - switch (period) { 'Hoy' => 0, 'Mes' => 29, _ => 6 });
    final end = custom?.end ?? DateTime(now.year, now.month, now.day);
    DateTime instant(DateTime day, [int add = 0]) {
      final wall = DateTime.utc(day.year, day.month, day.day + add);
      return wall.subtract(zoneOffset(wall.subtract(zoneOffset(wall, country)!), country)!);
    }

    return (instant(start), instant(end, 1));
  }

  static bool _known(Object? country) => zoneOffset(DateTime.now(), '$country') != null;

  Future<dynamic> _rpc(String name, Map<String, dynamic> params) async =>
      widget.rpc != null ? widget.rpc!(name, params) : supabase.rpc(name, params: params);

  Future<void> _load() async {
    final ticket = ++request;
    try {
      Map<String, String> params(String country) {
        final (from, to) = _range(country);
        return {'p_channel': widget.channel, 'p_from': from.toIso8601String(), 'p_to': to.toIso8601String()};
      }

      final zones = !widget.detail
          ? const <Map<String, dynamic>>[]
          : [
              for (final z in await widget.cities())
                if (widget.zoneId == null || '${z['id']}' == widget.zoneId) z,
            ];
      final known = [for (final z in zones) if (_known(z['country_code'])) z];
      final selected = widget.zoneId == null ? null : adminZoneCountry;
      final country = known.isNotEmpty ? '${known.first['country_code']}' : selected;
      final results = await Future.wait<Object?>([
        if (_totals && country != null && _known(country)) _rpc('admin_report_summary_v2', params(country)) else Future.value(null),
        for (final z in known)
          _rpc('admin_report_detail_v1', {...params('${z['country_code']}'), 'p_zone_id': z['id']}),
      ]);
      if (!mounted || ticket != request) return;
      final summary = _totals && country != null && _known(country)
          ? _checked(results.first, const ['trips_total', 'delivery_total'])
          : const <String, dynamic>{};
      final found = [
        for (final (i, z) in known.indexed)
          (
            name: '${z['name'] ?? ''}',
            data: _checked(results[i + 1], const ['total', 'completed', 'cancelled'], const ['by_day', 'by_service', 'why']),
          ),
      ];
      setState(() {
        error = null;
        all = summary;
        cities = found;
        unknown = [for (final z in zones) if (!_known(z['country_code'])) '${z['name'] ?? ''}'];
        totalsNote = known.map((z) => z['country_code']).toSet().length > 1
            ? 'Los días se cuentan con la hora de ${known.first['name']}.'
            : null;
      });
    } catch (e) {
      if (mounted && ticket == request) setState(() => error = e);
    }
  }

  void _pick(String value, [DateTimeRange? range]) {
    setState(() {
      period = value;
      custom = range;
      cities = null;
      error = null;
    });
    _load();
  }

  Future<void> _pickDates() async {
    final now = zoneNow();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: custom,
    );
    if (range != null && mounted) _pick('Fecha', range);
  }

  @override
  Widget build(BuildContext context) {
    final list = cities;
    return AdminModulePage(
      summary: list != null && list.length == 1 ? list.first.name : '',
      actions: [
        if (widget.canExport) OutlinedButton.icon(
          onPressed: list == null
              ? null
              : () => adminDownloadTextFile(
                  'reportes-${DateTime.now().toIso8601String().split('T').first}.csv', reportsCsv(list, all)),
          icon: const Icon(Icons.download_rounded, size: 18),
          label: const Text('Exportar'),
        ),
      ],
      onRefresh: _load,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            SvPills(
              options: const [('Hoy', 'Hoy', null), ('Semana', 'Semana', null), ('Mes', 'Mes', null)],
              value: period,
              onChanged: _pick,
            ),
            AdminSmallButtons(
              child: OutlinedButton.icon(
                onPressed: _pickDates,
                icon: const Icon(Icons.date_range_outlined, size: 17),
                label: Text(custom == null ? 'Fecha' : '${_day(custom!.start)} – ${_day(custom!.end)}'),
              ),
            ),
          ]),
        ),
        if (error != null) ...[
          SvNote(friendlyError(error), svRed, Icons.cloud_off_rounded),
          Center(child: TextButton(onPressed: () => _pick(period, custom), child: const Text('Reintentar'))),
        ] else if (list == null)
          const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()))
        else ...[
          for (final name in unknown)
            SvNote('No se conoce la zona horaria de $name: no se muestran sus cifras.', svRed, Icons.schedule_rounded),
          for (final c in list) ..._city(c, title: list.length > 1),
          if (_totals) AdminCard(title: 'En todas las ciudades', subtitle: totalsNote ?? '', children: [
            if (all.isEmpty)
              const Text('No se conoce la zona horaria: elige una ciudad.', style: TextStyle(color: adminUiMuted))
            else
              AdminInfoGrid([for (final (label, key) in _allCities) (label, '${all[key] ?? '—'}')]),
          ]),
        ],
      ],
    );
  }

  List<Widget> _city(ReportCity city, {required bool title}) {
    final d = city.data;
    final days = _list(d['by_day']), services = _list(d['by_service']), why = _list(d['why']);
    final byDay = AdminCard(title: 'Pedidos por día', children: [_DayBars(days)]);
    final byService = AdminCard(title: 'Por servicio', children: [
      if (services.isEmpty) const Text('Sin pedidos.', style: TextStyle(color: adminUiMuted)),
      ..._bars([for (final s in services) (reportServiceNames[s['service']] ?? 'Otro', _n(s['total']))]),
    ]);
    return [
      if (title)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(city.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: adminUiInk)),
        ),
      AdminFigures([
        ('Pedidos', '${_n(d['total'])}', null),
        ('Completados', reportCompletion(d), const Color(0xFF14804A)),
        ('Clientes nuevos', '${d['new_customers'] ?? '—'}', null),
        (
          'Pagado por clientes',
          d['amount'] is num && '${d['currency'] ?? ''}'.isNotEmpty ? adminMoney(d['amount'], '${d['currency']}') : '—',
          null
        ),
      ]),
      LayoutBuilder(
        builder: (_, box) => box.maxWidth < 800
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [byDay, byService])
            : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: byDay),
                const SizedBox(width: 14),
                Expanded(child: byService),
              ]),
      ),
      if (why.isNotEmpty)
        AdminCard(title: 'Por qué no se concretan', children: [
          ..._bars([for (final w in why) (reportReasons[w['reason']] ?? 'Sin motivo guardado', _n(w['total']))]),
          if (widget.onCancelled != null && !title)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: widget.onCancelled,
                icon: const Icon(Icons.chevron_right_rounded, size: 18),
                label: const Text('Ver esos pedidos'),
              ),
            ),
        ]),
    ];
  }

  List<Widget> _bars(List<(String, int)> items) {
    final max = items.fold(0, (m, e) => e.$2 > m ? e.$2 : m);
    return [
      for (final (label, value) in items)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            // `.br`: el rótulo ocupa el 36 %.
            Expanded(
              flex: MediaQuery.sizeOf(context).width < 600 ? 46 : 36,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(label, style: const TextStyle(fontSize: 12.5, color: adminUiInk)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 60,
              child: LinearProgressIndicator(
                value: max == 0 ? 0 : value / max,
                minHeight: 9,
                borderRadius: BorderRadius.circular(9),
                color: adminUiBlue,
                backgroundColor: const Color(0xFFF1F5F9),
              ),
            ),
            SizedBox(
              width: 46,
              child: Text('$value', textAlign: TextAlign.right, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
            ),
          ]),
        ),
    ];
  }
}

/// Una barra por día; la última va más marcada.
class _DayBars extends StatelessWidget {
  final List<Map<String, dynamic>> days;
  const _DayBars(this.days);

  @override
  Widget build(BuildContext context) {
    final max = days.fold(1, (m, d) => _n(d['total']) > m ? _n(d['total']) : m);
    return LayoutBuilder(builder: (_, box) {
      // Con muchos días se rotula uno de cada varios para que no se monten.
      final every = (days.length * 24 / box.maxWidth).ceil().clamp(1, 100);
      return SizedBox(
        height: 120,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final (i, d) in days.indexed)
            Expanded(
              child: Tooltip(
                message: '${d['day']}: ${_n(d['total'])} pedidos, ${_n(d['completed'])} completados',
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Container(
                    height: 3 + 96 * _n(d['total']) / max,
                    constraints: const BoxConstraints(maxWidth: 34),
                    margin: EdgeInsets.symmetric(horizontal: days.length > 40 ? .5 : 4),
                    decoration: BoxDecoration(
                      color: i == days.length - 1 ? adminUiBlue : adminUiBlueLine,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
                    ),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: 14,
                    child: (days.length - 1 - i) % every != 0
                        ? null
                        : OverflowBox(
                            maxWidth: 30,
                            child: Text('${d['day']}'.split('-').last, style: const TextStyle(fontSize: 10.5, color: adminUiMuted)),
                          ),
                  ),
                ]),
              ),
            ),
        ]),
      );
    });
  }
}
