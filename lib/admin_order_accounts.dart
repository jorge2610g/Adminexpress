import 'package:flutter/material.dart';

import 'admin_module_ui.dart';
import 'admin_services_model.dart' show svAmber, svBlue, svGray, svGreen, svRed;
import 'core/admin_friendly_error.dart';
import 'core/admin_friendly_labels.dart';
import 'core/admin_money.dart';
import 'core/supabase_client.dart';

// Ventana «Pedido» de Delivery: cómo se repartió el dinero, quién le debe a quién,
// qué falta hacer y la conversación. Los montos y saldos los calcula el servidor.

double _num(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;

/// Menos de medio centavo se toma como cero.
bool _some(double v) => v.abs() > .004;

/// Reparto de lo que pagó el cliente. `express` negativo: Express pone dinero.
/// `local + repartidor + express + donación + ajuste` es siempre `total`.
class OrderSplit {
  final double total, local, driver, tip, express, donation, commission, serviceFee, discount, adjustment;
  final double? commissionPercent;
  const OrderSplit._(this.total, this.local, this.driver, this.tip, this.express, this.donation, this.commission,
      this.serviceFee, this.discount, this.adjustment, this.commissionPercent);

  factory OrderSplit.of(Map<String, dynamic> order, Map<String, dynamic> f) {
    // Con comisión (regla nueva) el local recibe los productos menos la comisión
    // y la donación ya va dentro del margen de Express.
    final split = order['express_commission_percent'] != null;
    final commission = split ? _num(order['express_commission_amount']) : 0.0;
    final total = _num(f['customer_total'] ?? order['total_amount']);
    final local = _num(f['merchant_products_amount']) - commission;
    final tip = _num(f['driver_tip']);
    final driver = _num(f['driver_payout']) + tip;
    final express = _num(f['express_margin']);
    final donation = split ? 0.0 : _num(order['donation_amount']);
    final product = _num(order['product_discount']), coupon = _num(order['coupon_discount']);
    return OrderSplit._(total, local, driver, tip, express, donation, commission, _num(order['customer_service_fee']),
        product > coupon ? product : coupon, total - local - driver - express - donation,
        split ? _num(order['express_commission_percent']) : null);
  }
}

/// Un saldo pendiente entre dos partes.
class OrderDebt {
  final String key, sentence, reason, next, action, confirmTitle, confirmText;

  /// Texto que queda en el chat del pedido al marcarlo; el mismo de siempre.
  final String note;
  const OrderDebt._(this.key, this.sentence, this.reason, this.next, this.action, this.confirmTitle, this.confirmText, this.note);
}

/// Estados en los que `marketplace_mark_driver_paid` acepta la confirmación.
const _driverPayable = {'ready', 'searching_driver', 'driver_assigned', 'picked_up'};

const _notDue = {'cancelled', 'canceled', 'rejected', 'expired'};

/// Saldos mayores que cero que ya corresponden según el estado del pedido.
/// Lo de Express solo se debe cuando el pedido se entregó.
List<OrderDebt> orderDebts(Map<String, dynamic> order, Map<String, dynamic> f) {
  final status = '${order['status']}';
  final delivered = status == 'delivered', cancelled = _notDue.contains(status);
  final currency = order['currency_code']?.toString() ?? 'CLP';
  // Bolivia: Express cobra y le paga a cada local; en el resto el local le paga a Express.
  final expressPays = currency == 'BOB';
  final hasDriver = order['assigned_driver_id'] != null;
  final split = order['express_commission_percent'] != null;
  final collector = '${f['collector'] ?? order['collector']}';

  const names = {'merchant': 'el local', 'driver': 'el repartidor', 'express': 'Express'};
  const notes = {
    'merchant_owes_driver': 'Comercio → repartidor',
    'merchant_owes_express': 'Comercio → Express',
    'driver_owes_merchant': 'Repartidor → comercio',
    'driver_owes_express': 'Repartidor → Express',
    'express_owes_merchant': 'Express → comercio',
    'express_owes_driver': 'Express → repartidor',
  };
  final debts = <OrderDebt>[];
  for (final key in const [
    'merchant_owes_driver',
    'merchant_owes_express',
    'driver_owes_merchant',
    'driver_owes_express',
    'express_owes_merchant',
    'express_owes_driver',
  ]) {
    final value = _num(f[key]);
    if (value <= .004) continue;
    final parts = key.split('_owes_');
    final from = parts[0], to = parts[1];
    final withExpress = from == 'express' || to == 'express';
    // Entre local y repartidor el dinero cambia de manos al retirar el pedido.
    if (withExpress && !delivered) continue;
    if (!withExpress && !delivered && !(cancelled ? key == 'merchant_owes_driver' : hasDriver)) continue;

    final money = adminMoney(value, currency);
    final capital = names[from]![0].toUpperCase() + names[from]!.substring(1);
    final toName = to == 'merchant' ? 'al local' : to == 'driver' ? 'al repartidor' : 'a Express';
    // Solo estos saldos entran en el corte semanal.
    final inCut = expressPays
        ? key == 'merchant_owes_express' || key == 'express_owes_merchant'
        : key == 'merchant_owes_express' && (collector == 'merchant' || (collector == 'driver' && split));

    final reason = switch (key) {
      'merchant_owes_driver' => cancelled ? 'Lo que el repartidor pagó por este pedido' : 'Envío y propina de este pedido',
      'merchant_owes_express' => split ? 'Comisión de este pedido' : 'Parte de Express en este pedido',
      'driver_owes_merchant' => 'Lo que es del local en el cobro en efectivo',
      'driver_owes_express' => 'Parte de Express en el cobro en efectivo',
      'express_owes_merchant' => collector == 'express' ? 'Productos que el cliente pagó a Express' : 'Diferencia que Express pone en este pedido',
      _ => 'Envío y propina de este pedido',
    };
    final next = switch (key) {
      'merchant_owes_driver' => cancelled
          ? 'El pedido se canceló: el local se lo devuelve al repartidor.'
          : delivered
              ? 'El pedido ya se entregó. Confirma con el local y el repartidor que se haya pagado.'
              : 'El local se lo paga al repartidor al retirar el pedido.',
      'merchant_owes_express' => !inCut
          ? 'No entra en el corte semanal: hay que cobrarla aparte.'
          : expressPays
              ? 'Se descuenta sola en el corte semanal, cuando Express le paga al local. No tienes que hacer nada.'
              : 'Se cobra sola en el corte semanal del local. No tienes que hacer nada.',
      'driver_owes_merchant' => delivered
          ? 'Express no la cobra: se arregla entre el local y el repartidor.'
          : 'El repartidor se lo paga al local al retirar el pedido.',
      'express_owes_merchant' => expressPays
          ? 'Se paga en el corte semanal del local, desde Liquidaciones. No hace falta marcarla aquí.'
          : 'No se paga sola: hay que transferirle al local. También aparece en Liquidaciones.',
      'driver_owes_express' => 'No se cobra sola. Márcala cuando el dinero ya esté en Express.',
      _ => 'No se paga sola. Márcala cuando el repartidor ya tenga el dinero.',
    };

    var action = '', confirmTitle = '', confirmText = '';
    // Con el pedido en curso, la tarifa del repartidor se confirma con su propio botón.
    if (key != 'merchant_owes_driver' || delivered || cancelled || status == 'delivering') {
      action = to == 'express' ? 'Ya me lo pagaron' : from == 'express' ? 'Ya lo pagué' : 'Marcar como pagado';
      confirmTitle = to == 'express'
          ? '¿Ya recibiste $money ${from == 'merchant' ? 'del local' : 'del repartidor'}?'
          : from == 'express'
              ? '¿Ya le pagaste $money $toName?'
              : '¿$capital ya le pagó $money $toName?';
      confirmText = inCut
          ? 'El pedido quedará saldado y no entrará en el corte semanal. No se puede deshacer desde aquí.\n\n'
              'Si ya está dentro de un corte, ese corte no se podrá cerrar.'
          : 'Esta deuda quedará saldada. Solo queda registrado, no se mueve dinero. No se puede deshacer desde aquí.';
    }
    debts.add(OrderDebt._(key, '$capital le debe $money $toName', reason, next, action, confirmTitle, confirmText, notes[key] ?? ''));
  }
  return debts;
}

/// Quién cobró al cliente, en palabras.
String orderCollectorText(Map<String, dynamic> order, Map<String, dynamic> f) {
  final status = '${order['status']}', payment = '${order['payment_status']}';
  final method = '${order['payment_method']}';
  final who = switch ('${f['collector'] ?? order['collector']}') {
    'merchant' => 'el local${switch (method) {
        'transfer' => ' por transferencia',
        'mercado_pago' => ' por Mercado Pago',
        'global_qr' || 'qr' => ' por QR',
        _ => ''
      }}',
    'driver' => 'el repartidor en efectivo',
    'express' => 'Express${switch (method) {
        'mercado_pago' => ' con Mercado Pago',
        'global_qr' || 'qr' => ' por QR',
        _ => ''
      }}',
    _ => '',
  };
  if (who.isEmpty) return '';
  if (status == 'delivered' || payment == 'paid') return 'Lo cobró $who';
  if (_notDue.contains(status)) return 'No se llegó a cobrar';
  return 'Lo cobrará $who';
}

