import 'package:flutter/material.dart';

import 'admin_module_ui.dart';

import 'core/admin_controls.dart';
import 'admin_csv_download.dart';
import 'admin_debt_management.dart';
import 'admin_money_common.dart';
import 'admin_people_board.dart';
import 'admin_person_money.dart';
import 'admin_services_model.dart';
import 'admin_wallets_helpers.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_money.dart';

// Saldos: la billetera de cada persona de la ciudad, sus deudas y sus ajustes.

const moneyBalanceTabs = [('all', 'Todos'), ('debt', 'Con deuda'), ('balance', 'Con saldo'), ('driver', 'Conductores'), ('passenger', 'Clientes')];

(String, String) _filters(String tab) => switch (tab) {
      'driver' || 'passenger' => (tab, 'all'),
      _ => ('all', tab),
    };

class MoneyBalancesTab extends StatefulWidget {
  const MoneyBalancesTab({
    super.key,
    required this.zoneId,
    required this.zoneName,
    this.canAdjust = false,
    this.canSettle = false,
    this.onOpenPerson,
    this.onChanged,
    MoneyRpc? rpc,
  }) : rpc = rpc ?? moneyRpc;

  final String zoneId;
  final String zoneName;
  final bool canAdjust;
  final bool canSettle;
  final Future<void> Function(String userId, bool driver)? onOpenPerson;
  final VoidCallback? onChanged;
  final MoneyRpc rpc;

  @override
  State<MoneyBalancesTab> createState() => _MoneyBalancesTabState();
}

class _MoneyBalancesTabState extends State<MoneyBalancesTab> {
  // La lista solo pide la pestaña que se ve: es la que se exporta.
  String shownTab = moneyBalanceTabs.first.$1, shownSearch = '';

  /// Número de la última petición: una respuesta atrasada no cambia nada de lo que se ve.
  int asked = 0;
  Set<String> debtors = const {};
  String currency = '';
  int revision = 0;

  Future<Map<String, dynamic>> _list(String search, String tab, int limit, int offset) async {
    final (role, filter) = _filters(tab);
    return moneyMap(await widget.rpc('admin_wallets_list_v1', {
      'p_zone_id': widget.zoneId,
      'p_role': role,
      'p_filter': filter,
      'p_search': search.isEmpty ? null : search,
      'p_limit': limit,
      'p_offset': offset,
    }));
  }

  /// Quién tiene deudas pendientes (cancelaciones o ajustes).
  Future<Set<String>> _debtors() async {
    final params = {'p_zone_id': widget.zoneId, 'p_status': 'pending', 'p_role': 'all', 'p_search': null, 'p_limit': 200};
    try {
      final found = await Future.wait(
          [widget.rpc('admin_finance_debts_v1', params), widget.rpc('admin_finance_adjustment_debts_v1', params)]);
      return {for (final v in found) for (final d in moneyRows(moneyMap(v)['debts'])) '${d['user_id']}'};
    } catch (_) {
      return const {};
    }
  }

  /// El servidor entrega de a 200 como máximo.
  Future<(List<Map<String, dynamic>>, int, String?)> _fetch(String search, String tab, int limit) async {
    String? pageCurrency;
    final rows = <Map<String, dynamic>>[];
    var total = 0;
    do {
      final page = await _list(search, tab, limit - rows.length > 200 ? 200 : limit - rows.length, rows.length);
      final next = moneyRows(page['rows']);
      rows.addAll(next);
      total = moneyNum(page['total']).toInt();
      pageCurrency = '${page['currency_code'] ?? pageCurrency}';
      if (next.isEmpty) break;
    } while (rows.length < limit && rows.length < total);
    return (rows, total, pageCurrency);
  }

  Future<void> _export() async {
    final tab = shownTab;
    try {
      final (rows, _, _) = await _fetch(shownSearch, tab, 5000);
      adminDownloadTextFile('billeteras-$tab-${DateTime.now().toIso8601String().substring(0, 10)}.csv', adminWalletsCsv(rows));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo exportar: ${friendlyError(e)}')));
    }
  }

  Future<Map<String, dynamic>> _load(String search, String tab, int limit, int offset) async {
    final mine = ++asked, zone = widget.zoneId;
    shownTab = tab;
    shownSearch = search;
    final (rows, total, pageCurrency) = await _fetch(search, tab, limit);
    var owing = const <String>{};

    final counts = <String, int>{tab: total};
    Map<String, dynamic> overview = {};
    await Future.wait([
      for (final (key, _) in moneyBalanceTabs)
        if (key != tab) _list(search, key, 1, 0).then((v) => counts[key] = moneyNum(v['total']).toInt()),
      widget.rpc('admin_wallets_overview_v1', {'p_zone_id': widget.zoneId}).then((v) => overview = moneyMap(v)),
      _debtors().then((v) => owing = v),
    ]);
    final code = '${overview['currency_code'] ?? pageCurrency ?? currency}';
    if (mine == asked && zone == widget.zoneId) {
      debtors = owing;
      currency = code;
    }
    return {'rows': rows, 'counts': counts, 'overview': overview, 'currency_code': code};
  }

