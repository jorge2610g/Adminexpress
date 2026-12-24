import 'dart:io';

import 'package:adminexpress/admin_detail_dialogs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<List<String>> open(WidgetTester tester, Set<String> permissions) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final calls = <String>[];
    var status = 'active';
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: FilledButton(
            onPressed: () => showAdminUserEditor(context, 'u1',
                channel: 'production', central: false, can: permissions.contains, rpc: (name, params) async {
              calls.add(name);
              if (name == 'admin_set_account_status_v2') status = params['p_status'] as String;
              return switch (name) {
                'admin_user_detail_v2' => {
                    'user': {'full_name': 'Ana Demo', 'account_status': status},
                  },
                'admin_zone_list_scoped' => <dynamic>[],
                _ => <String, dynamic>{},
              };
            }),
            child: const Text('Abrir'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    return calls;
  }

  testWidgets('sin permiso no se ofrece cambiar el estado ni guardar los datos', (tester) async {
    await open(tester, const {'users.view'});
    expect(find.text('Suspender'), findsNothing);
    expect(find.text('Bloquear'), findsNothing);
    await tester.tap(find.text('Datos'));
    await tester.pumpAndSettle();
    expect(find.text('Guardar cambios'), findsNothing);
  });

  testWidgets('con permiso se puede, y cambiar el estado no borra lo escrito', (tester) async {
    final calls = await open(tester, const {'users.view', 'users.edit', 'users.suspend'});
    await tester.tap(find.text('Datos'));
    await tester.pumpAndSettle();
    expect(find.text('Guardar cambios'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Ana Cambiada');
    await tester.tap(find.text('Bloquear'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Bloquear'));
    await tester.pumpAndSettle();
    expect(calls, contains('admin_set_account_status_v2'));
    expect(find.text('Bloqueada'), findsOneWidget);
    expect(find.text('Ana Cambiada'), findsOneWidget);
  });

  test('la lista de clientes usa el mismo permiso y no pide nada sin ciudad', () {
    final panel = File('lib/admin_panel.dart').readAsStringSync();
    expect(panel, contains("onStatus: _can('users.suspend') ? _accountStatus : null"));
    expect(panel, contains('Widget _userList() => !_scopeReady ?'));
  });
}
