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
    expect(find.text('Los locales todavía no saben a dónde transferir.'), findsOneWidget);
    await tester.tap(find.text('Agregar'));
    await tester.pumpAndSettle();
    expect(find.text('Número de cuenta'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Confirmar'));
    await tester.pumpAndSettle();
    expect(find.text('14/12 al 20/12'), findsWidgets);
    await tester.tap(find.text('Confirmar'));
    await tester.pumpAndSettle();
    expect(find.text('Confirmar dinero recibido'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView), const Offset(0, 2000));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Por pagar al local'));
    await tester.tap(find.text('Por pagar al local'));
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

    await tester.drag(find.byType(ListView), const Offset(0, 2000));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Semana en curso'));
    await tester.tap(find.text('Semana en curso'));
    await tester.pumpAndSettle();
    expect(find.text('Sushi'), findsWidgets);
    expect(find.text('1 pedido · Se cierra el lunes.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('en Bolivia se le paga al QR del local con comprobante',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AdminDeliverySettlementsPage(
          channel: 'production',
          zoneId: 'z',
          loader: () async => {
            'mode': 'express_pays', 'currency': 'BOB', 'can_pay': true, 'qr': {},
            'open': [
              {'merchant_name': 'Antojos', 'collected': 40, 'commission': 5, 'carried_in': 0, 'amount': 35, 'orders': 2}
            ],
            'payouts': [
              {
                'id': 'p', 'merchant_id': 'm', 'merchant_name': 'Antojos',
                'week_start': '2026-12-14', 'week_end': '2026-12-20',
                'collected': 90, 'commission': 20, 'carried_in': -15,
                'amount': 55, 'status': 'pending', 'orders': [{'id': 'a'}],
              },
            ],
          },
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Cuenta para recibir pagos'), findsNothing);
    await tester.scrollUntilVisible(find.text('Pagar al QR del local'), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Pagar al QR del local'));
    await tester.pumpAndSettle();
    final pay = tester.widget<FilledButton>(find.ancestor(
        of: find.text('Marcar como pagado'), matching: find.byType(FilledButton)));
    expect(pay.onPressed, isNull);
    expect(tester.takeException(), isNull);
  });

  test('cobrado este mes: solo lo pagado y revisado en el mes', () {
    expect(
        paidThisMonth([
          {'status': 'paid', 'reviewed_at': '2026-12-10T12:00:00Z', 'amount': 1000},
          {'status': 'paid', 'reviewed_at': '2026-11-10T12:00:00Z', 'amount': 500},
          {'status': 'pending', 'reviewed_at': '2026-12-11T12:00:00Z', 'amount': 300},
          {'status': 'paid', 'reviewed_at': null, 'amount': 200},
        ], DateTime.utc(2026, 12, 24, 12)),
        1000);
  });
}