  void _changed() {
    if (!mounted) return;
    setState(() => revision++);
    widget.onChanged?.call();
  }

  Future<void> _openDetail(String userId) async {
    final Map<String, dynamic> data;
    try {
      data = moneyMap(await widget.rpc('admin_wallet_detail_v1', {'p_zone_id': widget.zoneId, 'p_user_id': userId}));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
      return;
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => _WalletDetailDialog(
        data: data,
        canEdit: widget.canAdjust,
        money: (amount, [code]) => adminMoney(amount, code ?? currency),
        dateTime: (v) => moneyWhen(v).isEmpty ? '—' : moneyWhen(v),
        onAdjust: () async {
          Navigator.of(dialogContext).pop();
          final user = moneyMap(data['user']);
          await _adjust('${user['id'] ?? ''}', '${user['full_name'] ?? 'Usuario'}', data['balance'], '${data['currency_code'] ?? currency}');
        },
      ),
    );
  }

  Future<void> _adjust(String userId, String name, Object? balance, String code) async {
    final done = await adjustPersonWallet(context,
        zoneId: widget.zoneId, userId: userId, name: name, balance: balance, currency: code);
    if (done) _changed();
  }

  /// Deudas y ajustes de la ciudad, o de una persona.
  Future<void> _openDebts([String search = '']) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(14),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680, maxHeight: 760),
          child: Column(children: [
            Expanded(child: AdminDebtManagementPage(zoneId: widget.zoneId, zoneName: widget.zoneName, initialSearch: search, canAdjust: widget.canAdjust, canSettle: widget.canSettle, rpc: widget.rpc, onClose: () => Navigator.pop(ctx))),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar'))),
            ),
          ]),
        ),
      ),
    );
    _changed();
  }

  static String _name(Map r) => svText(r['full_name']).isEmpty ? 'Sin nombre' : svText(r['full_name']);

  Widget _person(ServiceRow r) => PersonName(
        name: _name(r),
        detail: [
          r['role'] == 'driver' ? 'Conductor' : 'Cliente',
          if (moneyNum(r['pending_withdrawals']) > 0) 'Retiros pendientes: ${r['pending_withdrawals']}',
        ].where((e) => e.isNotEmpty).join(' · '),
      );

  Widget _balance(ServiceRow r) => moneyAmount(
      adminMoney(r['balance'], svText(r['currency_code'])), moneyNum(r['balance']) < 0 ? svRed : svInk);

  Widget _balanceCell(ServiceRow r) => Align(alignment: Alignment.centerRight, child: _balance(r));

  List<PeopleAction> _actions(ServiceRow r) {
    final id = svText(r['user_id']);
    return [
      if (widget.onOpenPerson != null)
        PeopleAction(Icons.open_in_new_rounded, 'Abrir ficha', () => widget.onOpenPerson!(id, r['role'] == 'driver')),
      PeopleAction(Icons.receipt_long_rounded, 'Ver billetera', () => _openDetail(id)),
      if (widget.canAdjust)
        PeopleAction(Icons.tune_rounded, 'Ajustar saldo', () => _adjust(id, _name(r), r['balance'], svText(r['currency_code']))),
      if (widget.canSettle && (moneyNum(r['balance']) < 0 || debtors.contains(id)))
        PeopleAction(Icons.check_circle_outline, 'Dar deuda por pagada', () => _openDebts(svText(r['full_name']))),
    ];
  }

  String _summary(Map<String, dynamic> data) {
    final o = moneyMap(data['overview']), code = '${data['currency_code']}';
    return 'Saldo total ${adminMoney(o['total_balance'], code)} · por pagar a conductores ${adminMoney(o['driver_payable'], code)} · '
        'saldo de clientes ${adminMoney(o['client_balance'], code)} · '
        'deuda ${adminMoney(o['debt_total'], code)} · ${o['processed_today'] ?? 0} procesados hoy';
  }

  @override
  Widget build(BuildContext context) => AdminPeopleBoard(
        title: '',
        subtitle: _summary,
        summaryBelow: true,
        headerActions: [
          Builder(
            builder: (context) => AdminSmallButtons(child: OutlinedButton.icon(
                onPressed: _openDebts,
                icon: const Icon(Icons.account_balance_outlined, size: 17),
                label: const Text('Deudas y ajustes'))),
          ),
        ],
        searchHint: 'Buscar persona',
        tabs: moneyBalanceTabs,
        empty: 'Nadie en esta lista.',
        loader: _load,
        revision: revision,
        onOpen: (r) => _openDetail(svText(r['user_id'])),
        onExport: _export,
        actions: _actions,
        // El hueco de la derecha es el del menú de la fila.
        narrowRow: (r, _) => Padding(
            padding: const EdgeInsets.only(right: 34),
            child: Row(children: [Expanded(child: _person(r)), const SizedBox(width: 8), _balance(r)])),
        columns: [
          PeopleColumn('', 0, (r, _) => _person(r)),
          PeopleColumn('', 150, (r, _) => _balanceCell(r)),
        ],
      );
}

