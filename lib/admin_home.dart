import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'admin_services_dialogs.dart' show SvChip;
import 'admin_services_model.dart';
import 'core/admin_money.dart';
import 'core/admin_ui.dart';
import 'core/admin_zone_clock.dart';

/// Un tipo de asunto que espera respuesta.
class AdminHomeTask {
  final String title;
  final String help;
  final int count;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const AdminHomeTask(this.title, this.help, this.count, this.icon, this.color, this.onTap);
}

String adminGreeting(int hour) => hour < 5 || hour >= 20
    ? 'Buenas noches'
    : hour < 12
        ? 'Buenos días'
        : 'Buenas tardes';

/// Pedidos de hoy por hora: al menos 8 barras hasta la hora actual (0 a 7 h de madrugada),
/// desde antes si hubo pedidos más temprano. Sin pedidos, las barras van en cero.
List<(int, int)> adminOrdersPerHour(List<ServiceRow> today, DateTime now) {
  final count = List.filled(24, 0);
  for (final p in today) {
    count[serviceDate(p['created_at'])!.hour]++;
  }
  final first = count.indexWhere((n) => n > 0);
  final last = math.max(7, math.max(now.hour, count.lastIndexWhere((n) => n > 0)));
  final from = first < 0 ? last - 7 : math.min(first, last - 7);
  return [for (var h = from; h <= last; h++) (h, count[h])];
}

/// Inicio: primero lo que espera respuesta, después cómo va el día.
class AdminHomePage extends StatelessWidget {
  final String name;
  final List<AdminHomeTask> tasks;
  final List<ServiceRow> rows;
  final List<String> kinds;
  final Map<String, dynamic> metrics;
  final Future<void> Function() onRefresh;
  final VoidCallback? onMap;
  final void Function(String id)? onOpen;

