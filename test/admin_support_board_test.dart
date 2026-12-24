import 'dart:async';

import 'package:adminexpress/admin_support_board.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<List<String>> pump(WidgetTester tester, {required Size size, bool canWrite = true}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final calls = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AdminSupportBoard(
          channel: 'preview',
          zoneId: 'z',
          canWrite: canWrite,
          onOpenPerson: (_, __) async {},
          rpc: (name, params) async {
            calls.add(name);
            return switch (name) {
              'admin_support_tickets_v1' => {
                  'open_count': 1,
                  'closed_count': 0,
                  'tickets': [
                    {'ticket_id': 't1', 'user_id': 'u1', 'full_name': 'Ana Demo', 'role': 'passenger', 'status': 'open', 'last_message': 'Hola'},
                  ],
                },
              'admin_support_ticket_messages_v1' => {'messages': [{'sender_role': 'user', 'body': '¿Dónde va?'}]},
              'admin_customer_summary_v1' => {'by_service': {'viaje': 3}, 'money': false, 'balance': 500},
              _ => <String, dynamic>{},
            };
          },
        ),
      ),
    ));
    await tester.pumpAndSettle();
    return calls;
  }

  testWidgets('en computadora: lista, conversación y quién es; responder y cerrar', (tester) async {
    final calls = await pump(tester, size: const Size(1200, 800));
    for (final text in ['Abiertas', 'Cerradas', 'Todos', 'Conductores', '¿Dónde va?', 'Quién es', 'Pedidos', 'Abrir ficha']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('Saldo'), findsNothing);
    await tester.enterText(find.widgetWithText(TextField, 'Responder'), 'Ya lo vemos');
    await tester.pump();
    await tester.tap(find.text('Enviar'));
    await tester.pumpAndSettle();
    expect(calls, contains('admin_support_ticket_reply_v1'));
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Cerrar conversación'));
    await tester.pumpAndSettle();
    expect(calls, contains('admin_support_ticket_close_v1'));
  });

  testWidgets('en el teléfono: primero la lista; sin permiso solo se lee', (tester) async {
    await pump(tester, size: const Size(390, 800), canWrite: false);
    expect(find.text('¿Dónde va?'), findsNothing);
    await tester.tap(find.text('Ana Demo'));
    await tester.pumpAndSettle();
    expect(find.text('¿Dónde va?'), findsOneWidget);
    expect(find.text('Enviar'), findsNothing);
    expect(find.text('Cerrar'), findsNothing);
    await tester.tap(find.byTooltip('Volver'));
    await tester.pumpAndSettle();
    expect(find.text('Abiertas'), findsOneWidget);
  });

  testWidgets('otra ciudad no recibe la respuesta anterior; un fallo deja reintentar', (tester) async {
    final slow = Completer<dynamic>();
    var fail = true;
    Widget board(String zone) => MaterialApp(
          home: Scaffold(
            body: AdminSupportBoard(
              channel: 'preview',
              zoneId: zone,
              canWrite: false,
              rpc: (name, params) {
                if (params['p_zone_id'] == 'a') return slow.future;
                if (fail) return Future.error(Exception('sin conexión'));
                return Future.value({'open_count': 0, 'closed_count': 0, 'tickets': []});
              },
            ),
          ),
        );
    await tester.pumpWidget(board('a'));
    await tester.pumpWidget(board('b'));
    await tester.pumpAndSettle();
    slow.complete({
      'tickets': [
        {'ticket_id': 'x', 'user_id': 'u', 'full_name': 'De otra ciudad', 'role': 'passenger', 'status': 'open'},
      ],
    });
    await tester.pumpAndSettle();
    expect(find.text('De otra ciudad'), findsNothing);
    fail = false;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text('No hay conversaciones abiertas.'), findsOneWidget);
    expect(find.text('Reintentar'), findsNothing);
  });
}
