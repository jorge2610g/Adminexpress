import 'package:flutter/material.dart';

import 'admin_csv_download.dart';
import 'admin_environment_store.dart';
import 'admin_module_ui.dart';
import 'admin_money_common.dart';
import 'admin_services_model.dart';
import 'admin_trip_ranking_export.dart' show adminCsvCell, adminCsvDate;
import 'core/admin_friendly_error.dart';
import 'core/admin_friendly_labels.dart';
import 'core/admin_money.dart';
import 'core/admin_ui.dart';
import 'core/admin_zone_clock.dart';

// Movimientos: cobros, suscripciones y ajustes del periodo.

class MoneyMovement {
  /// p: pedidos y viajes; s: suscripciones; a: ajustes.
  final String kind, title, detail, currency;
  final num amount;
  final Object? at;
  const MoneyMovement(this.kind, this.title, this.detail, this.amount, this.currency, this.at);
}

String moneyMovementsCsv(List<MoneyMovement> rows) {
  const kinds = {'p': 'Pedido o viaje', 's': 'Suscripción', 'a': 'Ajuste'};
  final lines = [
    ['Fecha', 'Tipo', 'Movimiento', 'Detalle', 'Monto', 'Moneda'].map(adminCsvCell).join(';'),
    for (final r in rows)
      [adminCsvDate(r.at), kinds[r.kind], r.title, r.detail, r.amount, r.currency].map(adminCsvCell).join(';'),
  ];
  return '﻿${lines.join('\r\n')}\r\n';
}

class MoneyMovementsTab extends StatefulWidget {
  const MoneyMovementsTab({
    super.key,
    required this.channel,
    required this.zoneId,
    required this.countryCode,
    required this.operator,
    this.withSubscriptions = true,
    MoneyRpc? rpc,
  }) : rpc = rpc ?? moneyRpc;

  final String channel;
  final String zoneId;
  final String? countryCode;
  final bool operator;
  final bool withSubscriptions;
  final MoneyRpc rpc;

  @override
  State<MoneyMovementsTab> createState() => _MoneyMovementsTabState();
}

class _MoneyMovementsTabState extends State<MoneyMovementsTab> {
  String period = 'today';
  DateTimeRange? custom;
  bool allZones = false;
  List<MoneyMovement>? rows;
  /// Solo existe si los cobros cargaron: sin ellos no se muestran cifras.
  Map<String, dynamic>? summary;
  final errors = <String>[];
  int asked = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  ({DateTime from, DateTime to}) _bounds() {
    final now = zoneNow();
    final today = DateTime(now.year, now.month, now.day);
    final range = custom;
    return switch (period) {
      'week' => (from: today.subtract(Duration(days: today.weekday - 1)), to: today.add(Duration(days: 8 - today.weekday))),
      'month' => (from: DateTime(now.year, now.month), to: DateTime(now.year, now.month + 1)),
      'custom' when range != null => (
          from: DateTime(range.start.year, range.start.month, range.start.day),
          to: DateTime(range.end.year, range.end.month, range.end.day + 1),
        ),
      _ => (from: today, to: today.add(const Duration(days: 1))),
    };
  }

  String _detail(Object? method, Object? status, Object? at) => [
        if ('${method ?? ''}'.isNotEmpty) friendlyPaymentMethod('$method'),
        if ('${status ?? ''}'.isNotEmpty) friendlyStatus('$status'),
        moneyWhen(at),
      ].where((e) => e.isNotEmpty).join(' · ');

  MoneyMovement _payment(Map<String, dynamic> r) {
    final name = '${r['payer_name'] ?? ''}';
    final what = r['delivery_id'] != null ? 'Pedido' : r['trip_id'] != null ? 'Viaje' : 'Pago';
    return MoneyMovement('p', name.isEmpty ? what : '$what · $name', _detail(r['method'], r['status'], r['created_at']),
        moneyNum(r['amount']), '${r['currency'] ?? r['currency_code'] ?? 'BOB'}', r['created_at']);
  }

  /// El operador no elige periodo: ve lo último, como lo entrega el servidor.
  bool _inRange(Object? at) {
    if (widget.operator) return true;
    final date = DateTime.tryParse('$at');
    if (date == null) return true;
    final local = zoneLocal(date), range = _bounds();
    return !local.isBefore(range.from) && local.isBefore(range.to);
  }

