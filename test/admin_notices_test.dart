import 'package:adminexpress/admin_notices_page.dart';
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
          channel: 'preview', countryCode: 'CL', zoneId: 'z', targets: targets, rpc: rpc));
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

  test('sin permiso de envío no hay formulario', () {
    List<String> labels(bool canSend) => [
          for (final t in adminNoticeTabs(
                  channel: 'preview', countryCode: 'CL', zoneId: 'z', operatorOnly: false, canSend: canSend,
                  draft: null, onResend: (_) {}, selected: 0, onSelected: (_) {})
              .tabs)
            t.label,
        ];
    expect(labels(true).first, 'Enviar');
    expect(labels(false), ['Enviados', 'Programados', 'Reunión en vivo']);
  });

  Future<void> write(WidgetTester tester) async {
    await tester.enterText(find.widgetWithText(TextField, 'Título'), 'Hola');
    await tester.enterText(find.widgetWithText(TextField, 'Mensaje'), 'Premio');
    await tester.pump();
  }

  testWidgets('dos toques seguidos abren un solo envío y cancelar lo libera', (tester) async {
    final calls = await pump(tester, (rpc) => AdminNoticeSendPage(
        channel: 'preview', countryCode: 'CL', zoneId: 'z', targets: targets, rpc: rpc));
    await write(tester);
    calls.clear();
    final button = find.widgetWithText(FilledButton, 'Enviar ahora');
    final press = tester.widget<FilledButton>(button).onPressed!;
    press();
    press();
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(calls, ['admin_push_audience_estimate_v2']);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
  });

  testWidgets('si no se puede contar no se envía', (tester) async {
    final calls = <String>[];
    await pump(tester, (_) => AdminNoticeSendPage(
        channel: 'preview', countryCode: 'CL', zoneId: 'z', targets: targets,
        rpc: (name, _) async {
          calls.add(name);
          throw StateError('x');
        }));
    await write(tester);
    await tester.tap(find.text('Enviar ahora'));
    await tester.pumpAndSettle();
    expect(find.text('No se pudo contar a los destinatarios'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Enviar'), findsNothing);
    calls.clear();
    await tester.tap(find.widgetWithText(FilledButton, 'Reintentar'));
    await tester.pumpAndSettle();
    expect(calls, ['admin_push_audience_estimate_v2']);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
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
