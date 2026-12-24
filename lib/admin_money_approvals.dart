import 'package:flutter/material.dart';

import 'core/admin_controls.dart';
import 'admin_environment_store.dart';
import 'admin_module_ui.dart';
import 'admin_money_common.dart';
import 'admin_people_board.dart';
import 'admin_services_dialogs.dart';
import 'admin_services_model.dart';
import 'admin_withdrawal_settings.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_money.dart';
import 'core/admin_ui.dart';
import 'core/supabase_client.dart';

// Por aprobar: retiros, recargas y cortes de locales que esperan respuesta.

/// Lo que espera respuesta. Las acciones y sus permisos las decide el servidor.
class MoneyApprovals extends ChangeNotifier {
  MoneyApprovals({
    required this.zoneId,
    required this.channel,
    required this.cutsChannel,
    this.withCuts = false,
    this.withTopups = false,
    MoneyRpc? rpc,
  }) : rpc = rpc ?? moneyRpc;

  final String zoneId;
  final String channel;
  final String cutsChannel;
  final bool withCuts;

  /// Ver y aprobar recargas es solo del super administrador (lo decide el servidor).
  final bool withTopups;
  final MoneyRpc rpc;

  List<Map<String, dynamic>>? withdrawals, topups, cuts;
  final errors = <String>[];
  final busy = <String>{};
  bool _disposed = false;
  int _asked = 0;

  bool get loading => withdrawals == null || topups == null || cuts == null;
  int get count => loading ? 0 : withdrawals!.length + topups!.length + cuts!.length;

  /// La cuenta solo vale si todo cargó.
  bool get complete => !loading && errors.isEmpty;

  /// Total de lo pendiente, una cifra por moneda.
  String get total {
    final totals = <String, num>{};
    for (final (rows, key) in [(withdrawals, 'currency'), (topups, 'currency'), (cuts, 'currency_code')]) {
      for (final r in rows ?? const <Map<String, dynamic>>[]) {
        final code = '${r[key] ?? r['currency_code'] ?? ''}'.toUpperCase();
        totals[code] = (totals[code] ?? 0) + moneyNum(r['amount']);
      }
    }
    return moneyByCurrency(totals);
  }

  bool get _preview => AdminEnvironmentStore(channel).isPreview;

  Future<List<Map<String, dynamic>>> fetchWithdrawals(String status) async => moneyRows(moneyMap(await rpc(
      'admin_wallet_withdrawals_v1', {'p_zone_id': zoneId, 'p_status': status, 'p_search': null, 'p_limit': 100}))['rows']);

  Future<List<Map<String, dynamic>>> fetchTopups(String? status) async {
    if (_preview) {
      final all = await AdminEnvironmentStore(channel).previewList('wallet_topups');
      return all.where((r) => status == null || (r['status'] ?? 'pending') == status).toList();
    }
    return moneyRows(await rpc('admin_topup_requests', {'p_status': status}));
  }

  Future<List<Map<String, dynamic>>> _fetchCuts() async {
    if (!withCuts) return const [];
    final data = moneyMap(await rpc('admin_marketplace_settlements_v1', {'p_zone_id': zoneId, 'p_channel': cutsChannel}));
    if (data['can_review'] != true) return const [];
    return [
      for (final c in moneyRows(data['cuts']))
        if (c['status'] == 'under_review') c,
    ];
  }

  Future<void> load() async {
    final mine = ++_asked;
    final failed = <String>[];
    Future<List<Map<String, dynamic>>> read(String what, Future<List<Map<String, dynamic>>> Function() run) async {
      try {
        return await run();
      } catch (e) {
        failed.add('$what: ${friendlyError(e)}');
        return const [];
      }
    }

    final found = await Future.wait([
      read('Retiros', () => fetchWithdrawals('pending')),
      read('Recargas', () async => withTopups ? fetchTopups('pending') : const []),
      read('Cortes', _fetchCuts),
    ]);
    if (_disposed || mine != _asked) return;
    errors
      ..clear()
      ..addAll(failed);
    withdrawals = found[0];
    topups = found[1];
    cuts = found[2];
    notifyListeners();
  }

