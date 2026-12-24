import 'package:adminexpress/admin_customers_board.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('el último pedido se lee en palabras', () {
    final now = DateTime(2026, 12, 24, 15);
    expect(customerLastOrder(null, now), 'Nunca');
    expect(customerStatus('blocked').$1, 'Bloqueada');
    expect(customerStatus('active').$1, 'Activa');
  });

  Future<List<String>> pump(WidgetTester tester, {required bool money, bool write = true}) async {
    tester.view.physicalSize = const Size(1300, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sent = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AdminCustomersBoard(
          channel: 'preview',
          zoneId: 'z',
          zoneName: 'Iquique',
          showMoney: money,
          onOpen: write ? (id) async => sent.add('abrir $id') : null,
          onStatus: write ? (id, status) async => sent.add('$status $id') : null,
          loader: (search, tab, limit, offset) async => {
            'money': money,
            'currency_code': 'CLP',
            'counts': {'todos': 1, 'nuevos': 1, 'por_activar': 0, 'con_deuda': 1},
            'rows': [
              {'user_id': 'u1', 'full_name': 'Ana Demo', 'phone': '+56 9 0000 0001', 'account_status': 'active',
                'orders': 12, 'rating_count': 0, 'balance': -500, 'push_active': false},
            ],
          },
        ),
      ),
    ));
    await tester.pump();
    return sent;
  }

  testWidgets('lista con cifras, pestañas y menú', (tester) async {
    final sent = await pump(tester, money: true);
    expect(find.text('1 en Iquique · 1 nuevos en 30 días'), findsOneWidget);
    for (final text in ['Todos', 'Sin avisos', 'Con deuda', 'Saldo', 'Ana Demo', 'Activa', 'Nunca']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('Por activar'), findsNothing);
    await tester.tap(find.byTooltip('Acciones'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bloquear'));
    await tester.pumpAndSettle();
    expect(sent, isEmpty);
    await tester.tap(find.widgetWithText(FilledButton, 'Bloquear'));
    await tester.pumpAndSettle();
    expect(sent, ['blocked u1']);
  });

  testWidgets('sin dinero no hay saldo ni deuda, y en solo lectura no hay cambios', (tester) async {
    await pump(tester, money: false, write: false);
    expect(find.text('Saldo'), findsNothing);
    expect(find.text('Con deuda'), findsNothing);
    await tester.tap(find.byTooltip('Acciones'));
    await tester.pumpAndSettle();
    expect(find.text('WhatsApp'), findsOneWidget);
    expect(find.text('Abrir ficha'), findsNothing);
    expect(find.text('Bloquear'), findsNothing);
  });
}
