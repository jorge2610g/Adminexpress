import 'dart:async';

import 'package:flutter/material.dart';

import 'admin_csv_download.dart';
import 'admin_dispatch_history.dart';
import 'admin_services_dialogs.dart';
import 'admin_services_model.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_page_visibility.dart';
import 'core/admin_ui.dart';
import 'core/supabase_client.dart';
import 'core/admin_zone_clock.dart';

/// Cuántos servicios necesitan atención en la zona elegida; lo muestra el menú.
final ValueNotifier<int> adminServicesAttention = ValueNotifier(0);

Future<List<ServiceRow>> loadServices(String channel, String zoneId, {DateTime? from, DateTime? to}) async {
  final now = zoneNow();
  final value = await supabase.rpc('admin_services_list_v1', params: {
    'p_channel': channel,
    'p_zone_id': zoneId,
    'p_from': zoneInstant(from ?? DateTime(now.year, now.month, now.day)).toIso8601String(),
    'p_to': zoneInstant(to ?? DateTime(now.year, now.month, now.day + 1)).toIso8601String(),
  });
  final rows = [for (final e in (value as List? ?? const [])) ServiceRow.from(e as Map)];
  adminServicesAttention.value = rows.where((p) => serviceInTab(p, 'Por atender')).length;
  return rows;
}

/// Servicios encendidos en la zona. Lo apagado no se nombra, salvo que todavía tenga pedidos.
Future<Set<String>> loadZoneServices(String channel, String zoneId) async {
  final value = await supabase.rpc('admin_zone_services_v1', params: {'p_channel': channel, 'p_zone_id': zoneId});
  return {for (final e in (value as List? ?? const [])) svText(e)};
}

List<String> visibleKinds(Set<String> active, List<ServiceRow> rows) {
  final used = {...active, for (final p in rows) svText(p['service'])};
  return serviceKinds.keys.where(used.contains).toList();
}

/// Fila de opciones que se desliza cuando no cabe.
class SvPills extends StatelessWidget {
  final List<(String, String, IconData?)> options;
  final String value;
  final ValueChanged<String> onChanged;
  const SvPills({super.key, required this.options, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final (key, label, icon) in options)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                avatar: icon == null ? null : Icon(icon, size: 16, color: value == key ? adminUiBlue : svInk),
                label: Text(label),
                labelStyle: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: value == key ? adminUiBlue : svInk),
                selected: value == key,
                showCheckmark: false,
                selectedColor: adminUiBlueSoft,
                backgroundColor: Colors.white,
                shape: StadiumBorder(side: BorderSide(color: value == key ? adminUiBlueLine : const Color(0xFFE4E7EC))),
                onSelected: (_) => onChanged(key),
              ),
            ),
        ]),
      );
}

SvPills serviceKindPills(List<String> kinds, String value, ValueChanged<String> onChanged) => SvPills(
      options: [('', 'Todos', null), for (final k in kinds) (k, serviceKinds[k]!.name, serviceKinds[k]!.icon)],
      value: value,
      onChanged: onChanged,
    );

class AdminServicesBoard extends StatefulWidget {
  final String channel;
  final String zoneId;
  final bool superAdmin;
  final bool readOnly;
  final bool showDispatch;
  final String initialTab;
  final String? focusId;
  final VoidCallback? onFocused;

  const AdminServicesBoard({
    super.key,
    required this.channel,
    required this.zoneId,
    required this.superAdmin,
    this.readOnly = false,
    this.showDispatch = true,
    this.initialTab = 'Por atender',
    this.focusId,
    this.onFocused,
  });

  @override
  State<AdminServicesBoard> createState() => _AdminServicesBoardState();
}