  /// Cobros y resumen del periodo, como los entrega el servidor a cada rol.
  Future<(List<Map<String, dynamic>>, Map<String, dynamic>)> _payments() async {
    if (widget.operator) {
      final data = moneyMap(await widget.rpc('admin_operator_payment_overview', {'p_zone_id': widget.zoneId, 'p_limit': 100}));
      return (moneyRows(data['recent']), {...data, 'totals_by_currency': data['paid_by_currency']});
    }
    final environment = AdminEnvironmentStore(widget.channel);
    if (environment.isPreview) {
      final recent = (await environment.previewList('payment_transactions'))
          .where((r) => _inRange(r['created_at']) && (allZones || r['zone_id']?.toString() == widget.zoneId))
          .toList();
      final totals = <String, num>{}, pending = <String, num>{};
      var paid = 0, waiting = 0;
      for (final row in recent) {
        final currency = '${row['currency'] ?? row['currency_code'] ?? 'BOB'}';
        totals[currency] = (totals[currency] ?? 0) + moneyNum(row['amount']);
        if (row['status'] == 'paid' || row['status'] == 'approved') {
          paid++;
        } else {
          waiting++;
          pending[currency] = (pending[currency] ?? 0) + moneyNum(row['amount']);
        }
      }
      return (recent, {'totals_by_currency': totals, 'pending_by_currency': pending, 'paid_count': paid, 'pending_count': waiting});
    }
    final range = _bounds();
    final data = moneyMap(await widget.rpc('admin_payment_overview_v2', {
      'p_from': zoneInstant(range.from).toIso8601String(),
      'p_to': zoneInstant(range.to).toIso8601String(),
      'p_zone_id': allZones ? null : widget.zoneId,
      'p_limit': 150,
      'p_offset': 0,
    }));
    return (moneyRows(data['recent']), moneyMap(data['summary']));
  }

  Future<List<MoneyMovement>> _subscriptions() async {
    if (!widget.withSubscriptions) return const [];
    MoneyMovement row(Map<String, dynamic> p, String name, String currency) => MoneyMovement(
        's', name.isEmpty ? 'Suscripción' : 'Suscripción · $name', _detail(p['provider'], p['status'] ?? 'pending', p['created_at']),
        moneyNum(p['amount']), '${p['currency_code'] ?? currency}', p['created_at']);

    if (widget.operator) {
      final data = moneyMap(await widget.rpc('admin_operator_subscription_overview', {'p_zone_id': widget.zoneId}));
      return [for (final p in moneyRows(data['payments'])) row(p, '', '${data['currency_code'] ?? ''}')];
    }
    final zones = moneyRows(await widget.rpc('admin_zone_list_for_country', {'p_country_code': widget.countryCode}))
        .where((z) => '${z['id']}' == widget.zoneId);
    final key = zones.isEmpty ? '' : '${zones.first['zone_key'] ?? ''}';
    if (key.isEmpty) return const [];
    final range = _bounds();
    final found = await Future.wait<dynamic>([
      widget.rpc('admin_subscription_payment_list_channel_v1', {
        'p_zone_key': key,
        'p_from': zoneInstant(range.from).toIso8601String(),
        'p_to': zoneInstant(range.to).toIso8601String(),
        'p_status': null,
        'p_limit': 100,
        'p_offset': 0,
        'p_channel': widget.channel,
      }),
      widget.rpc('admin_driver_subscriptions_channel_v1', {'p_search': '', 'p_zone_key': key, 'p_channel': widget.channel}),
    ]);
    final names = {for (final d in moneyRows(found[1])) '${d['driver_id']}': '${d['full_name'] ?? d['email'] ?? ''}'};
    return [
      for (final p in moneyRows(found[0]))
        row(p, names['${p['driver_id']}'] ?? '', '${zones.first['currency_code'] ?? 'BOB'}'),
    ];
  }

  Future<List<MoneyMovement>> _adjustments() async {
    final data = moneyMap(await widget.rpc('admin_finance_debts_v1',
        {'p_zone_id': widget.zoneId, 'p_status': 'pending', 'p_role': 'all', 'p_search': null, 'p_limit': 200}));
    return [
      for (final r in moneyRows(data['adjustments']))
        if (_inRange(r['created_at']))
          MoneyMovement(
              'a',
              'Ajuste · ${r['full_name'] ?? 'Usuario'}',
              [
                '${r['reason'] ?? ''}',
                '${adminMoney(r['balance_before'], '${r['currency_code']}')} → ${adminMoney(r['balance_after'], '${r['currency_code']}')}',
                moneyWhen(r['created_at']),
              ].where((e) => e.isNotEmpty).join(' · '),
              moneyNum(r['amount']),
              '${r['currency_code'] ?? ''}',
              r['created_at']),
    ];
  }

