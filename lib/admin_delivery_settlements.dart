import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'admin_cut_controls.dart';
import 'admin_express_payouts.dart';
import 'admin_module_ui.dart';
import 'admin_people_board.dart';
import 'admin_services_dialogs.dart' show SvChip;
import 'admin_services_model.dart';
import 'admin_store_access.dart';
import 'admin_stores_list.dart' show storeIcon;
import 'core/admin_controls.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_money.dart';
import 'core/admin_restaurant_ui.dart';
import 'core/admin_zone_clock.dart';
import 'core/supabase_client.dart';

/// Liquidaciones con los locales: lo que cada uno debe a Express (cortes, automáticos o
/// hechos a mano) y lo que Express cobró por QR y debe entregarle.
class AdminDeliverySettlementsPage extends StatefulWidget {
  const AdminDeliverySettlementsPage({
    super.key,
    required this.channel,
    required this.zoneId,
    this.zoneName = '',
    this.loader,
    this.rpc,
    this.access = AdminStoreAccess.full,
  });

  /// La cuenta donde le pagan a Express la cambia solo el principal.
  final AdminStoreAccess access;

  final String channel;
  final String? zoneId;

  /// Para decir a qué ciudad se aplica el día del corte.
  final String zoneName;

  /// Solo para pruebas: datos sin servidor.
  final Future<Map<String, dynamic>> Function()? loader;

  /// Solo para pruebas: funciones de los cortes sin servidor.
  final CutRpc? rpc;

  @override
  State<AdminDeliverySettlementsPage> createState() =>
      _AdminDeliverySettlementsPageState();
}

/// «14 dic» a partir de una fecha ISO.
String settlementDate(Object? value) {
  final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
  if (date == null) return '—';
  const months = [
    'ene', 'feb', 'mar', 'abr', 'may', 'jun',
    'jul', 'ago', 'sep', 'oct', 'nov', 'dic', //
  ];
  return '${date.day} ${months[date.month - 1]}';
}

/// «14/12», como la fila del corte en la maqueta.
String _dayMonth(Object? value) {
  final date = DateTime.tryParse('${value ?? ''}')?.toLocal();
  if (date == null) return '—';
  return '${'${date.day}'.padLeft(2, '0')}/${'${date.month}'.padLeft(2, '0')}';
}

/// Lo cobrado en el mes de la ciudad: cortes pagados según la fecha en que se confirmaron.
num paidThisMonth(Iterable<Map<String, dynamic>> cuts, DateTime now) => settlementSum(cuts.where((c) {
      final at = zoneParse(c['reviewed_at']);
      return c['status'] == 'paid' && at != null && at.year == now.year && at.month == now.month;
    }));

num settlementSum(Iterable<Map<String, dynamic>> rows, [String key = 'amount']) =>
    rows.fold<num>(
        0, (sum, row) => sum + (num.tryParse('${row[key] ?? 0}') ?? 0));