class _AdminServicesBoardState extends State<AdminServicesBoard> {
  final search = TextEditingController();
  late String tab = widget.initialTab;
  String view = 'Pedidos', kind = '', period = 'Hoy';
  DateTimeRange? range;
  List<ServiceRow>? rows;
  Set<String> active = const {};
  Object? error;
  int shown = 50, request = 0;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    _load();
    loadZoneServices(widget.channel, widget.zoneId).then((v) {
      if (mounted) setState(() => active = v);
    }, onError: (_) {});
    timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (view == 'Pedidos' && adminPageIsVisible()) _load();
    });
    final id = widget.focusId;
    if (id != null && id.isNotEmpty && !widget.readOnly) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.onFocused?.call();
        _open(id);
      });
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    search.dispose();
    super.dispose();
  }

  (DateTime, DateTime) get _bounds {
    final now = zoneNow(), today = DateTime(now.year, now.month, now.day), end = DateTime(now.year, now.month, now.day + 1);
    return switch (period) {
      'Semana' => (today.subtract(const Duration(days: 6)), end),
      'Mes' => (today.subtract(const Duration(days: 29)), end),
      'Fecha' when range != null => (range!.start, DateTime(range!.end.year, range!.end.month, range!.end.day + 1)),
      _ => (today, end),
    };
  }

  Future<void> _load() async {
    final mine = ++request;
    try {
      final (from, to) = _bounds;
      final value = await loadServices(widget.channel, widget.zoneId, from: from, to: to);
      if (mounted && mine == request) setState(() { rows = value; error = null; });
    } catch (e) {
      if (mounted && mine == request) setState(() => error = e);
    }
  }

  Future<void> _open(String id) async {
    if (!mounted) return;
    await showServiceDialog(context, channel: widget.channel, id: id, superAdmin: widget.superAdmin, onChanged: _load);
  }

  Future<void> _run(ServiceRow p, String action) async {
    if (await runServiceAction(context, channel: widget.channel, row: p, action: action, superAdmin: widget.superAdmin)) await _load();
  }

  Future<void> _setPeriod(String value) async {
    if (value == 'Fecha') {
      final now = zoneNow();
      final picked = await showDateRangePicker(
        context: context, firstDate: DateTime(2026), lastDate: now, initialDateRange: range,
        helpText: 'Elegir fechas', saveText: 'Aplicar', cancelText: 'Cancelar', confirmText: 'Aplicar',
        fieldStartLabelText: 'Desde', fieldEndLabelText: 'Hasta',
      );
      if (picked == null) return;
      range = picked;
    }
    if (!mounted) return;
    setState(() { period = value; rows = null; shown = 50; });
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 700;
    final header = Padding(
      padding: EdgeInsets.fromLTRB(narrow ? 12 : 22, narrow ? 12 : 18, narrow ? 12 : 22, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Pedidos y viajes', style: TextStyle(fontSize: narrow ? 18 : 22, fontWeight: FontWeight.w900, color: svInk)),
              const Text('Todos los servicios de la zona en una sola lista.', style: TextStyle(fontSize: 12.5, color: svGray)),
            ]),
          ),
          IconButton(tooltip: 'Actualizar', onPressed: _load, icon: const Icon(Icons.refresh_rounded)),
        ]),
        if (widget.showDispatch) ...[
          const SizedBox(height: 8),
          SvPills(
            options: const [('Pedidos', 'Pedidos', null), ('Resumen', 'Resumen', null), ('No concretadas', 'No concretadas', null), ('Por conductor', 'Por conductor', null)],
            value: view,
            onChanged: (v) => setState(() => view = v),
          ),
        ],
      ]),
    );
    if (view != 'Pedidos') {
      return Column(children: [
        header,
        Expanded(child: AdminDispatchView(channel: widget.channel, zoneId: widget.zoneId, view: view)),
      ]);
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.only(bottom: 26), children: [
        header,
        Padding(padding: EdgeInsets.symmetric(horizontal: narrow ? 12 : 22), child: _card(narrow)),
      ]),
    );
  }

  Widget _card(bool narrow) {
    final all = rows ?? const <ServiceRow>[], kinds = visibleKinds(active, all);
    final sub = all.where((p) => (kind.isEmpty || p['service'] == kind) && serviceMatches(p, search.text)).toList();
    final list = sub.where((p) => serviceInTab(p, tab)).toList();
    final export = OutlinedButton.icon(
      onPressed: list.isEmpty ? null : () => adminDownloadTextFile(
          'pedidos-y-viajes-${tab.toLowerCase().replaceAll(' ', '-')}-${DateTime.now().toIso8601String().split('T').first}.csv', servicesCsv(list)),
      icon: const Icon(Icons.download_rounded, size: 18),
      label: const Text('Exportar'),
    );
    final field = TextField(
      controller: search,
      onChanged: (_) => setState(() => shown = 50),
      decoration: InputDecoration(
        labelText: 'Buscar por número, nombre, teléfono o local',
        suffixIcon: search.text.isEmpty ? null : IconButton(tooltip: 'Borrar', icon: const Icon(Icons.close_rounded, size: 18),
            onPressed: () => setState(search.clear)),
      ),
    );
    return Container(
      padding: EdgeInsets.all(narrow ? 10 : 14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFDDE6F0))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (kinds.length > 1) ...[
          serviceKindPills(kinds, kind, (v) => setState(() { kind = v; shown = 50; })),
          const SizedBox(height: 12),
        ],
        if (narrow) ...[field, const SizedBox(height: 8), Align(alignment: Alignment.centerLeft, child: export)]
        else Row(children: [Expanded(child: field), const SizedBox(width: 8), export]),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final t in serviceTabs)
              _Tab(label: t, count: rows == null ? null : sub.where((p) => serviceInTab(p, t)).length, selected: t == tab,
                  onTap: () => setState(() { tab = t; shown = 50; })),
          ]),
        ),
        const Divider(height: 1, color: Color(0xFFE2E8F0)),
        if (serviceDatedTabs.contains(tab)) ...[
          const SizedBox(height: 10),
          SvPills(
            options: [
              const ('Hoy', 'Hoy', null), const ('Semana', 'Semana', null), const ('Mes', 'Mes', null),
              ('Fecha', period == 'Fecha' && range != null
                  ? '${serviceClock(range!.start, DateTime(2000)).split(' ').first} – ${serviceClock(range!.end, DateTime(2000)).split(' ').first}'
                  : 'Fecha', Icons.date_range_outlined),
            ],
            value: period,
            onChanged: _setPeriod,
          ),
        ],
        if (error != null)
          SvNote(rows == null ? friendlyError(error) : 'No se pudo actualizar. Se reintenta solo en unos segundos.', svRed, Icons.cloud_off_rounded),
        if (rows == null && error == null)
          const _Skeleton()
        else if (rows != null && list.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 10),
            child: Column(children: [
              Icon(tab == 'Por atender' ? Icons.task_alt_rounded : Icons.inbox_outlined, size: 34, color: const Color(0xFF98A2B3)),
              const SizedBox(height: 8),
              Text(search.text.trim().isNotEmpty ? 'No hay resultados para tu búsqueda.'
                  : tab == 'Por atender' ? 'Nada por atender. Todo va en orden.' : 'No hay pedidos en esta lista.',
                  textAlign: TextAlign.center, style: const TextStyle(color: svGray)),
            ]),
          )
        else ...[
          for (final p in list.take(shown))
            ServiceRowTile(row: p, narrow: narrow, onOpen: widget.readOnly ? null : () => _open(svText(p['id'])), onAction: (a) => _run(p, a)),
          if (list.length > shown)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
                Text('Mostrando $shown de ${list.length}', style: const TextStyle(color: svGray, fontSize: 12.5)),
                TextButton(onPressed: () => setState(() => shown += 50), child: const Text('Ver 50 más')),
              ]),
            ),
          if (all.length >= 600)
            const SvNote('Se muestran los 600 más recientes. Elige fechas más cortas para ver el resto.', svGray, Icons.info_outline_rounded),
        ],
      ]),
    );
  }
}

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) => Column(children: [
        for (var i = 0; i < 5; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(children: [
              _bar(36, 36),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_bar(150, 13), const SizedBox(height: 7), _bar(230, 11)])),
            ]),
          ),
      ]);

  static Widget _bar(double w, double h) => Container(
      width: w, height: h, decoration: BoxDecoration(color: const Color(0xFFEDF1F6), borderRadius: BorderRadius.circular(8)));
}