  Future<void> _run(BuildContext context, String id, String done, Future<void> Function() run) async {
    final messenger = ScaffoldMessenger.of(context);
    busy.add(id);
    notifyListeners();
    try {
      await run();
      messenger.showSnackBar(SnackBar(content: Text(done)));
      await load();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    } finally {
      busy.remove(id);
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> resolveWithdrawal(BuildContext context, Map<String, dynamic> w, String action) async {
    final currency = '${w['currency'] ?? ''}';
    final fee = moneyNum(w['fee_amount']);
    final detail = [
      '${w['full_name'] ?? 'Usuario'}',
      if (action != 'pay')
        'Retiro de ${adminMoney(w['amount'], currency)}'
      else ...[
        'Neto a pagar: ${adminMoney(fee > 0 ? w['net_amount'] : w['amount'], currency)}',
        if (fee > 0) 'Bruto ${adminMoney(w['amount'], currency)} · comisión ${adminMoney(fee, currency)}',
      ],
    ].join('\n');
    final id = '${w['id']}';
    final note = await askMoneyNote(context,
        title: action == 'pay' ? 'Marcar retiro como pagado' : 'Rechazar retiro',
        detail: detail,
        required: action == 'reject');
    if (note == null || !context.mounted) return;
    await _run(context, id, action == 'pay' ? 'Retiro pagado. Se descontó de la billetera.' : 'Retiro rechazado.', () async {
      await rpc('admin_resolve_wallet_withdrawal_v1',
          {'p_zone_id': zoneId, 'p_request_id': id, 'p_action': action, 'p_note': note.isEmpty ? null : note});
    });
  }

  Future<void> resolveTopup(BuildContext context, Map<String, dynamic> row, String status) async {
    final approved = status == 'approved';
    final ok = await adminConfirm(
      context,
      title: approved ? 'Aprobar recarga' : 'Rechazar recarga',
      text: '${approved ? 'Se acreditará ' : 'Se rechazará la solicitud de '}'
          '${adminMoney(row['amount'], '${row['currency'] ?? row['currency_code'] ?? ''}')} para ${row['full_name'] ?? 'este usuario'}.',
      action: approved ? 'Aprobar' : 'Rechazar',
      danger: !approved,
    );
    if (!ok || !context.mounted) return;
    await _run(context, '${row['id']}', approved ? 'Recarga aprobada y saldo acreditado.' : 'Recarga rechazada.', () async {
      if (_preview) {
        await AdminEnvironmentStore(channel).previewUpsert('wallet_topups', AdminEnvironmentStore.recordKey(row),
            {...row, 'status': status, 'resolved_at': DateTime.now().toUtc().toIso8601String()});
      } else {
        await rpc('admin_resolve_wallet_topup', {'p_request_id': row['id'], 'p_status': status});
      }
    });
  }

  Future<void> reviewCut(BuildContext context, Map<String, dynamic> cut, bool approve) async {
    final amount = adminMoney(cut['amount'], '${cut['currency_code'] ?? ''}');
    final ok = await adminConfirm(
      context,
      title: approve ? 'Confirmar dinero recibido' : 'Rechazar aviso',
      text: approve
          ? '¿Verificaste en la cuenta de Express que llegó el pago de $amount de ${cut['merchant_name']}? '
              'Se cierra el saldo de esa semana y queda registrado.'
          : '${cut['merchant_name']} podrá corregir y volver a informar el pago.',
      action: approve ? 'Sí, lo recibí' : 'Rechazar',
      danger: !approve,
    );
    if (!ok || !context.mounted) return;
    await _run(context, '${cut['id']}', approve ? 'Pago confirmado.' : 'Aviso rechazado.', () async {
      await rpc('admin_marketplace_review_weekly_cut', {'p_cut_id': cut['id'], 'p_approve': approve});
    });
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Nota del retiro: opcional al pagar, obligatoria al rechazar.
Future<String?> askMoneyNote(BuildContext context, {required String title, required String detail, required bool required}) async {
  var text = '';
  final formKey = GlobalKey<FormState>();
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      titlePadding: adminTitlePadding(context), title: AdminDialogHeader(child: Text(title)),
      content: Form(
        key: formKey,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(detail, style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          TextFormField(
          maxLines: 3,
          onChanged: (v) => text = v,
          decoration: InputDecoration(labelText: required ? 'Motivo (requerido)' : 'Nota (opcional)', border: const OutlineInputBorder()),
          validator: (raw) => required && (raw ?? '').trim().length < 3 ? 'Escribe al menos 3 caracteres' : null,
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () {
            if (formKey.currentState?.validate() == true) Navigator.pop(dialogContext, text.trim());
          },
          child: const Text('Confirmar'),
        ),
      ],
    ),
  );
}

String _withdrawalDetail(Map<String, dynamic> w) {
  final currency = '${w['currency'] ?? ''}';
  final method = [withdrawalMethodLabel(w['method']?.toString()), '${w['destination'] ?? ''}'].where((e) => e.isNotEmpty).join(': ');
  return [
    method,
    if (w['balance'] != null) 'tiene ${adminMoney(w['balance'], currency)}',
    if (moneyNum(w['fee_amount']) > 0)
      'comisión ${adminMoney(w['fee_amount'], currency)}, a pagar ${adminMoney(w['net_amount'], currency)}',
    moneyWhen(w['created_at']),
  ].where((e) => e.isNotEmpty).join(' · ');
}

String _topupDetail(Map<String, dynamic> t) => [
      '${t['method'] ?? ''}',
      if ('${t['provider_reference'] ?? ''}'.isNotEmpty) 'referencia ${t['provider_reference']}',
      '${t['phone'] ?? ''}',
      moneyWhen(t['created_at']),
    ].where((e) => e.isNotEmpty).join(' · ');

Future<void> _showCutReceipt(BuildContext context, String path) async {
  try {
    final url = await supabase.storage.from('marketplace-weekly-receipts').createSignedUrl(path, 600);
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        titlePadding: adminTitlePadding(context), title: const AdminDialogHeader(child: Text('Comprobante')),
        content: SizedBox(
          width: 440,
          child: InteractiveViewer(
              child: Image.network(url, errorBuilder: (_, __, ___) => const Text('Comprobante no disponible.'))),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar'))],
      ),
    );
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
  }
}

Widget _eye(String tooltip, VoidCallback onPressed) =>
    IconButton(tooltip: tooltip, color: svBlue, onPressed: onPressed, icon: const Icon(Icons.visibility_outlined, size: 20));

class MoneyApprovalsTab extends StatelessWidget {
  const MoneyApprovalsTab({super.key, required this.data, required this.canEdit, required this.canWithdraw});

  final MoneyApprovals data;
  final bool canEdit;

  /// Pagar o rechazar retiros.
  final bool canWithdraw;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: data,
        builder: (context, _) {
          final rows = <Widget>[];
          if (!data.loading) {
            final count = data.count;
            void add(Widget Function(bool last) row) => rows.add(row(rows.length == count - 1));
            for (final w in data.withdrawals!) {
              final busy = data.busy.contains('${w['id']}');
              final qr = withdrawalQrPath(w['destination_details']);
              add((last) => _ApprovalRow(
                    icon: Icons.arrow_upward_rounded,
                    color: svAmber,
                    title: 'Retiro · ${w['full_name'] ?? 'Usuario'}',
                    subtitle: _withdrawalDetail(w),
                    value: moneyAmount(adminMoney(w['amount'], '${w['currency'] ?? ''}')),
                    buttons: [
                      if (qr != null) KeyedSubtree(key: const ValueKey('withdrawal-view-qr'), child: _eye('Ver QR', () => showWithdrawalQr(context, qr))),
                      if (canWithdraw) ...[
                        AdminSmallButtons(child: FilledButton.icon(
                          onPressed: busy ? null : () => data.resolveWithdrawal(context, w, 'pay'),
                          icon: const Icon(Icons.check_rounded, size: 17),
                          label: const Text('Ya lo pagué'),
                        )),
                        moneyReject('Rechazar', busy ? null : () => data.resolveWithdrawal(context, w, 'reject'), small: true),
                      ],
                    ],
                    last: last,
                  ));
            }
            for (final t in data.topups!) {
              final busy = data.busy.contains('${t['id']}');
              add((last) => _ApprovalRow(
                    icon: Icons.arrow_downward_rounded,
                    color: svGreen,
                    title: 'Recarga · ${t['full_name'] ?? 'Usuario'}',
                    subtitle: _topupDetail(t),
                    value: moneyAmount(adminMoney(t['amount'], '${t['currency'] ?? t['currency_code'] ?? ''}')),
                    buttons: [
                      if (canEdit) ...[
                        AdminSmallButtons(child: FilledButton.icon(
                          onPressed: busy ? null : () => data.resolveTopup(context, t, 'approved'),
                          icon: const Icon(Icons.check_rounded, size: 17),
                          label: const Text('Confirmar'),
                        )),
                        moneyReject('Rechazar', busy ? null : () => data.resolveTopup(context, t, 'rejected'), small: true),
                      ],
                    ],
                    last: last,
                  ));
            }
            for (final c in data.cuts!) {
              final busy = data.busy.contains('${c['id']}');
              final receipt = '${c['receipt_path'] ?? ''}';
              add((last) => _ApprovalRow(
                    icon: Icons.storefront_rounded,
                    color: svGreen,
                    title: 'Corte de local · ${c['merchant_name'] ?? 'Local'}',
                    subtitle: [
                      '${_day(c['week_start'])} al ${_day(c['week_end'])}',
                      if ('${c['reference'] ?? ''}'.isNotEmpty) 'referencia ${c['reference']}',
                      moneyWhen(c['reported_at']),
                    ].where((e) => e.isNotEmpty).join(' · '),
                    value: moneyAmount(adminMoney(c['amount'], '${c['currency_code'] ?? ''}')),
                    buttons: [
                      if (receipt.isNotEmpty) _eye('Ver comprobante', () => _showCutReceipt(context, receipt)),
                      if (canEdit) ...[
                        AdminSmallButtons(child: FilledButton.icon(
                          onPressed: busy ? null : () => data.reviewCut(context, c, true),
                          icon: const Icon(Icons.check_rounded, size: 17),
                          label: const Text('Confirmar'),
                        )),
                        moneyReject('Rechazar', busy ? null : () => data.reviewCut(context, c, false), small: true),
                      ],
                    ],
                    last: last,
                  ));
            }
          }
          return AdminModulePage(
            onRefresh: data.load,
            children: [
              if (data.errors.isNotEmpty) moneyError(data.errors.join('\n'), data.load),
              AdminCard(children: [
                if (data.loading)
                  const PeopleSkeleton()
                else if (rows.isEmpty && data.errors.isEmpty)
                  const PeopleEmpty('Nada por aprobar.', icon: Icons.task_alt_rounded)
                else
                  ...rows,
              ]),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => showDialog<void>(context: context, builder: (_) => _ResolvedDialog(data: data)),
                  icon: const Icon(Icons.history_rounded, size: 18),
                  label: const Text('Ver resueltos'),
                ),
              ),
            ],
          );
        },
      );
}

