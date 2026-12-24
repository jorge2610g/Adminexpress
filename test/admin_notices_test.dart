import 'package:adminexpress/admin_notices_send.dart';
import 'package:adminexpress/admin_notices_sent.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const targets = (zoneName: 'Iquique', partners: <Map<String, dynamic>>[]);

  Future<List<String>> pump(WidgetTester tester, Widget Function(Future<dynamic> Function(String, Map<String, dynamic>?)) page,
      {double width = 1200}) async {
    tester.view.physicalSize = Size(width, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final calls = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: page((name, params) async {
          calls.add(name);
          return switch (name) {
            'admin_push_audience_estimate_v2' => {'recipients': 78, 'push_enabled': 71, 'native_enabled': 60, 'web_enabled': 11},
            'admin_announcement_list_v1' => [
                {'id': 'a', 'title': 'Fiesta', 'body': 'Ven', 'audience': 'drivers', 'status': 'published', 'state': 'visible',
                  'category': 'evento', 'push_campaign_id': 'c1', 'with_push': true, 'created_at': '2026-12-20T10:00:00Z'},
              ],
            'admin_notification_campaign_list_scoped' => [
                {'id': 'c1', 'title': 'Fiesta', 'provider_accepted_users': 69, 'opened_users': 31, 'created_at': '2026-12-20T10:00:00Z'},
              ],
            _ => {'recipients': 78},
          };
        }),
      ),
    ));
    await tester.pumpAndSettle();
    return calls;
  }

  for (final width in [390.0, 1200.0]) {
    testWidgets('enviar pide confirmar con los destinatarios ($width)', (tester) async {
      final calls = await pump(tester, width: width, (rpc) => AdminNoticeSendPage(
          channel: 'preview', countryCode: 'CL', zoneId: 'z', targets: targets, canSchedule: false, canWrite: true, rpc: rpc));
      expect(find.text('Programar'), findsNothing);
      expect(find.textContaining('Lo reciben 71 de 78 conductores de Iquique'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, 'Título'), 'Hola');
      await tester.enterText(find.widgetWithText(TextField, 'Mensaje'), 'Premio');
      await tester.pump();
      await tester.tap(find.text('Enviar ahora'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Destinatarios: 78'), findsOneWidget);
      expect(calls, isNot(contains('admin_send_push_v1')));
      await tester.tap(find.widgetWithText(FilledButton, 'Enviar'));
      await tester.pumpAndSettle();
      expect(calls, contains('admin_send_push_v1'));
    });
  }

  testWidgets('en solo lectura no se envía', (tester) async {
    final calls = await pump(tester, (rpc) => AdminNoticeSendPage(
        channel: 'preview', countryCode: 'CL', zoneId: 'z', targets: targets, canSchedule: false, rpc: rpc));
    await tester.enterText(find.widgetWithText(TextField, 'Título'), 'Hola');
    await tester.enterText(find.widgetWithText(TextField, 'Mensaje'), 'Premio');
    await tester.pump();
    await tester.tap(find.text('Enviar ahora'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(calls, isNot(contains('admin_send_push_v1')));
  });

  for (final canWrite in [true, false]) {
    testWidgets('enviados junta el aviso con sus cifras (escribe: $canWrite)', (tester) async {
      await pump(tester, (rpc) => AdminNoticesSentPage(
          channel: 'preview', zoneId: 'z', targets: targets, canWrite: canWrite, onResend: (_) {}, rpc: rpc));
      expect(find.text('Fiesta'), findsOneWidget);
      expect(find.text('69 recibidos\n31 abiertos'), findsOneWidget);
      expect(find.text('Nuevo aviso'), canWrite ? findsOneWidget : findsNothing);
      expect(find.byTooltip('Acciones'), canWrite ? findsOneWidget : findsNothing);
    });
  }
}