class _Tab extends StatelessWidget {
  final String label;
  final int? count;
  final bool selected;
  final VoidCallback onTap;
  const _Tab({required this.label, required this.count, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 11),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: selected ? svBlue : Colors.transparent, width: 2))),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: selected ? svBlue : svGray)),
              const SizedBox(width: 7),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(color: selected ? adminUiBlueSoft : const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(999)),
                child: Text(count == null ? '…' : '$count', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: selected ? svBlue : svInk)),
              ),
            ]),
          ),
        ),
      );
}

class ServiceIcon extends StatelessWidget {
  final ServiceKind kind;
  const ServiceIcon(this.kind, {super.key});

  @override
  Widget build(BuildContext context) => Tooltip(
      message: kind.name, child: AdminIconTile(icon: kind.icon, color: kind.color, background: kind.color.withValues(alpha: .1), size: 38));
}

class ServiceRowTile extends StatelessWidget {
  final ServiceRow row;
  final bool narrow;
  final VoidCallback? onOpen;
  final ValueChanged<String> onAction;
  const ServiceRowTile({super.key, required this.row, required this.narrow, required this.onOpen, required this.onAction});

  @override
  Widget build(BuildContext context) {
    final p = row, refund = serviceRefund(p), alert = svText(p['alert']), when = serviceWhen(p);
    final (label, color) = serviceState(p);
    const small = TextStyle(fontSize: 12, color: svGray);
    final driver = svText(p['driver_name']), customer = svText(p['customer_name']);
    final people = [if (customer.isNotEmpty) customer, if (driver.isNotEmpty) '${serviceWhoTitle(p)}: $driver'].join(' · ');
    return InkWell(
      onTap: onOpen,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFEDF1F6)))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ServiceIcon(serviceKindOf(p)),
          const SizedBox(width: 11),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text('#${p['ref']}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                SvChip(label, color),
                if (refund != null) SvChip(refund.$1, refund.$2)
                else if (alert.isNotEmpty) SvChip(alert, svRed, icon: Icons.warning_amber_rounded),
              ]),
              const SizedBox(height: 3),
              Text('${serviceFrom(p)} → ${serviceTo(p)}', maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5, color: Color(0xFF334155))),
              if (people.isNotEmpty) Text(people, style: small),
              if (narrow)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text.rich(TextSpan(children: [
                    TextSpan(text: serviceMoney(p), style: const TextStyle(fontWeight: FontWeight.w800, color: svInk)),
                    TextSpan(text: ' · ${[servicePay(p), when].where((e) => e.isNotEmpty).join(' · ')}'),
                  ]), style: small),
                ),
            ]),
          ),
          if (!narrow)
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(serviceMoney(p), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
              Text(servicePay(p), style: small),
              Text(when, style: small),
            ]),
          if (onOpen != null)
            PopupMenuButton<String>(
              tooltip: 'Acciones',
              icon: const Icon(Icons.more_vert_rounded, size: 20),
              onSelected: (a) => a == 'open' ? onOpen!() : onAction(a),
              itemBuilder: (_) => [
                for (final b in serviceButtons(p)) _item(b.action, b.icon, b.label, b.danger ? svRed : svInk),
                _item('open', Icons.open_in_new_rounded, 'Abrir ficha', svInk),
              ],
            ),
        ]),
      ),
    );
  }

  static PopupMenuItem<String> _item(String value, IconData icon, String label, Color color) => PopupMenuItem(
        value: value,
        child: Row(children: [Icon(icon, size: 19, color: color), const SizedBox(width: 10), Text(label, style: TextStyle(color: color, fontSize: 13.5))]),
      );
}