class _AdminDeliverySettlementsPageState
    extends State<AdminDeliverySettlementsPage> {
  late Future<Map<String, dynamic>> _future;
  final _receipts = <String, Future<String>>{};
  /// Sin elegir, abre lo que hay por confirmar; si no hay, lo que falta pagar.
  String? _filter;
  String _query = '';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void didUpdateWidget(covariant AdminDeliverySettlementsPage old) {
    super.didUpdateWidget(old);
    if (old.zoneId != widget.zoneId || old.channel != widget.channel) _reload();
  }

  // Con llaves: `setState` no acepta un callback que devuelva el Future.
  void _reload() {
    _future = _fetch();
  }

  CutRpc get _rpc => widget.rpc ?? supabaseCutRpc;

  Future<Map<String, dynamic>> _fetch() async {
    final data = await (widget.loader ?? _load)();
    final zone = widget.zoneId;
    if (zone == null || (widget.loader != null && widget.rpc == null)) return data;
    return {
      ...data,
      'cut': await loadCutInfo(_rpc, {'p_zone_id': zone, 'p_channel': widget.channel}),
    };
  }

  Future<Map<String, dynamic>> _load() async {
    if (widget.zoneId == null) return <String, dynamic>{};
    final params = {'p_zone_id': widget.zoneId, 'p_channel': widget.channel};
    // En Bolivia es Express quien le paga al local.
    final payouts =
        await supabase.rpc('admin_express_payouts_v1', params: params);
    if (payouts is Map && payouts['mode'] == 'express_pays') {
      return Map<String, dynamic>.from(payouts);
    }
    final data = await _loadCuts(params);
    final account =
        await supabase.rpc('admin_settlement_account_get_v1', params: params);
    data['account'] =
        account is Map ? Map<String, dynamic>.from(account) : null;
    return data;
  }

  Future<Map<String, dynamic>> _loadCuts(Map<String, dynamic> params) async {
    try {
      final raw = await supabase.rpc('admin_marketplace_settlements_v1',
          params: params);
      return raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    } on PostgrestException catch (e) {
      // Servidor sin la función nueva: se muestran los cortes, como antes.
      if (e.code != 'PGRST202') rethrow;
      final raw =
          await supabase.rpc('admin_marketplace_weekly_cuts', params: params);
      final cuts = _rows(raw);
      for (final cut in cuts) {
        final end = DateTime.tryParse('${cut['week_end']}');
        // Aquí la semana termina en el lunes siguiente: se muestra el domingo.
        if (end != null) {
          cut['week_end'] = DateTime(end.year, end.month, end.day - 1)
              .toIso8601String();
        }
      }
      return {'cuts': cuts};
    }
  }

  static List<Map<String, dynamic>> _rows(Object? value) => value is List
      ? [for (final r in value.whereType<Map>()) Map<String, dynamic>.from(r)]
      : <Map<String, dynamic>>[];

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<bool> _confirm(String title, String body, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          titlePadding: adminTitlePadding(context), title: AdminDialogHeader(child: Text(title)),
          content: Text(body),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar')),
            FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(action)),
          ],
        ),
      ) ==
      true;

  /// La cuenta que ven los locales en su «Balance» para pagar el corte.
  Future<void> _editAccount(Map<String, dynamic>? current) async {
    final fields = {
      for (final key in const [
        'bank_name', 'account_type', 'account_number', //
        'holder_name', 'holder_tax_id', 'email',
      ])
        key: TextEditingController(text: current?[key]?.toString() ?? ''),
    };
    const labels = {
      'bank_name': 'Banco',
      'account_type': 'Tipo de cuenta',
      'account_number': 'Número de cuenta',
      'holder_name': 'Titular',
      'holder_tax_id': 'RUT / CI / NIT (opcional)',
      'email': 'Correo para avisos (opcional)',
    };
    var saving = false;
    String? error;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          titlePadding: adminTitlePadding(context), title: const AdminDialogHeader(child: Text('Cuenta para recibir pagos')),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        widget.channel == 'preview'
                            ? 'La ven los locales de Pruebas de esta ciudad.'
                            : 'La ven todos los locales de esta ciudad al pagar su corte.',
                        style: const TextStyle(
                            fontSize: 13, color: RestUi.muted)),
                    const SizedBox(height: 12),
                    AdminFields([
                      for (final entry in fields.entries)
                        TextField(
                          controller: entry.value,
                          enabled: !saving,
                          keyboardType: entry.key == 'email' ? TextInputType.emailAddress : TextInputType.text,
                          decoration: InputDecoration(labelText: labels[entry.key]),
                        ),
                    ]),
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(error!,
                            style: const TextStyle(color: Color(0xFFB91C1C))),
                      ),
                  ]),
            ),
          ),
          actions: [
            TextButton(
                onPressed:
                    saving ? null : () => Navigator.pop(dialogContext, false),
                child: const Text('Cancelar')),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      setLocal(() {
                        saving = true;
                        error = null;
                      });
                      try {
                        await supabase
                            .rpc('admin_settlement_account_set_v1', params: {
                          'p_zone_id': widget.zoneId,
                          'p_channel': widget.channel,
                          for (final entry in fields.entries)
                            'p_${entry.key}': entry.value.text.trim(),
                        });
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext, true);
                        }
                      } catch (e) {
                        if (dialogContext.mounted) {
                          setLocal(() {
                            saving = false;
                            error = friendlyError(e);
                          });
                        }
                      }
                    },
              child: Text(saving ? 'Guardando…' : 'Guardar'),
            ),
          ],
        ),
      ),
    );
    if (saved == true && mounted) {
      _snack('Cuenta guardada. Los locales ya la ven.');
      setState(_reload);
    }
  }

  Widget _accountCard(Map<String, dynamic>? account, bool canEdit) => AdminCard(children: [
        AdminRow(
          icon: Icons.account_balance_rounded,
          title: 'Cuenta donde te pagan',
          subtitle: account == null
              ? 'Los locales todavía no saben a dónde transferir.'
              : [
                  account['bank_name'], account['account_type'],
                  account['account_number'], account['holder_name'],
                  account['holder_tax_id'], account['email'], //
                ]
                    .map((e) => e?.toString().trim() ?? '')
                    .where((e) => e.isNotEmpty)
                    .join(' · '),
          // A la derecha también en el teléfono.
          value: canEdit
              ? AdminSmallButtons(
                  child: TextButton(
                      onPressed: () => _editAccount(account),
                      child: Text(account == null ? 'Agregar' : 'Editar')))
              : null,
          last: true,
        ),
      ]);

  Future<void> _review(Map<String, dynamic> cut, bool approve) async {
    if (_busy) return;
    final amount = adminMoney(cut['amount'], cut['currency_code']?.toString());
    final yes = await _confirm(
      approve ? 'Confirmar dinero recibido' : 'Rechazar aviso',
      approve
          ? '¿Verificaste en la cuenta de Express que llegó el pago de $amount de '
              '${cut['merchant_name']}? Se cierra el saldo de ese corte y queda registrado.'
          : '${cut['merchant_name']} podrá corregir y volver a informar el pago.',
      approve ? 'Sí, lo recibí' : 'Rechazar',
    );
    if (!yes || !mounted) return;
    setState(() => _busy = true);
    try {
      await supabase.rpc('admin_marketplace_review_weekly_cut',
          params: {'p_cut_id': cut['id'], 'p_approve': approve});
      _snack(approve ? 'Pago confirmado.' : 'Aviso rechazado.');
      if (mounted) setState(_reload);
    } catch (e) {
      _snack(friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _paidToMerchant(
      Map<String, dynamic> row, Map<String, dynamic> order, String currency) async {
    if (_busy) return;
    final yes = await _confirm(
      '¿Ya le pagaste al local?',
      'Se marcará como entregado ${adminMoney(order['due'], currency)} a '
          '${row['merchant_name']} por el pedido #${cutOrderCode(order['id'])}. '
          'El local lo verá en el pedido.',
      'Sí, ya le pagué',
    );
    if (!yes || !mounted) return;
    setState(() => _busy = true);
    try {
      await supabase.rpc('marketplace_settle_balance', params: {
        'p_order_id': order['id'],
        'p_balance_key': 'express_owes_merchant',
        'p_note': 'Liquidación confirmada: Express → comercio.',
      });
      _snack('Pago al local registrado.');
      if (mounted) setState(_reload);
    } catch (e) {
      _snack(friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _receipt(String path) => FutureBuilder<String>(
        future: _receipts[path] ??= supabase.storage
            .from('marketplace-weekly-receipts')
            .createSignedUrl(path, 600),
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const LinearProgressIndicator();
          }
          if (!snapshot.hasData) return const Text('Comprobante no disponible.');
          return InkWell(
            onTap: () => showDialog<void>(
              context: context,
              builder: (context) => Dialog(
                child: Stack(children: [
                  InteractiveViewer(child: Image.network(snapshot.data!)),
                  Positioned(
                    right: 4,
                    top: 4,
                    child: IconButton.filled(
                        tooltip: 'Cerrar',
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close)),
                  ),
                ]),
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(snapshot.data!,
                  height: 160,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      const Text('No se pudo abrir la imagen.')),
            ),
          );
        },
      );

  Widget _line(String label, String value, {bool strong = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
              child: Text(label,
                  style: const TextStyle(color: RestUi.muted, fontSize: 13))),
          const SizedBox(width: 12),
          Flexible(
            child: Text(value,
                textAlign: TextAlign.right,
                style: TextStyle(
                    fontSize: 13,
                    color: RestUi.ink,
                    fontWeight: strong ? FontWeight.w800 : FontWeight.w600)),
          ),
        ]),
      );

  Widget _orders(List<Map<String, dynamic>> orders, String currency,
      {Widget Function(Map<String, dynamic> order)? action}) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: EdgeInsets.zero,
        title: Text(orders.length == 1 ? '1 pedido' : '${orders.length} pedidos',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        children: [
          for (final order in orders)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('#${cutOrderCode(order['id'])} · ${settlementDate(order['at'])}',
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w700)),
                        Text(
                            [
                              'Total ${adminMoney(order['total'], currency)}',
                              cutPayment(order['payment_method']),
                            ].where((e) => e.isNotEmpty).join(' · '),
                            style: const TextStyle(
                                fontSize: 12, color: RestUi.muted)),
                      ]),
                ),
                const SizedBox(width: 8),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(adminMoney(order['due'], currency),
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w800)),
                  if (action != null) action(order),
                ]),
              ]),
            ),
        ],
      ),
    );
  }

  Widget _cutCard(Map<String, dynamic> cut, bool breakdown) {
    final currency = cut['currency_code']?.toString() ?? '';
    final status = cut['status']?.toString() ?? 'pending';
    final (label, tone) = switch (status) {
      'paid' => ('Pagado', RestChipTone.green),
      'under_review' => ('Por revisar', RestChipTone.amber),
      'rejected' => ('Aviso rechazado', RestChipTone.red),
      _ => ('Esperando pago', RestChipTone.slate),
    };
    final reference = cut['reference']?.toString() ?? '';
    final receipt = cut['receipt_path']?.toString() ?? '';
    final orders = _rows(cut['orders']);
    num value(String key) => num.tryParse('${cut[key] ?? 0}') ?? 0;
    return RestCard(
      title: cut['merchant_name']?.toString() ?? 'Local',
      icon: Icons.storefront_outlined,
      subtitle: 'Del ${settlementDate(cut['week_start'])} al '
          '${settlementDate(cut['week_end'])}',
      trailing: RestChip(label, tone: tone),
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(adminMoney(cut['amount'], currency),
            style: const TextStyle(
                fontSize: 22, fontWeight: FontWeight.w800, color: RestUi.ink)),
        const SizedBox(height: 6),
        if (value('commission') != 0)
          _line('Comisión de Express', adminMoney(cut['commission'], currency)),
        if (value('service_fee') != 0)
          _line('Cargo de servicio', adminMoney(cut['service_fee'], currency)),
        if (value('delivery_spread') != 0)
          _line('Envío y otros cobros',
              adminMoney(cut['delivery_spread'], currency)),
        if (reference.isNotEmpty) ...[
          const Divider(height: 20),
          _line(
              'Informado el ${settlementDate(cut['reported_at'])}'
              '${cutPayment(cut['payment_method']).isEmpty ? '' : ' · ${cutPayment(cut['payment_method'])}'}',
              reference,
              strong: true),
        ],
        if (status == 'paid')
          _line('Confirmado', settlementDate(cut['reviewed_at'])),
        if (receipt.isNotEmpty) ...[
          const SizedBox(height: 8),
          _receipt(receipt),
        ],
        if (breakdown)
          AdminCutCharges(
            rpc: _rpc,
            cutId: cut['id'],
            express: false,
            currency: currency,
            fallback: orders.isEmpty ? const SizedBox.shrink() : _orders(orders, currency),
          )
        else if (orders.isNotEmpty)
          _orders(orders, currency),
      ]),
    );
  }

  Widget _cutRow(Map<String, dynamic> cut, bool canReview, bool breakdown) {
    final status = cut['status']?.toString() ?? 'pending';
    final receipt = cut['receipt_path']?.toString() ?? '';
    void detail() => showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            insetPadding: const EdgeInsets.all(14),
            content: SizedBox(width: 520, child: SingleChildScrollView(child: _cutCard(cut, breakdown))),
            actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cerrar'))],
          ),
        );
    return AdminRow(
      leading: storeIcon(const {}),
      title: cut['merchant_name']?.toString() ?? 'Local',
      subtitle: '${_dayMonth(cut['week_start'])} al ${_dayMonth(cut['week_end'])}',
      value: Text(adminMoney(cut['amount'], cut['currency_code']?.toString()),
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
      chips: [
        if (status == 'paid') const SvChip('Pagado', svGreen),
        if (status == 'rejected') const SvChip('Aviso rechazado', svRed),
        if (status != 'paid' && status != 'rejected' && status != 'under_review') const SvChip('Esperando pago', svAmber),
        if (status == 'under_review' && !canReview) const SvChip('Lo confirma el principal', svAmber),
      ],
      buttons: [
        if (status == 'under_review') ...[
          if (receipt.isNotEmpty || (cut['reference']?.toString() ?? '').isNotEmpty)
            TextButton.icon(
                onPressed: detail,
                icon: const Icon(Icons.visibility_outlined, size: 17),
                label: const Text('Comprobante')),
          if (canReview) ...[
            FilledButton(onPressed: _busy ? null : () => _review(cut, true), child: const Text('Confirmar')),
            OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: svRed),
                onPressed: _busy ? null : () => _review(cut, false),
                child: const Text('Rechazar')),
          ],
        ],
      ],
      onTap: detail,
    );
  }

  Widget _payableCard(Map<String, dynamic> row, String currency) {
    final banks = _rows(row['bank_accounts']);
    return RestCard(
      title: row['merchant_name']?.toString() ?? 'Local',
      icon: Icons.storefront_outlined,
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(adminMoney(row['amount'], currency),
            style: const TextStyle(
                fontSize: 22, fontWeight: FontWeight.w800, color: RestUi.ink)),
        const SizedBox(height: 6),
        if (banks.isEmpty)
          const Text('El local no cargó una cuenta bancaria en su panel.',
              style: TextStyle(fontSize: 12.5, color: RestUi.muted)),
        for (final bank in banks)
          Row(children: [
            Expanded(
              child: Text(
                [
                  bank['bank_name'], bank['account_type'],
                  bank['account_number'], bank['holder_name'],
                  bank['holder_tax_id'], //
                ]
                    .map((e) => e?.toString().trim() ?? '')
                    .where((e) => e.isNotEmpty)
                    .join(' · '),
                style: const TextStyle(fontSize: 13),
              ),
            ),
            IconButton(
              tooltip: 'Copiar número de cuenta',
              icon: const Icon(Icons.copy_rounded, size: 18),
              onPressed: () {
                Clipboard.setData(
                    ClipboardData(text: '${bank['account_number'] ?? ''}'));
                _snack('Número de cuenta copiado.');
              },
            ),
          ]),
        _orders(_rows(row['orders']), currency,
            action: !widget.access.money
                ? null
                : (order) => TextButton(
                    onPressed: _busy ? null : () => _paidToMerchant(row, order, currency),
                    child: const Text('Ya le pagué'))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.zoneId == null) {
      return const Center(
          child: Text('Selecciona ciudad y zona para ver liquidaciones.'));
    }
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(friendlyError(snapshot.error), textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(
                  onPressed: () => setState(_reload),
                  child: const Text('Reintentar')),
            ]),
          );
        }
        final data = snapshot.data ?? const <String, dynamic>{};
        final express = data['mode'] == 'express_pays';
        final info = data['cut'] as CutInfo?;
        void reload() {
          if (mounted) setState(_reload);
        }

        final header = info == null
            ? null
            : AdminCutHeader(
                info: info,
                rpc: _rpc,
                zoneId: widget.zoneId!,
                channel: widget.channel,
                zoneName: widget.zoneName,
                express: express,
                onReload: reload,
                // Lleva a lo que quedó por pagar.
                onCutDone: () {
                  if (!mounted) return;
                  setState(() {
                    _filter = 'open';
                    _query = '';
                    _reload();
                  });
                },
              );
        if (express) {
          return AdminExpressPayouts(data: data, onReload: reload, header: header, rpc: _rpc);
        }
        final cuts = _rows(data['cuts']);
        final pending = info?.open;
        final week = pending?.merchants ?? _rows(data['open_week']);
        final schedule = info?.schedule;
        final closes = schedule == null
            ? 'Se cierra el lunes.'
            : 'Se cierra el ${schedule.nextLabel}.';
        final payable = _rows(data['payable']);
        final canReview = data['can_review'] != false;
        final currency = data['currency']?.toString() ??
            (cuts.isEmpty ? '' : cuts.first['currency_code']?.toString() ?? '');
        final review = cuts.where((c) => c['status'] == 'under_review').toList();
        final open = cuts.where((c) => c['status'] != 'paid').toList();
        final waiting = open.where((c) => c['status'] != 'under_review').toList();
        final paid = cuts.where((c) => c['status'] == 'paid').toList();
        final filter = _filter ?? (review.isEmpty ? 'open' : 'review');
        bool match(Map<String, dynamic> r) =>
            _query.isEmpty || '${r['merchant_name']}'.toLowerCase().contains(_query);
        final shown = (switch (filter) {
          'review' => review,
          'paid' => paid,
          'payable' => payable,
          'week' => week,
          _ => waiting,
        })
            .where(match)
            .toList();
        final empty = {
          'open': 'No hay cortes esperando pago. Los cortes se crean solos cada '
              '${cutDayName(schedule?.weekday ?? 1)} con lo entregado hasta el día anterior.',
          'review': 'No hay pagos informados por revisar.',
          'paid': 'Todavía no hay cortes pagados.',
          'payable': 'Express no debe dinero a ningún local.',
          'week': 'Esta semana todavía no hay entregas por liquidar.',
        };
        return AdminModulePage(
          onRefresh: () async => setState(_reload),
          children: [
            if (header != null) header,
            AdminFigures([
              ('Por cobrar', adminMoney(settlementSum(open), currency), svAmber),
              ('Cobrado este mes', adminMoney(paidThisMonth(cuts, zoneNow()), currency), svGreen),
              if (data.containsKey('payable'))
                ('Debes a locales', adminMoney(settlementSum(payable), currency), null),
            ]),
            _accountCard(
                data['account'] is Map
                    ? Map<String, dynamic>.from(data['account'] as Map)
                    : null,
                canReview && !widget.access.operator),
            AdminCard(children: [
              TextField(
                decoration: const InputDecoration(labelText: 'Buscar corte'),
                onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
              ),
              const SizedBox(height: 8),
              CountTabs(
                tabs: [
                  ('review', 'Por confirmar', review.length),
                  ('open', 'Por pagar', waiting.length),
                  ('paid', 'Pagados', paid.length),
                  if (data.containsKey('payable')) ('payable', 'Por pagar al local', payable.length),
                  if (data.containsKey('open_week') || pending != null) ('week', 'Semana en curso', week.length),
                ],
                value: filter,
                onChanged: (v) => setState(() => _filter = v),
              ),
              const SizedBox(height: 8),
              if (shown.isEmpty)
                PeopleEmpty(empty[filter]!, icon: Icons.receipt_long_outlined)
              else if (filter == 'payable')
                for (final row in shown) _payableCard(row, currency)
              else if (filter == 'week' && pending != null)
                for (final row in shown)
                  AdminCutWeekRow(
                    key: ValueKey(row['merchant_id']),
                    merchant: row,
                    express: false,
                    currency: pending.currency,
                    closes: closes,
                  )
              else if (filter == 'week') ...[
                for (final row in shown)
                  AdminRow(
                    leading: storeIcon(const {}),
                    title: '${row['merchant_name']}',
                    subtitle: '${row['orders'] == 1 ? '1 pedido' : '${row['orders']} pedidos'} · $closes',
                    value: Text(adminMoney(row['amount'], currency), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                  ),
              ] else
                for (final cut in shown) _cutRow(cut, canReview, info != null),
            ]),
          ],
        );
      },
    );
  }
}