class _WalletDetailDialog extends StatelessWidget {
  const _WalletDetailDialog({
    required this.data,
    required this.canEdit,
    required this.money,
    required this.dateTime,
    required this.onAdjust,
  });

  final Map<String, dynamic> data;
  final bool canEdit;
  final String Function(dynamic, [String?]) money;
  final String Function(dynamic) dateTime;
  final VoidCallback onAdjust;

  Map<String, dynamic> _map(dynamic v) =>
      v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

  Widget _stat(String label, String value) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFF4F6FB),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: const TextStyle(fontSize: 12, color: Colors.black54)),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final user = _map(data['user']);
    final code = (data['currency_code'] ?? '').toString();
    final isDriver = user['role'] == 'driver';
    final earnings = _map(data['earnings']);
    final pending = _map(data['pending_withdrawals']);
    final settle = _map(data['settle']);
    final transactions = data['recent_transactions'] is List
        ? (data['recent_transactions'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList()
        : <Map<String, dynamic>>[];

    Widget earningsRow(String label, Map<String, dynamic> e) {
      final trips = (e['trips'] as num?)?.toInt() ?? 0;
      final deliveries = (e['deliveries'] as num?)?.toInt() ?? 0;
      final total = ((e['trips_total'] as num?) ?? 0) +
          ((e['deliveries_total'] as num?) ?? 0);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          SizedBox(width: 70, child: Text(label)),
          Expanded(
            child: Text(
                '$trips viajes${deliveries > 0 ? ' · $deliveries entregas' : ''}'),
          ),
          Text(money(total, code),
              style: const TextStyle(fontWeight: FontWeight.w800)),
        ]),
      );
    }

    return AlertDialog(
      titlePadding: adminTitlePadding(context), title: AdminDialogHeader(child: Text('Detalle de billetera (${isDriver ? 'Conductor' : 'Cliente'})')),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(user['full_name']?.toString() ?? 'Usuario',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800)),
              Text('${user['email'] ?? ''}  ${user['phone'] ?? ''}'),
              const SizedBox(height: 12),
              Wrap(spacing: 10, runSpacing: 10, children: [
                _stat('Balance actual', money(data['balance'], code)),
                _stat('Moneda', code),
                _stat('Transacciones', '${data['tx_count'] ?? 0}'),
                if (isDriver)
                  _stat('Estado',
                      (user['online_status'] ?? 'offline').toString().toUpperCase()),
              ]),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF4F6FB),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Neto a liquidar',
                        style: TextStyle(fontSize: 12, color: Colors.black54)),
                    const SizedBox(height: 4),
                    Text(
                      adminWalletSettleText(settle['net'], code),
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 16),
                    ),
                  ],
                ),
              ),
              if (isDriver) ...[
                const SizedBox(height: 14),
                const Text('Ganancias',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                earningsRow('Hoy', _map(earnings['today'])),
                earningsRow('7 días', _map(earnings['week'])),
                earningsRow('Este mes', _map(earnings['month'])),
              ],
              const SizedBox(height: 12),
              Text('Retiros pendientes: ${pending['count'] ?? 0}'
                  '${(pending['count'] as num? ?? 0) > 0 ? ' (${money(pending['amount'], code)})' : ''}'),
              Text('Creada: ${dateTime(data['created_at'])}'),
              Text('Última actividad: ${dateTime(data['last_activity'])}'),
              const SizedBox(height: 14),
              const Text('Últimos movimientos',
                  style: TextStyle(fontWeight: FontWeight.w800)),
              if (transactions.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text('Sin movimientos.'),
                ),
              for (final t in transactions)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(children: [
                    Expanded(
                      child: Text(
                        '${dateTime(t['created_at'])} · ${t['reference'] ?? t['type']}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ),
                    Text(
                      money(t['amount'], code),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: ((t['amount'] as num?) ?? 0) < 0
                            ? const Color(0xFFB3261E)
                            : const Color(0xFF0A6B49),
                      ),
                    ),
                  ]),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: const Text('Cerrar')),
        if (canEdit)
          FilledButton.icon(
            onPressed: onAdjust,
            icon: const Icon(Icons.tune_rounded),
            label: const Text('Ajustar saldo'),
          ),
      ],
    );
  }
}
