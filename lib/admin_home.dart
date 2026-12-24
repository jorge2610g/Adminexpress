import 'dart:math' as math;

import 'package:flutter/material.dart';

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

/// Pedidos de hoy por hora, desde la primera hora con pedidos hasta la actual (mínimo 8 barras).
List<(int, int)> adminOrdersPerHour(List<ServiceRow> today, DateTime now) {
  final count = List.filled(24, 0);
  for (final p in today) {
    count[serviceDate(p['created_at'])!.hour]++;
  }
  final first = count.indexWhere((n) => n > 0);
  if (first < 0) return const [];
  final last = math.max(now.hour, count.lastIndexWhere((n) => n > 0));
  final from = math.max(0, math.min(first, last - 7));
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
      child: ListView(padding: EdgeInsets.fromLTRB(pad, 14, pad, 30), children: [
        Text('${adminGreeting(now.hour)}${name.isEmpty ? '' : ', $name'}',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: adminUiInk)),
        Text(
            total == 0
                ? 'Todo en orden'
                : total == 1
                    ? '1 cosa espera por ti'
                    : '$total cosas esperan por ti',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: adminUiMuted)),
        const SizedBox(height: 14),
        if (pending.isEmpty)
          _card([
            const Icon(Icons.task_alt_rounded, size: 38, color: svGreen),
            const SizedBox(height: 8),
            const Text('No hay nada pendiente.',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          ])
        else
          LayoutBuilder(builder: (context, box) {
            final columns = box.maxWidth < 620 ? 1 : box.maxWidth < 900 ? 2 : 3;
            const gap = 12.0;
            final width = ((box.maxWidth - gap * (columns - 1)) / columns).floorToDouble();
            return Wrap(spacing: gap, runSpacing: gap, children: [
              for (final t in pending) SizedBox(width: width, child: _task(t)),
            ]);
          }),
        const SizedBox(height: 14),
        LayoutBuilder(builder: (context, box) {
          final live = _live();
          final day = _day(now);
          if (box.maxWidth < 860) return Column(children: [live, const SizedBox(height: 14), day]);
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: live),
            const SizedBox(width: 14),
            Expanded(child: day),
          ]);
        }),
      ]),
    );
  }

  static Widget _card(List<Widget> children) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFDDE6F0))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );

  static const _title = TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900, color: adminUiInk);

  Widget _task(AdminHomeTask t) => Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFFDDE6F0))),
        child: InkWell(
          onTap: t.onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            constraints: const BoxConstraints(minHeight: 74),
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Container(
                constraints: const BoxConstraints(minWidth: 42),
                height: 42,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: t.color.withValues(alpha: .13), borderRadius: BorderRadius.circular(12)),
                child: Text(t.count > 999 ? '999+' : '${t.count}',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: t.color)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: adminUiInk)),
                  Text(t.help, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: adminUiMuted)),
                ]),
              ),
              const SizedBox(width: 8),
              Icon(t.icon, color: t.color, size: 22),
            ]),
          ),
        ),
      );

  /// Cifras seguidas en una franja; en el teléfono, de dos en dos.
  static Widget _figures(List<(String, String, Color)> items) => LayoutBuilder(builder: (context, box) {
        final columns = box.maxWidth < 430 ? 2 : items.length;
        final width = (box.maxWidth / columns).floorToDouble();
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: ColoredBox(
            color: const Color(0xFFF8FAFC),
            child: Wrap(children: [
              for (final (label, value, color) in items)
                Container(
                  width: width,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: adminUiMuted)),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: color)),
                    ),
                  ]),
                ),
            ]),
          ),
        );
      });

  Widget _live() {
    final open = rows.where((p) => serviceInTab(p, 'En curso') || serviceInTab(p, 'Buscando')).toList();
    int metric(String key) => (metrics[key] as num?)?.toInt() ?? 0;
    return _card([
      SizedBox(
        height: 40,
        child: Row(children: [
          const Expanded(child: Text('Ahora mismo', style: _title)),
          if (onMap != null) TextButton(onPressed: onMap, child: const Text('Ver mapa')),
        ]),
      ),
      const SizedBox(height: 8),
      _figures([
        ('En curso', '${open.length}', adminUiInk),
        ('Buscando', '${open.where((p) => p['state'] == 'busca').length}', svAmber),
        ('Conectados', '${metric('drivers_online')}', svGreen),
        ('Libres', '${metric('drivers_available')}', adminUiInk),
      ]),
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
    final pill = AdminStatusPill(label: label, color: color);
    return InkWell(
      onTap: onOpen == null ? null : () => onOpen!(svText(p['id'])),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: adminUiLine))),
        child: LayoutBuilder(builder: (context, box) {
          final narrow = box.maxWidth < 420;
          return Row(children: [
            AdminIconTile(icon: kind.icon, size: 36, color: kind.color, background: kind.color.withValues(alpha: .1)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (narrow) ...[pill, const SizedBox(height: 4)],
                Text('${serviceFrom(p)} → ${serviceTo(p)}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
                Text(driver.isEmpty ? 'Sin ${serviceWho(p)}' : driver,
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: adminUiMuted)),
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

  Widget _day(DateTime now) {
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
    const head = TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: adminUiMuted);
    return _card([
      const SizedBox(height: 40, child: Align(alignment: Alignment.centerLeft, child: Text('Hoy', style: _title))),
      const SizedBox(height: 8),
      _figures([
        ('Pedidos', '${orders.length}', adminUiInk),
        ('Completados', '${done.length}', svGreen),
        ('Cancelados', '${cancelled.length}', svRed),
        ('Cobrado', adminMoney(money, currency), adminUiInk),
      ]),
      if (hours.isNotEmpty) ...[
        const SizedBox(height: 16),
        const Text('Pedidos por hora', style: head),
        const SizedBox(height: 6),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final (i, (h, n)) in hours.indexed)
            Expanded(
              child: Tooltip(
                message: '$h:00 · $n ${n == 1 ? 'pedido' : 'pedidos'}',
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (hours.length <= 14) Text(n == 0 ? '' : '$n', style: head.copyWith(fontSize: 11)),
                  Container(
                    height: 4 + 78 * n / top,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    constraints: const BoxConstraints(maxWidth: 34),
                    decoration: BoxDecoration(
                      color: h == now.hour ? adminUiBlue : const Color(0xFFBFD3F9),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(hours.length <= 12 || (hours.length - 1 - i) % 3 == 0 ? '${h}h' : '',
                      maxLines: 1, softWrap: false, overflow: TextOverflow.visible, style: head.copyWith(fontSize: 11)),
                ]),
              ),
            ),
        ]),
      ],
      if (kinds.isNotEmpty) ...[
        const SizedBox(height: 14),
        Table(
          columnWidths: const {0: FlexColumnWidth(1.4)},
          children: [
            const TableRow(children: [
              Padding(padding: EdgeInsets.only(bottom: 6), child: Text('Servicio', style: head)),
              Text('Hechos', textAlign: TextAlign.right, style: head),
              Text('Cancelados', textAlign: TextAlign.right, style: head),
            ]),
            for (final k in kinds)
              TableRow(
                decoration: const BoxDecoration(border: Border(top: BorderSide(color: adminUiLine))),
                children: [
                  for (final (i, text) in [
                    serviceKinds[k]!.name,
                    '${done.where((p) => p['service'] == k).length}',
                    '${cancelled.where((p) => p['service'] == k).length}',
                  ].indexed)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: Text(text,
                          textAlign: i == 0 ? TextAlign.left : TextAlign.right,
                          style: TextStyle(fontSize: 13, fontWeight: i == 0 ? FontWeight.w800 : FontWeight.w700)),
                    ),
                ],
              ),
          ],
        ),
      ],
    ]);
  }
}