  const AdminHomePage({
    super.key,
    this.name = '',
    required this.tasks,
    required this.rows,
    required this.kinds,
    required this.metrics,
    required this.onRefresh,
    this.onMap,
    this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final now = zoneNow();
    final pending = tasks.where((t) => t.count > 0).toList();
    final total = pending.fold(0, (sum, t) => sum + t.count);
    final phone = MediaQuery.sizeOf(context).width < 700;
    final pad = phone ? 12.0 : 22.0;
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(padding: EdgeInsets.fromLTRB(pad, phone ? 12 : 20, pad, phone ? 36 : 44), children: [
        Text('${adminGreeting(now.hour)}${name.isEmpty ? '' : ', $name'}',
            style: TextStyle(fontSize: phone ? 19 : 23, fontWeight: FontWeight.w800, letterSpacing: -.3, color: adminUiInk)),
        Text(
            total == 0
                ? 'Todo en orden'
                : total == 1
                    ? '1 cosa espera por ti'
                    : '$total cosas esperan por ti',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
        const SizedBox(height: 14),
        if (pending.isEmpty)
          _card(phone, const [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 10, vertical: 18),
              child: Column(children: [
                Icon(Icons.task_alt_rounded, size: 38, color: svGreen),
                SizedBox(height: 8),
                Text('No hay nada pendiente.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: adminUiMuted)),
              ]),
            ),
          ])
        else
          LayoutBuilder(builder: (context, box) {
            final columns = box.maxWidth < 620 ? 1 : box.maxWidth < 900 ? 2 : 3;
            final gap = phone ? 9.0 : 12.0;
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < pending.length; i += columns) ...[
                if (i > 0) SizedBox(height: gap),
                // Las tarjetas de una misma fila miden lo mismo.
                IntrinsicHeight(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: gap, children: [
                    for (var j = i; j < i + columns; j++)
                      Expanded(child: j < pending.length ? _task(pending[j]) : const SizedBox.shrink()),
                  ]),
                ),
              ],
            ]);
          }),
        const SizedBox(height: 14),
        LayoutBuilder(builder: (context, box) {
          final wide = box.maxWidth >= 860;
          final live = _live(phone, wide);
          final day = _day(now, phone, wide);
          if (!wide) return Column(children: [live, const SizedBox(height: 14), day]);
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: live),
            const SizedBox(width: 14),
            Expanded(child: day),
          ]);
        }),
      ]),
    );
  }

  static Widget _card(bool phone, List<Widget> children) => Container(
        padding: EdgeInsets.all(phone ? 13 : 16),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(phone ? 16 : 18),
            border: Border.all(color: const Color(0xFFDDE6F0))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );

  static const _title = TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: adminUiInk);

  Widget _task(AdminHomeTask t) => Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15), side: const BorderSide(color: adminUiLine)),
        child: InkWell(
          onTap: t.onTap,
          borderRadius: BorderRadius.circular(15),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
            child: Row(children: [
              Container(
                constraints: const BoxConstraints(minWidth: 42),
                height: 42,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: t.color.withValues(alpha: .13), borderRadius: BorderRadius.circular(12)),
                child: Text(t.count > 999 ? '999+' : '${t.count}',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: t.color)),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: adminUiInk)),
                  Text(t.help, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: adminUiMuted)),
                ]),
              ),
              const SizedBox(width: 13),
              Icon(t.icon, color: t.color, size: 22),
            ]),
          ),
        ),
      );

  /// Cifras en una franja separadas por líneas; en el teléfono, de dos en dos.
  static Widget _figures(List<(String, String, Color)> items, {bool compact = false}) =>
      LayoutBuilder(builder: (context, box) {
        final columns = box.maxWidth < 430 ? 2 : items.length;
        const line = BorderSide(color: adminUiLine);
        return Container(
          decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(12)),
          child: Table(
            border: const TableBorder(verticalInside: line, horizontalInside: line),
            children: [
              for (var i = 0; i < items.length; i += columns)
                TableRow(children: [
                  for (final (label, value, color) in items.sublist(i, i + columns))
                    Padding(
                      padding: compact
                          ? const EdgeInsets.symmetric(horizontal: 9, vertical: 10)
                          : const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(label,
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: adminUiMuted)),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(value,
                              style: TextStyle(
                                  fontSize: compact ? 15 : 17,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                  color: color)),
                        ),
                      ]),
                    ),
                ]),
            ],
          ),
        );
      });

  Widget _live(bool phone, bool wide) {
    final open = rows.where((p) => serviceInTab(p, 'En curso') || serviceInTab(p, 'Buscando')).toList();
    int metric(String key) => (metrics[key] as num?)?.toInt() ?? 0;
    return _card(phone, [
      Row(children: [
        const Expanded(child: Text('Ahora mismo', style: _title)),
        if (onMap != null)
          TextButton(
            onPressed: onMap,
            style: TextButton.styleFrom(
              minimumSize: Size(0, phone ? 40 : 34),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            // El tamaño va en el texto para no perder la letra del tema.
            child: const Text('Ver mapa', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
          ),
      ]),
      const SizedBox(height: 10),
      _figures([
        ('En curso', '${open.length}', adminUiInk),
        ('Buscando', '${open.where((p) => p['state'] == 'busca').length}', svAmber),
        ('Conectados', '${metric('drivers_online')}', svGreen),
        ('Libres', '${metric('drivers_available')}', adminUiInk),
      ], compact: wide),
      if (open.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 22),
          child: Text('No hay nada en curso.',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: adminUiMuted)),
        ),
      for (final p in open.take(4)) _row(p),
    ]);
  }

  Widget _row(ServiceRow p) {
    final kind = serviceKindOf(p);
    final (label, color) = serviceState(p);
    final driver = svText(p['driver_name']);
    final pill = SvChip(label, color);
    return InkWell(
      onTap: onOpen == null ? null : () => onOpen!(svText(p['id'])),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: adminUiLine))),
        child: LayoutBuilder(builder: (context, box) {
          final narrow = box.maxWidth < 420;
          return Row(children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: kind.color.withValues(alpha: .1), borderRadius: BorderRadius.circular(11)),
              child: Icon(kind.icon, size: 19, color: kind.color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (narrow) ...[pill, const SizedBox(height: 4)],
                Text('${serviceFrom(p)} → ${serviceTo(p)}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
                Text(driver.isEmpty ? 'Sin ${serviceWho(p)}' : driver,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: adminUiMuted)),
              ]),
            ),
            if (!narrow) ...[
              const SizedBox(width: 8),
              ConstrainedBox(constraints: const BoxConstraints(maxWidth: 190), child: pill),
            ],
          ]);
        }),
      ),
    );
  }

  Widget _day(DateTime now, bool phone, bool wide) {
    bool today(Object? raw) {
      final at = serviceDate(raw);
      return at != null && at.year == now.year && at.month == now.month && at.day == now.day;
    }

    final orders = rows.where((p) => today(p['created_at'])).toList();
    final done = rows.where((p) => p['state'] == 'fin').toList();
    final cancelled = rows.where((p) => p['state'] == 'canc').toList();
    final money = done.fold<double>(0, (sum, p) => sum + (double.tryParse(svText(p['total'])) ?? 0));
    final currency = done.map((p) => svText(p['currency'])).where((c) => c.isNotEmpty).firstOrNull ??
        (adminZoneCountry == 'BO' ? 'BOB' : 'CLP');
    final hours = adminOrdersPerHour(orders, now);
    final top = hours.fold(1, (m, h) => math.max(m, h.$2));
    const head = TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: adminUiMuted);
    Widget cell(String text, TextStyle style) =>
        Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9), child: Text(text, style: style));
    const rowLine = BoxDecoration(border: Border(bottom: BorderSide(color: adminUiLine)));
    return _card(phone, [
      const Text('Hoy', style: _title),
      const SizedBox(height: 10),
      _figures([
        ('Pedidos', '${orders.length}', adminUiInk),
        ('Completados', '${done.length}', svGreen),
        ('Cancelados', '${cancelled.length}', svRed),
        ('Cobrado', adminMoney(money, currency), adminUiInk),
      ], compact: wide),
      const SizedBox(height: 14),
      SizedBox(
        height: 120,
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, (h, n)) in hours.indexed)
            Expanded(
              child: Tooltip(
                message: '$h:00 · $n ${n == 1 ? 'pedido' : 'pedidos'}',
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: hours.length <= 14 ? 4 : 2),
                  child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                    Flexible(
                      child: Container(
                        key: ValueKey('hora-$h'),
                        height: 120 * math.max(.03, n / top),
                        constraints: const BoxConstraints(maxWidth: 34),
                        decoration: BoxDecoration(
                          color: h == now.hour ? adminUiBlue : const Color(0xFFBCD2FB),
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(hours.length <= 12 || (hours.length - 1 - i) % 3 == 0 ? '${h}h' : '',
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.visible,
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: adminUiMuted)),
                  ]),
                ),
              ),
            ),
        ]),
      ),
      if (kinds.isNotEmpty) ...[
        const SizedBox(height: 12),
        Table(
          columnWidths: const {0: FlexColumnWidth(1.4), 1: FlexColumnWidth(1), 2: FlexColumnWidth(1.2)},
          children: [
            TableRow(decoration: rowLine, children: [
              cell('Servicio', head),
              cell('Hechos', head),
              cell('Cancelados', head),
            ]),
            for (final k in kinds)
              TableRow(decoration: rowLine, children: [
                for (final text in [
                  serviceKinds[k]!.name,
                  '${done.where((p) => p['service'] == k).length}',
                  '${cancelled.where((p) => p['service'] == k).length}',
                ])
                  cell(text, const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: adminUiInk)),
              ]),
          ],
        ),
      ],
    ]);
  }
}