String _orderStatus(String raw) => switch (raw) {
      'ready' => 'Listo',
      'rejected' => 'Rechazado',
      _ => friendlyStatus(raw),
    };

String orderPaymentStatus(String raw) => switch (raw) {
      'pending' => 'Pago pendiente',
      'rejected' => 'Comprobante rechazado',
      'awaiting_receipt' => 'Falta el comprobante',
      _ => friendlyStatus(raw),
    };

/// Estado, pago y medio de pago en español, para la lista y la ventana.
String orderSummary(Map<String, dynamic> row) => [
      _orderStatus('${row['status'] ?? ''}'),
      orderPaymentStatus('${row['payment_status'] ?? ''}'),
      friendlyPaymentMethod('${row['payment_method'] ?? ''}'),
    ].where((e) => e.isNotEmpty).join(' · ');

String _when(Object? raw, {bool year = true}) {
  final at = DateTime.tryParse('${raw ?? ''}')?.toLocal();
  if (at == null) return '';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(at.day)}/${two(at.month)}${year ? '/${at.year}' : ''} ${two(at.hour)}:${two(at.minute)}';
}

Future<String> _signedUrl(String path) async =>
    path.startsWith('http') ? path : await supabase.storage.from('marketplace-order-chat').createSignedUrl(path, 600);