/// Dashboard: lo que necesita atención y el resumen de hoy, con todos los servicios de la zona.
class AdminServicesToday extends StatelessWidget {
  final List<ServiceRow> rows;
  final List<String> kinds;
  final bool attention;
  final ValueChanged<String> onOpen;
  final VoidCallback onAll;
  const AdminServicesToday({super.key, required this.rows, required this.kinds, required this.attention, required this.onOpen, required this.onAll});

  @override
  Widget build(BuildContext context) {
    final alerts = rows.where((p) => serviceInTab(p, 'Por atender')).toList();
    if (attention ? alerts.isEmpty : kinds.isEmpty) return const SizedBox.shrink();
    const head = TextStyle(fontSize: 12, color: svGray, fontWeight: FontWeight.w700);
    int count(String k, bool Function(ServiceRow) test) => rows.where((p) => p['service'] == k && test(p)).length;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFDDE6F0))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: attention
          ? [
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Necesitan atención', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
                    Text('${alerts.length} por resolver', style: const TextStyle(fontSize: 12.5, color: svGray)),
                  ]),
                ),
                TextButton(onPressed: onAll, child: const Text('Ver todos')),
              ]),
              for (final p in alerts.take(5))
                InkWell(
                  onTap: () => onOpen(svText(p['id'])),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    child: Row(children: [
                      ServiceIcon(serviceKindOf(p)),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('#${p['ref']} · ${svText(p['alert'])}', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
                          Text('${serviceKindOf(p).name} · ${serviceFrom(p)} → ${serviceTo(p)}', maxLines: 2, overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12.5, color: svGray)),
                        ]),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: svGray),
                    ]),
                  ),
                ),
            ]
          : [
              const Text('Hoy por servicio', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
              const SizedBox(height: 10),
              Table(
                columnWidths: const {0: FlexColumnWidth(1.35), 3: FlexColumnWidth(1.15)},
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                children: [
                  const TableRow(children: [
                    Text('Servicio', style: head), Text('En curso', textAlign: TextAlign.right, style: head),
                    Text('Hechos', textAlign: TextAlign.right, style: head),
                    Text('Cancelados', textAlign: TextAlign.right, maxLines: 1, overflow: TextOverflow.ellipsis, style: head),
                  ]),
                  for (final k in kinds)
                    TableRow(children: [
                      Padding(padding: const EdgeInsets.symmetric(vertical: 9), child: Text(serviceKinds[k]!.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
                      for (final n in [
                        count(k, (p) => serviceInTab(p, 'En curso') || serviceInTab(p, 'Buscando')),
                        count(k, (p) => p['state'] == 'fin'), count(k, (p) => p['state'] == 'canc'),
                      ])
                        Text('$n', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                    ]),
                ],
              ),
            ]),
    );
  }
}
