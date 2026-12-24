import 'package:adminexpress/admin_operator_permissions.dart';
import 'package:adminexpress/admin_operators.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:adminexpress/core/admin_controls.dart';

const _catalog = [
  OperatorPermission(key: 'trips.view', moduleKey: 'trips', group: 'Viajes', label: 'Ver viajes'),
  OperatorPermission(key: 'trips.cancel', moduleKey: 'trips', group: 'Viajes', label: 'Cancelar viajes'),
  OperatorPermission(key: 'trips.release', moduleKey: 'trips', group: 'Viajes', label: 'Liberar viaje'),
  OperatorPermission(key: 'users.view', moduleKey: 'users', group: 'Usuarios', label: 'Ver usuarios'),
  OperatorPermission(key: 'zones.view', moduleKey: 'zones', group: 'Zonas', label: 'Ver zonas', ready: false),
];

// Abre la ventana de permisos desde un botón, como hace la lista de personas.
Future<void> _open(WidgetTester tester, Set<String> permissions, {void Function(OperatorEditResult?)? onClosed}) async {
  await tester.pumpWidget(MaterialApp(
    home: Builder(
      builder: (context) => Scaffold(
        body: FilledButton(
          onPressed: () async => onClosed?.call(await showDialog<OperatorEditResult>(
            context: context,
            builder: (_) => OperatorEditDialog(
              title: 'Ana Operadora',
              subtitle: 'ana@ejemplo.com · Iquique',
              initialActive: true,
              catalog: _catalog,
              initialPermissions: permissions,
            ),
          )),
          child: const Text('Abrir'),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('Abrir'));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _level(String row, String label) =>
    find.descendant(of: find.byKey(ValueKey('operator-level-$row')), matching: find.text(label));

void main() {
  testWidgets('cambiar el nivel y apagar el acceso devuelve el cambio', (tester) async {
    OperatorEditResult? result;
    await _open(tester, {'trips.view', 'zones.view'}, onClosed: (v) => result = v);
    expect(find.text('Zonas'), findsNothing);
    await _tap(tester, _level('trips', 'Todo'));
    await _tap(tester, find.widgetWithText(AdminSwitchTile, 'Puede entrar al panel'));
    expect(find.text('Qué puede hacer'), findsNothing);
    await _tap(tester, find.text('Guardar'));
    expect(result!.active, isFalse);
    // Lo que no se muestra no se pierde al guardar.
    expect(result!.permissions, {'trips.view', 'trips.cancel', 'trips.release', 'zones.view'});
  });

  testWidgets('permisos sueltos se ven «A medida» y se eligen uno a uno; Clientes puede quedar en Nada', (tester) async {
    OperatorEditResult? result;
    await _open(tester, {'trips.view', 'trips.cancel', 'users.view'}, onClosed: (v) => result = v);
    expect(find.text('A medida'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('operator-row-trips')));
    await _tap(tester, find.byKey(const ValueKey('operator-permission-trips.cancel')));
    expect(find.text('A medida'), findsNothing);
    await _tap(tester, _level('users', 'Nada'));
    await _tap(tester, find.text('Guardar'));
    expect(result!.permissions, {'trips.view'});
  });
}
