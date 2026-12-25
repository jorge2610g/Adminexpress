import 'dart:async';
import 'dart:io';

import 'package:adminexpress/admin_order_accounts.dart';
import 'package:adminexpress/core/admin_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _order([Map<String, dynamic> extra = const {}]) => {
      'id': 'a1b2c3d4-0000-0000-0000-000000000000',
      'status': 'delivered',
      'payment_status': 'paid',
      'payment_method': 'transfer',
      'collector': 'merchant',
      'currency_code': 'CLP',
      'total_amount': 1000,
      'express_commission_percent': 10,
      'express_commission_amount': 50,
      'assigned_driver_id': 'd1',
      'created_at': '2026-12-24T15:30:00Z',
      ...extra,
    };

Map<String, dynamic> _money(String collector, [Map<String, dynamic> extra = const {}]) => {
      'collector': collector,
      'customer_total': 1000,
      'merchant_products_amount': 500,
      'driver_payout': 500,
      'driver_tip': 0,
      'express_margin': 50,
      'merchant_owes_driver': 0,
      'merchant_owes_express': 0,
      'driver_owes_merchant': 0,
      'driver_owes_express': 0,
      'express_owes_merchant': 0,
      'express_owes_driver': 0,
      ...extra,
    };

void _adds(OrderSplit s) => expect(s.local + s.driver + s.express + s.donation + s.adjustment, closeTo(s.total, .001));