String _day(Object? value) {
  final d = DateTime.tryParse('$value');
  return d == null ? '—' : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
}

/// Retiros y recargas ya respondidos, o todos, según el estado elegido.
class _ResolvedDialog extends StatefulWidget {
  const _ResolvedDialog({required this.data});
  final MoneyApprovals data;

  @override
  State<_ResolvedDialog> createState() => _ResolvedDialogState();
}

class _ResolvedDialogState extends State<_ResolvedDialog> {
  String kind = 'withdrawals', status = 'paid';
  List<Map<String, dynamic>>? rows;
  Object? error;
  int asked = 0;

  static const states = {
    'withdrawals': [('paid', 'Pagados'), ('rejected', 'Rechazados'), ('all', 'Todos')],
    'topups': [('approved', 'Aprobadas'), ('rejected', 'Rechazadas'), ('all', 'Todas')],
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final mine = ++asked;
    setState(() { rows = null; error = null; });
    try {
      final value = kind == 'withdrawals'
          ? await widget.data.fetchWithdrawals(status)
          : await widget.data.fetchTopups(status == 'all' ? null : status);
      if (mounted && mine == asked) setState(() => rows = value);
    } catch (e) {
      if (mounted && mine == asked) setState(() => error = e);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        titlePadding: adminTitlePadding(context), title: AdminDialogHeader(child: Text(widget.data.withTopups ? 'Retiros y recargas' : 'Retiros')),
        content: SizedBox(
          width: 560,
          height: 480,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (widget.data.withTopups)
              Wrap(spacing: 8, children: [
                for (final (key, label) in const [('withdrawals', 'Retiros'), ('topups', 'Recargas')])
                  ChoiceChip(
                    label: Text(label),
                    selected: kind == key,
                    onSelected: (_) { kind = key; status = states[key]!.first.$1; _load(); },
                  ),
              ]),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final (key, label) in states[kind]!)
                ChoiceChip(label: Text(label), selected: status == key, onSelected: (_) { status = key; _load(); }),
            ]),
            const SizedBox(height: 6),
            Expanded(
              child: error != null
                  ? SvNote(friendlyError(error), svRed, Icons.cloud_off_rounded)
                  : rows == null
                      ? const Center(child: CircularProgressIndicator())
                      : rows!.isEmpty
                          ? Center(child: Text(kind == 'withdrawals' ? 'No hay solicitudes de retiro.' : 'No hay solicitudes de recarga.'))
                          : ListView(children: [for (final r in rows!) _row(r)]),
            ),
          ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar'))],
      );

  Widget _row(Map<String, dynamic> r) {
    final (label, color) = switch ('${r['status'] ?? 'pending'}') {
      'paid' => ('Pagado', svGreen),
      'approved' => ('Aprobada', svGreen),
      'rejected' => (kind == 'withdrawals' ? 'Rechazado' : 'Rechazada', svRed),
      _ => ('Pendiente', svAmber),
    };
    final qr = withdrawalQrPath(r['destination_details']);
    final note = '${r['resolution_note'] ?? ''}';
    return AdminRow(
      title: '${r['full_name'] ?? 'Usuario'}',
      subtitle: [kind == 'withdrawals' ? _withdrawalDetail(r) : _topupDetail(r), if (note.isNotEmpty) 'Nota: $note'].join('\n'),
      badge: SvChip(label, color),
      value: moneyAmount(adminMoney(r['amount'], '${r['currency'] ?? r['currency_code'] ?? ''}')),
      buttons: [if (qr != null) _eye('Ver QR', () => showWithdrawalQr(context, qr))],
    );
  }
}

/// Fila por aprobar. En el teléfono el importe va bajo el texto, en la misma línea que sus botones.
class _ApprovalRow extends StatelessWidget {
  const _ApprovalRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.buttons,
    required this.last,
  });

  final IconData icon;
  final Color color;
  final String title, subtitle;
  final Widget value;
  final List<Widget> buttons;
  final bool last;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, box) {
        if (box.maxWidth >= 560) {
          return AdminRow(
              icon: icon, color: color, title: title, subtitle: subtitle, value: value, buttons: buttons, last: last);
        }
        return Container(
          padding: const EdgeInsets.only(bottom: 11),
          decoration: BoxDecoration(border: last ? null : const Border(bottom: BorderSide(color: adminUiLine))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AdminRow(icon: icon, color: color, title: title, subtitle: subtitle, last: true),
            Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              value,
              Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: buttons),
            ]),
          ]),
        );
      });
}
