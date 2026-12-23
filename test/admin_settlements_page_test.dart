import 'package:adminexpress/admin_delivery_settlements.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> cut(String status, num amount) => {
      'id': status,
      'merchant_name': 'Pizza Tattu Restaurante Familiar',
      'week_start': '2026-12-14',
      'week_end': '2026-12-20',
      'status': status,
      'amount': amount,
      'currency_code': 'CLP',
      'commission': amount,
      'service_fee': 0,
      'delivery_spread': 0,
      if (status == 'under_review') 'reference': 'TRX-12345',
      'orders': [
        {'id': 'abcdef12', 'at': '2026-12-15T15:00:00Z', 'total': 9000, 'payment_method': 'cash', 'due': amount}
      ],
    };

void main() {
  testWidgets('totales, filtros y botones caben y responden en 360 px',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AdminDeliverySettlementsPage(
          channel: 'preview',
          zoneId: 'z',
          loader: () async => {
            'currency': 'CLP',
            'can_review': true,
            'cuts': [cut('under_review', 8000), cut('pending', 1500), cut('paid', 700)],
            'open_week': [
              {'merchant_name': 'Sushi', 'amount': 500, 'orders': 1}
            ],
            'payable': [
              {
                'merchant_name': 'Sushi',
                'amount': 21681,
                'bank_accounts': [
                  {'bank_name': 'Banco Estado', 'account_number': '123'}
                ],
                'orders': [
                  {'id': 'ffffff12', 'at': '2026-12-15T15:00:00Z', 'total': 9000, 'payment_method': 'global_qr', 'due': 21681}
                ],
              }
            ],
          },
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('CLP 9.500'), findsOneWidget);
    expect(find.text('Semana del 14 dic al 20 dic'), findsWidgets);
    expect(find.text('Confirmar recibido'), findsOneWidget);
    await tester.tap(find.text('Confirmar recibido'));
    await tester.pumpAndSettle();
    expect(find.text('Confirmar dinero recibido'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Por pagar al local (1)'));
    await tester.tap(find.text('Por pagar al local (1)'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Banco Estado'), findsOneWidget);
    await tester.tap(find.text('1 pedido'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Ya le pagué'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya le pagué'));
    await tester.pumpAndSettle();
    expect(find.text('¿Ya le pagaste al local?'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Semana en curso (1)'));
    await tester.tap(find.text('Semana en curso (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Sushi · 1 pedido'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