class AdminOrderAccountsDialog extends StatefulWidget {
  /// Fila con la que se abrió; vale mientras el detalle no traiga el pedido.
  final Map<String, dynamic> order;
  final Object? detail;
  final Future<Object?> Function(String rpc, Map<String, dynamic> params) rpc;
  final VoidCallback? onChanged;
  final void Function(String message)? onError;
  final Future<String> Function(String path) receiptUrl;

  const AdminOrderAccountsDialog({
    super.key,
    required this.order,
    required this.detail,
    required this.rpc,
    this.onChanged,
    this.onError,
    this.receiptUrl = _signedUrl,
    this.canOrders = true,
    this.canMoney = true,
  });

  /// Atender el pedido y saldar cuentas.
  final bool canOrders, canMoney;

  @override
  State<AdminOrderAccountsDialog> createState() => _AdminOrderAccountsDialogState();
}

class _AdminOrderAccountsDialogState extends State<AdminOrderAccountsDialog> {
  late Object? detail = widget.detail;
  bool busy = false;
  bool allMessages = false;
  final _urls = <String, Future<String>>{};

  Map<String, dynamic> _map(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

  Future<void> _run(String rpc, Map<String, dynamic> params) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      var result = await widget.rpc(rpc, params);
      if (result is! Map || result['order'] is! Map) {
        result = await widget.rpc('marketplace_order_detail', {'p_order_id': params['p_order_id']});
      }
      detail = result;
      widget.onChanged?.call();
    } catch (e) {
      widget.onError?.call(friendlyError(e));
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _settle(OrderDebt debt, Object? orderId) async {
    if (busy) return;
    final yes = await adminConfirm(context, title: debt.confirmTitle, text: debt.confirmText, action: 'Sí, ya está pagado');
    if (!yes || !mounted) return;
    await _run('marketplace_settle_balance', {
      'p_order_id': orderId,
      'p_balance_key': debt.key,
      'p_note': 'Liquidación confirmada: ${debt.note}.',
    });
  }

  @override
  Widget build(BuildContext context) {
    final map = _map(detail);
    final order = map['order'] is Map ? _map(map['order']) : widget.order;
    final f = _map(map['financials']);
    final messages = [for (final m in (map['messages'] is List ? map['messages'] as List : const [])) if (m is Map) _map(m)];
    final currency = order['currency_code']?.toString() ?? 'CLP';
    final id = '${order['id'] ?? ''}';
    final ref = id.length > 8 ? id.substring(0, 8) : id;
    final merchant = '${_map(map['merchant'])['name'] ?? order['merchant_name'] ?? 'Pedido'}';
    final status = '${order['status']}';
    final canReview = order['payment_method'] == 'transfer' && order['payment_status'] == 'under_review';
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;

    final actions = <Widget>[
      if (widget.canOrders) ...[
      if (canReview) ...[
        FilledButton.icon(
          onPressed: busy ? null : () => _review(order, true),
          icon: const Icon(Icons.check_rounded),
          label: const Text('Aprobar transferencia'),
        ),
        OutlinedButton.icon(
          onPressed: busy ? null : () => _review(order, false),
          icon: const Icon(Icons.close_rounded),
          label: const Text('Rechazar comprobante'),
        ),
      ],
      if (status == 'pending' && order['payment_method'] == 'cash')
        _step(order, 'confirmed', Icons.check_circle_outline_rounded, 'Confirmar pedido en efectivo'),
      if (status == 'confirmed') _step(order, 'preparing', Icons.soup_kitchen_outlined, 'Pasar a preparación'),
      if (status == 'preparing') _step(order, 'ready', Icons.delivery_dining_rounded, 'Listo · buscar repartidor'),
      if (_num(f['merchant_owes_driver']) > 0 && order['assigned_driver_id'] != null && _driverPayable.contains(status))
        OutlinedButton.icon(
          onPressed: busy
              ? null
              : () => _run('marketplace_mark_driver_paid', {
                    'p_order_id': order['id'],
                    'p_note': 'Comercio confirmó que entregó la tarifa y propina al repartidor.',
                  }),
          icon: const Icon(Icons.payments_outlined),
          label: const Text('Confirmar pago al repartidor'),
        ),
      ],
    ];

    final narrow = adminNarrow(context);
    return AlertDialog(
      insetPadding: EdgeInsets.symmetric(horizontal: narrow ? 8 : 40, vertical: narrow ? 12 : 24),
      titlePadding: adminTitlePadding(context),
      contentPadding: EdgeInsets.fromLTRB(narrow ? 12 : 24, 12, narrow ? 12 : 24, 4),
      title: AdminDialogHeader(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(merchant, style: theme.textTheme.titleLarge),
          Text(
            ['Pedido #$ref', _when(order['created_at'])].where((e) => e.isNotEmpty).join(' · '),
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
        ]),
      ),
      content: SizedBox(
        width: 640,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(spacing: 6, runSpacing: 6, children: [
              _tag(_orderStatus(status), _notDue.contains(status) ? svRed : status == 'delivered' ? svGreen : svBlue),
              _tag(
                [orderPaymentStatus('${order['payment_status'] ?? ''}'), friendlyPaymentMethod('${order['payment_method'] ?? ''}')]
                    .where((e) => e.isNotEmpty)
                    .join(' · '),
                order['payment_status'] == 'paid' ? svGreen : svAmber,
              ),
            ]),
            if (busy) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
            if (f.isNotEmpty) ...[
              _splitBox(order, f, currency),
              _debtsBox(order, f),
            ],
            if (actions.isNotEmpty)
              _box('Qué falta hacer', [
                for (final (i, a) in actions.indexed) Padding(padding: EdgeInsets.only(top: i == 0 ? 0 : 8), child: a),
              ]),
            _chat(messages, expanded: allMessages || canReview || messages.length <= 4),
          ]),
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar'))],
    );
  }

  Future<void> _review(Map<String, dynamic> order, bool approve) => _run('marketplace_review_transfer', {
        'p_order_id': order['id'],
        'p_approve': approve,
        'p_note': approve
            ? 'Transferencia aprobada por el comercio/administración.'
            : 'Comprobante rechazado. Envía uno nuevo.',
      });

  Widget _step(Map<String, dynamic> order, String to, IconData icon, String label) => FilledButton.icon(
        onPressed: busy ? null : () => _run('marketplace_order_set_status', {'p_order_id': order['id'], 'p_status': to}),
        icon: Icon(icon),
        label: Text(label),
      );

  Widget _tag(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(999)),
        child: Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w800)),
      );

  Widget _box(String title, List<Widget> children) => Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).dividerColor),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          ),
          ...children,
        ]),
      );

  TextStyle get _small => TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant);

  Widget _splitBox(Map<String, dynamic> order, Map<String, dynamic> f, String currency) {
    final s = OrderSplit.of(order, f);
    final status = '${order['status']}';
    final delivered = status == 'delivered', cancelled = _notDue.contains(status);
    String m(double v) => adminMoney(v, currency);
    final percent = s.commissionPercent;
    final expressDetail = [
      if (percent != null) 'Comisión ${percent == percent.roundToDouble() ? percent.round() : percent} % (${m(s.commission)})',
      if (_some(s.serviceFee)) 'Servicio ${m(s.serviceFee)}',
      if (percent != null && _num(order['donation_amount']) > 0) 'Donación ${m(_num(order['donation_amount']))}',
    ].join(' · ');
    final parts = <(String, String, double, Color)>[
      ('Para el local', _some(s.commission) ? 'Productos menos la comisión' : 'Productos', s.local, svBlue),
      ('Para el repartidor', _some(s.tip) ? 'Envío ${m(s.driver - s.tip)} + propina ${m(s.tip)}' : 'Envío', s.driver, svAmber),
      if (s.express > 0) ('Para Express', expressDetail, s.express, svGreen),
      ('Donación', '', s.donation, svGray),
      ('Ajuste', 'Diferencia que no está en las partes de arriba', s.adjustment, svGray),
    ].where((p) => _some(p.$3)).toList();
    final bar = parts.every((p) => p.$3 > 0) && s.express >= 0;

    return _box(cancelled ? 'Cómo se iba a repartir el dinero' : delivered ? 'Cómo se repartió el dinero' : 'Cómo se repartirá el dinero', [
      Text('El cliente ${delivered || order['payment_status'] == 'paid' ? 'pagó' : cancelled ? 'iba a pagar' : 'paga'} ${m(s.total)}',
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
      Text(
        [orderCollectorText(order, f), if (s.discount > 0) 'Ya con ${m(s.discount)} de descuento']
            .where((e) => e.isNotEmpty)
            .join(' · '),
        style: _small,
      ),
      if (bar && parts.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              height: 8,
              child: Row(children: [
                for (final p in parts)
                  Expanded(flex: (p.$3 * 100).round().clamp(1, 1 << 30), child: ColoredBox(color: p.$4, child: const SizedBox.expand())),
              ]),
            ),
          ),
        ),
      for (final p in parts) _part(p.$1, p.$2, m(p.$3), p.$4),
      if (s.express < 0) _part('Lo pone Express', 'Express pone esta diferencia en este pedido', m(s.express), svRed),
    ]);
  }

  Widget _part(String title, String detail, String amount, Color color) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(top: 4, right: 9),
            child: Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
              if (detail.isNotEmpty) Text(detail, style: _small),
            ]),
          ),
          const SizedBox(width: 8),
          Text(amount, style: const TextStyle(fontWeight: FontWeight.w800)),
        ]),
      );

  Widget _debtsBox(Map<String, dynamic> order, Map<String, dynamic> f) {
    final debts = orderDebts(order, f);
    final status = '${order['status']}';
    final delivered = status == 'delivered', cancelled = _notDue.contains(status);
    Widget note(IconData icon, Color color, String text) => Row(children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 9),
          Expanded(child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700))),
        ]);
    return _box('Quién le debe a quién', [
      if (debts.isEmpty && delivered) note(Icons.check_circle_rounded, svGreen, 'Todo saldado'),
      if (debts.isEmpty && cancelled) note(Icons.cancel_outlined, svGray, 'Pedido cancelado: no hay nada que cobrar.'),
      for (final (i, d) in debts.indexed)
        Container(
          margin: EdgeInsets.only(top: i == 0 ? 0 : 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: svAmber.withValues(alpha: .08), borderRadius: BorderRadius.circular(12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d.sentence, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
            Text(d.reason, style: _small),
            const SizedBox(height: 6),
            Text(d.next, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
            if (d.action.isNotEmpty && widget.canMoney)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: OutlinedButton(
                  onPressed: busy ? null : () => _settle(d, order['id']),
                  child: Text(d.action),
                ),
              ),
          ]),
        ),
      if (!delivered && !cancelled)
        Padding(
          padding: EdgeInsets.only(top: debts.isEmpty ? 0 : 8),
          child: Text('Las cuentas con Express se hacen cuando el pedido se entrega.', style: _small),
        ),
    ]);
  }

  Widget _chat(List<Map<String, dynamic>> messages, {required bool expanded}) =>
      _box('Conversación y comprobantes', [
        if (messages.isEmpty) Text('Sin mensajes.', style: _small),
        if (expanded)
          for (final message in messages) _bubble(message)
        else
          OutlinedButton.icon(
            onPressed: () => setState(() => allMessages = true),
            icon: const Icon(Icons.expand_more_rounded),
            label: Text('Ver los ${messages.length} mensajes'),
          ),
      ]);

  Widget _bubble(Map<String, dynamic> message) {
    final role = '${message['sender_role']}';
    final who = const {
          'customer': 'Cliente',
          'merchant': 'Local',
          'driver': 'Repartidor',
          'admin': 'Administración',
          'system': 'Sistema',
        }[role] ??
        'Sistema';
    final body = '${message['body'] ?? ''}';
    final file = '${message['attachment_url'] ?? ''}';
    final head = [who, _when(message['created_at'], year: false)].where((e) => e.isNotEmpty).join(' · ');
    if ((role == 'system' || message['message_type'] == 'system') && file.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text('$head\n$body', textAlign: TextAlign.center, style: _small.copyWith(fontSize: 11.5)),
      );
    }
    final mine = role == 'admin';
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: (mine ? svBlue : svGray).withValues(alpha: .11),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(head, style: _small.copyWith(fontSize: 11.5, fontWeight: FontWeight.w800)),
          if (body.isNotEmpty) Text(body),
          if (file.isNotEmpty) _attachment(file),
        ]),
      ),
    );
  }

  Widget _attachment(String path) => FutureBuilder<String>(
        future: _urls[path] ??= widget.receiptUrl(path),
        builder: (context, snapshot) {
          if (snapshot.hasError) return Text('No se pudo abrir el comprobante.', style: _small);
          final url = snapshot.data;
          if (url == null) return const SizedBox(width: 120, child: LinearProgressIndicator());
          Widget image(double? height) => Image.network(url,
              height: height,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Padding(padding: EdgeInsets.all(8), child: Text('No se pudo mostrar la imagen.')));
          return Padding(
            padding: const EdgeInsets.only(top: 6),
            child: InkWell(
              onTap: () => showDialog<void>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Comprobante'),
                  content: InteractiveViewer(child: image(null)),
                  actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar'))],
                ),
              ),
              child: image(160),
            ),
          );
        },
      );
}
