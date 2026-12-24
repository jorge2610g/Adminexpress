import 'package:flutter/material.dart';

import 'admin_money_approvals.dart';
import 'admin_money_balances.dart';
import 'admin_money_common.dart';
import 'admin_money_methods.dart';
import 'admin_money_movements.dart';
import 'admin_money_subscriptions.dart';
import 'admin_operator_subscriptions.dart';
import 'admin_rules.dart';

/// Dinero: por aprobar, movimientos, saldos, suscripciones y formas de pago en una sola fila de pestañas.
class AdminMoneyPage extends StatefulWidget {
  const AdminMoneyPage({
    super.key,
    required this.zoneId,
    required this.zoneName,
    required this.countryCode,
    required this.role,
    this.channel = 'production',
    this.subscriptionsChannel = 'production',
    this.cutsChannel = 'production',
    this.payments = true,
    this.subscriptions = true,
    this.canEdit = true,
    this.canWithdraw = false,
    this.canAdjust = false,
    this.canSettle = false,
    this.canDebtLimits = false,
    this.movements = true,
    this.allowPreview = true,
    this.walletRules = const [],
    this.initialTab = 'aprobar',
    this.onOpenPerson,
    this.onChanged,
    this.rpc,
  });

  final String zoneId;
  final String zoneName;
  final String? countryCode;
  final String role;
  final String channel;
  final String subscriptionsChannel;
  final String cutsChannel;

  /// Qué pestañas abre la cuenta.
  final bool payments;
  final bool subscriptions;
  final bool canEdit;

  /// Pagar o rechazar retiros.
  final bool canWithdraw;

  /// payments.adjust_wallet, payments.settle_debt y payments.debt_limits.
  final bool canAdjust, canSettle, canDebtLimits;

  /// Sección 9.
  final bool movements;
  final bool allowPreview;

  /// Interruptores de la billetera, por ciudad y entorno.
  final List<AdminRuleGroup> walletRules;
  /// aprobar, mov, saldos, sus o formas.
  final String initialTab;
  final Future<void> Function(String userId, bool driver)? onOpenPerson;
  final VoidCallback? onChanged;
  final MoneyRpc? rpc;

  @override
  State<AdminMoneyPage> createState() => _AdminMoneyPageState();
}

class _AdminMoneyPageState extends State<AdminMoneyPage> {
  late String tab = widget.initialTab;
  MoneyApprovals? approvals;

  bool get _operator => widget.role == 'operator';
  bool get _superAdmin => widget.role == 'super_admin';

  @override
  void initState() {
    super.initState();
    if (widget.payments) {
      approvals = MoneyApprovals(
        zoneId: widget.zoneId,
        channel: widget.channel,
        cutsChannel: widget.cutsChannel,
        withCuts: _superAdmin,
        withTopups: _superAdmin,
        rpc: widget.rpc,
      )..load();
    }
  }

  @override
  void dispose() {
    approvals?.dispose();
    super.dispose();
  }

  List<(String, AdminModuleTab)> _tabs() => [
        if (widget.payments) ...[
          (
            'aprobar',
            AdminModuleTab('Por aprobar', Icons.task_alt_rounded,
                (_) => MoneyApprovalsTab(data: approvals!, canEdit: widget.canEdit, canWithdraw: widget.canWithdraw),
                count: approvals!.complete ? approvals!.count : null),
          ),
        ],
        if (widget.movements)
          (
            'mov',
            AdminModuleTab('Movimientos', Icons.receipt_long_outlined, (_) => MoneyMovementsTab(
                  key: ValueKey('mov-${widget.channel}'),
                  channel: widget.channel,
                  zoneId: widget.zoneId,
                  countryCode: widget.countryCode,
                  operator: _operator,
                  withSubscriptions: widget.subscriptions,
                  rpc: widget.rpc,
                )),
          ),
        if (widget.payments)
          (
            'saldos',
            AdminModuleTab('Saldos', Icons.account_balance_wallet_outlined, (_) => MoneyBalancesTab(
                  zoneId: widget.zoneId,
                  zoneName: widget.zoneName,
                  canAdjust: widget.canAdjust,
                  canSettle: widget.canSettle,
                  onOpenPerson: widget.onOpenPerson,
                  onChanged: widget.onChanged,
                  rpc: widget.rpc,
                )),
          ),
        if (widget.subscriptions)
          (
            'sus',
            AdminModuleTab(
                'Suscripciones',
                Icons.workspace_premium_outlined,
                (_) => _operator
                    ? AdminOperatorSubscriptionsPage(zoneId: widget.zoneId, zoneName: widget.zoneName, canEdit: widget.canEdit)
                    : AdminDriverSubscriptionsPage(
                        channel: widget.subscriptionsChannel,
                        countryCode: widget.countryCode,
                        zoneId: widget.zoneId,
                        canEdit: widget.canEdit,
                      )),
          ),
        if (widget.payments)
          (
            'formas',
            AdminModuleTab('Formas de pago', Icons.credit_card_rounded, (_) => MoneyMethodsTab(
                  channel: widget.channel,
                  zoneId: widget.zoneId,
                  countryCode: widget.countryCode,
                  zoneName: widget.zoneName,
                  canEdit: widget.canEdit,
                  canDebtLimits: widget.canDebtLimits,
                  canWithdrawalRules: _superAdmin && widget.canEdit,
                  central: !_operator,
                  canEditRules: _superAdmin && widget.canEdit,
                  allowPreview: widget.allowPreview,
                  walletRules: widget.walletRules,
                  rpc: widget.rpc,
                )),
          ),
      ];

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: approvals ?? const AlwaysStoppedAnimation(0),
        builder: (context, _) {
          final tabs = _tabs();
          final selected = tabs.indexWhere((t) => t.$1 == tab);
          final data = approvals;
          final side = MediaQuery.sizeOf(context).width < 700 ? 12.0 : 22.0;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (data != null && data.complete)
              Padding(
                padding: EdgeInsets.fromLTRB(side, 12, side, 0),
                child: Text(data.count == 0 ? 'Nada por aprobar' : '${data.count} por aprobar · ${data.total}',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
              ),
            Expanded(
              child: AdminModuleTabs(
                tabs: [for (final t in tabs) t.$2],
                selected: selected < 0 ? 0 : selected,
                onSelected: (i) => setState(() => tab = tabs[i].$1),
              ),
            ),
          ]);
        },
      );
}