  Future<void> _load() async {
    final mine = ++asked;
    final failed = <String>[];
    Future<List<MoneyMovement>> read(String what, Future<List<MoneyMovement>> Function() run) async {
      try {
        return await run();
      } catch (e) {
        failed.add('$what: ${friendlyError(e)}');
        return const [];
      }
    }

    Map<String, dynamic>? figures;
    setState(() {
      rows = null;
      summary = null;
    });
    final found = await Future.wait([
      read('Cobros', () async {
        final (list, totals) = await _payments();
        figures = totals;
        return [for (final r in list) _payment(r)];
      }),
      read('Suscripciones', _subscriptions),
      read('Ajustes', _adjustments),
    ]);
    if (!mounted || mine != asked) return;
    final all = [for (final list in found) ...list]..sort((a, b) => '${b.at}'.compareTo('${a.at}'));
    setState(() {
      rows = all;
      summary = figures;
      errors
        ..clear()
        ..addAll(failed);
    });
  }

  Future<void> _pickDates() async {
    final now = DateTime.now(), today = DateTime(now.year, now.month, now.day);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 3),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: custom ?? DateTimeRange(start: today, end: today),
    );
    if (picked == null || !mounted) return;
    custom = picked;
    period = 'custom';
    _load();
  }

  String _totals(Object? raw) {
    final values = moneyMap(raw);
    return values.isEmpty ? '0' : moneyByCurrency({for (final e in values.entries) e.key: moneyNum(e.value)});
  }

  void _export() => adminDownloadTextFile(
      'movimientos-${DateTime.now().toIso8601String().substring(0, 10)}.csv', moneyMovementsCsv(rows!));

  @override
  Widget build(BuildContext context) {
    final range = custom;
    Widget pill(String label, bool on, VoidCallback onTap) =>
        AdminPillChoice(label: label, selected: on, onSelected: (_) => onTap());
    return AdminModulePage(
      onRefresh: _load,
      children: [
        if (widget.operator)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text(
                'Se muestran pagos vinculados a viajes o pedidos de esta zona. '
                'Los pagos globales o sin zona verificable permanecen con la administración central.',
                style: TextStyle(fontSize: 12.5, color: adminUiMuted)),
          )
        else
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              for (final (key, label) in const [('today', 'Hoy'), ('week', 'Semana'), ('month', 'Mes')])
                pill(label, period == key, () { period = key; _load(); }),
              OutlinedButton.icon(
                onPressed: _pickDates,
                icon: const Icon(Icons.date_range_outlined, size: 17),
                label: Text(period == 'custom' && range != null
                    ? '${range.start.day}/${range.start.month} – ${range.end.day}/${range.end.month}'
                    : 'Fecha'),
              ),
            ]),
          ),
        if (!widget.operator)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              pill('Esta ciudad', !allZones, () { allZones = false; _load(); }),
              pill('Todas las zonas', allZones, () { allZones = true; _load(); }),
            ]),
          ),
        if (errors.isNotEmpty) moneyError(errors.join('\n'), _load),
        if (summary != null) AdminFigures([
          ('Cobrado', _totals(summary!['totals_by_currency']), svGreen),
          if (!widget.operator) ('Pendiente', _totals(summary!['pending_by_currency']), svAmber),
          ('Pagos', '${summary!['paid_count'] ?? 0}', null),
          ('Pendientes', '${summary!['pending_count'] ?? 0}', null),
        ]),
        AdminBoard<MoneyMovement>(
          rows: rows,
          searchHint: 'Buscar movimiento',
          searchText: (r) => '${r.title} ${r.detail}',
          empty: 'Sin movimientos.',
          emptyIcon: Icons.receipt_long_outlined,
          tabs: [
            AdminBoardTab('todos', 'Todos', (_) => true),
            AdminBoardTab('p', 'Pedidos', (r) => r.kind == 'p'),
            if (widget.withSubscriptions) AdminBoardTab('s', 'Suscripciones', (r) => r.kind == 's'),
            AdminBoardTab('a', 'Ajustes', (r) => r.kind == 'a'),
          ],
          trailing: [
            if (adminNarrow(context))
              IconButton(tooltip: 'Exportar', onPressed: rows == null || rows!.isEmpty ? null : _export, icon: const Icon(Icons.download_rounded))
            else
              OutlinedButton.icon(
                onPressed: rows == null || rows!.isEmpty ? null : _export,
                icon: const Icon(Icons.download_rounded, size: 18),
                label: const Text('Exportar'),
              ),
          ],
          row: (_, r) => AdminRow(
            icon: switch (r.kind) { 's' => Icons.workspace_premium_outlined, 'a' => Icons.tune_rounded, _ => Icons.receipt_long_outlined },
            title: r.title,
            subtitle: r.detail,
            value: moneyAmount(adminMoney(r.amount, r.currency)),
          ),
        ),
      ],
    );
  }
}
