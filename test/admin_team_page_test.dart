import 'package:adminexpress/admin_operators.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:adminexpress/core/admin_controls.dart';

void main() {
  Future<void> pump(WidgetTester tester, {required List<String> calls, String? fails, bool active = true, String? zoneId}) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AdminOperatorsPage(
          zoneId: zoneId,
          create: (body) async => {'ok': true, 'user_id': 'u2'},
          rpc: (name, params) async {
            if (name.startsWith('admin_set_')) calls.add(name == 'admin_set_panel_access_v2' ? 'acceso ${params['p_active']}' : 'permisos');
            if (name == fails) throw Exception('sin conexión');
            return switch (name) {
              'admin_permission_catalog_v1' => [
                  {'key': 'users.view', 'module_key': 'users', 'group_label': 'Usuarios', 'label': 'Ver usuarios', 'ready': true},
                ],
              'admin_panel_access_list' => [
                  {'user_id': 'u1', 'full_name': 'Ana Demo', 'access_role': 'operator', 'active': active, 'zone_id': 'z',
                    'allowed_modules': ['users'], 'allowed_permissions': ['users.view']},
                ],
              'admin_country_list_scoped' => [{'country_code': 'CL'}],
              'admin_zone_list_for_country' => [{'id': 'z', 'name': 'Iquique'}],
              'admin_user_list_v4' => [{'user_id': 'u1', 'full_name': 'Ana Demo'}],
              _ => {'modules': ['users']},
            };
          },
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('solo salen las personas de la ciudad elegida arriba', (tester) async {
    await pump(tester, calls: [], zoneId: 'z');
    expect(find.text('Ana Demo'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await pump(tester, calls: [], zoneId: 'otra');
    expect(find.text('Ana Demo'), findsNothing);
  });

  Future<void> save(WidgetTester tester, {bool toggle = false}) async {
    await tester.tap(find.text('Permisos'));
    await tester.pumpAndSettle();
    if (toggle) await tester.tap(find.byType(AdminSwitchTile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
  }

  testWidgets('al encender se guardan antes los permisos; si fallan no se enciende', (tester) async {
    final calls = <String>[];
    await pump(tester, calls: calls, active: false);
    await save(tester, toggle: true);
    expect(calls, ['permisos', 'acceso true']);
    calls.clear();
    await pump(tester, calls: calls, active: false, fails: 'admin_set_operator_permissions_v1');
    await save(tester, toggle: true);
    expect(calls, ['permisos']);
    expect(find.textContaining('No se guardó nada.'), findsOneWidget);
  });

  testWidgets('al apagar se guarda antes el acceso y se dice qué no se guardó', (tester) async {
    final calls = <String>[];
    await pump(tester, calls: calls, fails: 'admin_set_operator_permissions_v1');
    await tester.tap(find.text('Permisos'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(AdminSwitchTile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Desactivar'));
    await tester.pumpAndSettle();
    expect(calls, ['acceso false', 'permisos']);
    expect(find.textContaining('El acceso quedó apagado, pero los permisos no se guardaron.'), findsOneWidget);
  });

  testWidgets('cuenta nueva: si no se limpian los permisos, se avisa', (tester) async {
    await pump(tester, calls: [], fails: 'admin_set_operator_permissions_v1');
    await tester.tap(find.text('Agregar persona'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Elige una ciudad'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Iquique').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('No tiene cuenta: crear una'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Correo'), 'nueva@ejemplo.com');
    await tester.enterText(find.widgetWithText(TextField, 'Contraseña inicial (mínimo 8 caracteres)'), 'clave-de-prueba');
    await tester.tap(find.widgetWithText(FilledButton, 'Agregar'));
    await tester.pumpAndSettle();
    expect(find.text('La cuenta se creó, pero quedó pudiendo ver Clientes. Ábrela y guarda sus permisos.'), findsOneWidget);
    expect(find.text('Puede entrar al panel'), findsNothing);
  });

  Future<void> addExisting(WidgetTester tester) async {
    await tester.tap(find.text('Agregar persona'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Elige una ciudad'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Iquique').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Correo o nombre de su cuenta Express'), 'ana');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Ana Demo').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Agregar'));
    await tester.pumpAndSettle();
  }

  testWidgets('agregar a un operador apagado no lo enciende hasta «Guardar»', (tester) async {
    final calls = <String>[];
    await pump(tester, calls: calls, active: false);
    await addExisting(tester);
    expect(calls, isEmpty);
    expect(tester.widget<AdminSwitchTile>(find.byType(AdminSwitchTile)).value, isFalse);
    expect(find.text('Clientes'), findsOneWidget);
    await tester.tap(find.byType(AdminSwitchTile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(calls, ['permisos', 'acceso true']);
  });

  testWidgets('agregar a un operador encendido abre su ventana sin cambiar nada', (tester) async {
    final calls = <String>[];
    await pump(tester, calls: calls);
    await addExisting(tester);
    expect(tester.widget<AdminSwitchTile>(find.byType(AdminSwitchTile)).value, isTrue);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
  });
}
