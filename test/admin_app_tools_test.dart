import 'package:adminexpress/admin_audit_sandbox.dart';
import 'package:adminexpress/admin_single_app_release.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget child, double width) async {
    tester.view.physicalSize = Size(width, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
    await tester.pumpAndSettle();
  }

  Future<dynamic> release(String name, Map<String, dynamic>? params) async => switch (name) {
        'admin_single_app_release_status' => {
            'production_store_build': 208,
            'next_google_play_build': 209,
            'play_sync': {'build_number': 208, 'version_name': '1.6.19', 'available_to_all': true},
          },
        'latest_app_release' => {'version_name': '1.6.19', 'build_number': 208},
        'admin_app_update_audience_v1' => {'total': 986, 'will_receive': 284},
        _ => [],
      };

  for (final width in [390.0, 1200.0]) {
    testWidgets('versiones: estado, pasos y aviso con destinatarios ($width)', (tester) async {
      final calls = <String>[];
      await pump(tester, AdminSingleAppReleasePage(productionAccess: true, canNotify: true, rpc: (n, p) {
        calls.add(n);
        return release(n, p);
      }), width);
      expect(find.text('1.6.19'), findsWidgets);
      expect(find.text('build 208 · 100 %'), findsOneWidget);
      expect(find.text('build 209 · sin crear'), findsOneWidget);
      for (final step in ['Crear la versión', 'Probarla en un teléfono', 'Aprobarla', 'Subirla a Producción']) {
        expect(find.text(step), findsOneWidget);
      }
      await tester.tap(find.text('Enviar aviso'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Recibirán el aviso: 284'), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(calls, isNot(contains('admin_send_app_update_push_v1')));
    });
  }

  testWidgets('versiones: sin permiso no se ofrece el aviso; con él, un solo diálogo', (tester) async {
    await pump(tester, AdminSingleAppReleasePage(productionAccess: true, rpc: release), 1200);
    expect(find.text('Enviar aviso'), findsNothing);
    await pump(tester, AdminSingleAppReleasePage(key: UniqueKey(), productionAccess: true, canNotify: true, rpc: release), 1200);
    final press = tester.widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Enviar aviso')).onPressed!;
    press();
    press();
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('versiones: en solo lectura los botones no hacen nada', (tester) async {
    await pump(tester, AdminSingleAppReleasePage(productionAccess: true, canEdit: false, rpc: release), 1200);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Crear')).onPressed, isNull);
  });

  testWidgets('versiones: si falla la carga no se muestran datos', (tester) async {
    await pump(tester, AdminSingleAppReleasePage(productionAccess: true, rpc: (_, __) async => throw StateError('x')), 1200);
    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.text('App Express'), findsNothing);
  });

  for (final canEdit in [true, false]) {
    testWidgets('cuentas de prueba (escribe: $canEdit)', (tester) async {
      await pump(
          tester,
          SingleChildScrollView(
            child: AdminAuditSandboxPage(
              canEdit: canEdit,
              rpc: (_, __) async => {
                'groups': [
                  {'id': 'g', 'name': 'Prueba Iquique', 'active': true, 'members': [
                    {'user_id': 'u', 'role': 'passenger', 'full_name': 'Pasajero Demo', 'email': 'p@ejemplo.com'},
                  ]},
                ],
                'candidates': [],
              },
            ),
          ),
          390);
      expect(find.text('Pasajero Demo'), findsOneWidget);
      expect(find.text('Nuevo grupo'), canEdit ? findsOneWidget : findsNothing);
      expect(find.byTooltip('Quitar del entorno'), canEdit ? findsOneWidget : findsNothing);
    });
  }
}