Future<List<(String, Map<String, dynamic>)>> _open(
  WidgetTester tester, {
  Map<String, dynamic>? order,
  required Map<String, dynamic> financials,
  List<Map<String, dynamic>> messages = const [],
  Size size = const Size(1100, 900),
  ThemeData? theme,
  Completer<void>? gate,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final calls = <(String, Map<String, dynamic>)>[];
  final detail = {
    'order': order ?? _order(),
    'merchant': {'name': 'Cocina de Prueba'},
    'financials': financials,
    'messages': messages,
  };
  await tester.pumpWidget(MaterialApp(
    theme: theme ?? adminTheme(),
    home: Scaffold(
      body: AdminOrderAccountsDialog(
        order: order ?? _order(),
        detail: detail,
        rpc: (rpc, params) async {
          calls.add((rpc, params));
          if (gate != null) await gate.future;
          return detail;
        },
        receiptUrl: (path) async => throw const FileSystemException('sin red'),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return calls;
}

void main() {
  test('el reparto suma el total con los tres cobradores', () {
    for (final collector in ['merchant', 'driver', 'express']) {
      final s = OrderSplit.of(_order(), _money(collector));
      expect((s.local, s.driver, s.express), (450, 500, 50));
      expect(s.adjustment, 0);
      _adds(s);
    }
  });

  test('margen negativo, sin comisión, propina, descuento y donación', () {
    // Express cubre un descuento: pone 100.
    var s = OrderSplit.of(
        _order({'total_amount': 900, 'product_discount': 150, 'coupon_discount': 150}),
        _money('express', {'customer_total': 900, 'express_margin': -50}));
    expect((s.local, s.express, s.discount, s.adjustment), (450, -50, 150, 0));
    _adds(s);
    // Sin comisión (regla anterior): el local recibe todos los productos; la donación va aparte.
    s = OrderSplit.of(_order({'express_commission_percent': null, 'donation_amount': 30}),
        _money('merchant', {'customer_total': 1130, 'express_margin': 100}));
    expect((s.local, s.express, s.donation, s.commission, s.adjustment), (500, 100, 30, 0, 0));
    _adds(s);
    // Propina dentro de lo del repartidor.
    s = OrderSplit.of(_order(), _money('driver', {'customer_total': 1200, 'driver_tip': 200}));
    expect((s.driver, s.tip, s.adjustment), (700, 200, 0));
    _adds(s);
    // Un caso que no cuadra se muestra como ajuste.
    s = OrderSplit.of(_order(), _money('merchant', {'customer_total': 1010}));
    expect(s.adjustment, 10);
    _adds(s);
  });

  test('solo hay deudas mayores que cero y que ya corresponden', () {
    final f = _money('merchant', {'merchant_owes_express': 50, 'merchant_owes_driver': 500});
    expect(orderDebts(_order(), f).map((d) => d.key), ['merchant_owes_driver', 'merchant_owes_express']);
    expect(orderDebts(_order(), _money('merchant')), isEmpty);
    // Sin entregar, con Express todavía no se debe nada.
    expect(orderDebts(_order({'status': 'preparing'}), f).map((d) => d.key), ['merchant_owes_driver']);
    expect(orderDebts(_order({'status': 'preparing', 'assigned_driver_id': null}), f), isEmpty);
    // Cancelado: solo la devolución al repartidor.
    expect(orderDebts(_order({'status': 'cancelled', 'assigned_driver_id': null}), f).map((d) => d.key),
        ['merchant_owes_driver']);
  });

  test('qué pasa con cada deuda según la ciudad y el cobro', () {
    final f = _money('merchant', {'merchant_owes_express': 50});
    expect(orderDebts(_order(), f).single.next, contains('corte semanal del local'));
    expect(orderDebts(_order({'currency_code': 'BOB'}), f).single.next, contains('cuando Express le paga al local'));
    // Efectivo con la regla anterior: no entra en el corte.
    final old = orderDebts(_order({'express_commission_percent': null}), _money('driver', {'merchant_owes_express': 50})).single;
    expect(old.next, contains('No entra en el corte'));
    expect(old.confirmText, isNot(contains('corte semanal')));
  });

  test('estados en español', () {
    expect(orderSummary(_order()), 'Entregado · Pagado · Transferencia');
    expect(
        orderSummary({'status': 'ready', 'payment_status': 'awaiting_receipt', 'payment_method': 'cash'}),
        'Listo · Falta el comprobante · Efectivo');
  });

  testWidgets('el pedido del ejemplo se entiende y no muestra códigos ni ceros', (tester) async {
    await _open(tester, financials: _money('merchant', {'merchant_owes_express': 50}), messages: [
      {'sender_role': 'system', 'message_type': 'system', 'body': 'Pedido creado', 'created_at': '2026-12-24T15:30:00Z'},
      {'sender_role': 'customer', 'message_type': 'image', 'attachment_url': 'x/y.jpg', 'created_at': '2026-12-24T15:31:00Z'},
    ]);
    for (final text in [
      'Cocina de Prueba',
      'Entregado',
      'Pagado · Transferencia',
      'El cliente pagó CLP 1.000',
      'Lo cobró el local por transferencia',
      'Para el local',
      'CLP 450',
      'Para el repartidor',
      'Para Express',
      'Comisión 10 % (CLP 50)',
      'El local le debe CLP 50 a Express',
      'Ya me lo pagaron',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.textContaining('CLP 0'), findsNothing);
    expect(find.textContaining('delivered'), findsNothing);
    expect(find.textContaining('system'), findsNothing);
    expect(find.text('Qué falta hacer'), findsNothing);
    expect(find.text('No se pudo abrir el comprobante.'), findsOneWidget);
  });

  testWidgets('sin deudas dice «Todo saldado»', (tester) async {
    await _open(tester, financials: _money('merchant'));
    expect(find.text('Todo saldado'), findsOneWidget);
    expect(find.text('Ya me lo pagaron'), findsNothing);
  });

  testWidgets('cancelar no llama; confirmar llama una sola vez con su clave', (tester) async {
    final gate = Completer<void>();
    final calls = await _open(tester, financials: _money('merchant', {'merchant_owes_express': 50}), gate: gate);
    await tester.ensureVisible(find.text('Ya me lo pagaron'));
    await tester.tap(find.text('Ya me lo pagaron'));
    await tester.pumpAndSettle();
    expect(find.text('¿Ya recibiste CLP 50 del local?'), findsOneWidget);
    expect(find.textContaining('no entrará en el corte semanal'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);

    await tester.tap(find.text('Ya me lo pagaron'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sí, ya está pagado'));
    await tester.tap(find.text('Sí, ya está pagado'), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Ya me lo pagaron'), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 500));
    gate.complete();
    await tester.pumpAndSettle();
    expect(calls.length, 1);
    expect(calls.single.$1, 'marketplace_settle_balance');
    expect(calls.single.$2, {
      'p_order_id': 'a1b2c3d4-0000-0000-0000-000000000000',
      'p_balance_key': 'merchant_owes_express',
      'p_note': 'Liquidación confirmada: Comercio → Express.',
    });
  });

  testWidgets('conserva las acciones y pliega la conversación larga', (tester) async {
    final calls = await _open(
      tester,
      order: _order({'status': 'confirmed'}),
      financials: _money('merchant'),
      messages: [for (var i = 0; i < 6; i++) {'sender_role': 'merchant', 'body': 'Mensaje $i'}],
    );
    expect(find.text('Mensaje 0'), findsNothing);
    await tester.ensureVisible(find.text('Ver los 6 mensajes'));
    await tester.tap(find.text('Ver los 6 mensajes'));
    await tester.pumpAndSettle();
    expect(find.text('Mensaje 0'), findsOneWidget);
    await tester.ensureVisible(find.text('Pasar a preparación'));
    await tester.tap(find.text('Pasar a preparación'));
    await tester.pumpAndSettle();
    expect(calls.single.$2['p_status'], 'preparing');
  });

  testWidgets('la tarifa del repartidor: su botón en curso, «Marcar como pagado» ya entregado', (tester) async {
    final money = _money('merchant', {'merchant_owes_driver': 500});
    await _open(tester, order: _order({'status': 'driver_assigned'}), financials: money);
    expect(find.text('Confirmar pago al repartidor'), findsOneWidget);
    expect(find.text('Marcar como pagado'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    final calls = await _open(tester, financials: money);
    expect(find.text('Confirmar pago al repartidor'), findsNothing);
    await tester.ensureVisible(find.text('Marcar como pagado'));
    await tester.tap(find.text('Marcar como pagado'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sí, ya está pagado'));
    await tester.pumpAndSettle();
    expect(calls.single.$1, 'marketplace_settle_balance');
    expect(calls.single.$2['p_balance_key'], 'merchant_owes_driver');
  });

  testWidgets('cabe en 360 px, claro y oscuro', (tester) async {
    for (final theme in [adminTheme(), ThemeData.dark()]) {
      await _open(
        tester,
        size: const Size(360, 740),
        theme: theme,
        order: _order({'status': 'preparing', 'payment_status': 'under_review', 'product_discount': 100}),
        financials: _money('express',
            {'customer_total': 123456789, 'express_margin': -123456, 'driver_tip': 9999, 'merchant_owes_driver': 123456789}),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Aprobar transferencia'), findsOneWidget);
      expect(find.text('Lo pone Express'), findsOneWidget);
    }
  });
}
