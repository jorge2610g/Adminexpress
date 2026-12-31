import 'package:adminexpress/admin_operator_permissions.dart';
import 'package:adminexpress/admin_store_access.dart';
import 'package:flutter_test/flutter_test.dart';

/// El catálogo como lo manda el servidor para los módulos listos.
List<OperatorPermission> _catalog({Set<String> notReady = const {}}) => [
      for (final module in operatorReadyModules)
        OperatorPermission(
            key: '$module.view', moduleKey: module, group: module, label: 'Ver $module', ready: !notReady.contains(module)),
    ];

void main() {
  test('cada módulo listo tiene su fila', () {
    final rows = operatorRows(_catalog());
    for (final module in operatorReadyModules) {
      expect(rows.where((r) => r.modules.contains(module)), hasLength(1), reason: 'sin fila: $module');
    }
  });

  test('una fila con un módulo sin preparar no se ofrece', () {
    expect(operatorRows(_catalog(notReady: {'marketplace'})).map((r) => r.id), isNot(contains('marketplace')));
    for (final row in operatorRows(_catalog())) {
      expect(operatorReadyModules.containsAll(row.modules), isTrue, reason: row.id);
    }
  });

  test('Restaurantes y Súper', () {
    final row = operatorRows(_catalog()).singleWhere((r) => r.id == 'marketplace');
    expect(row.name, 'Restaurantes y Súper');
  });

  test('el operador solo puede lo marcado; el principal, todo', () {
    final view = AdminStoreAccess.forOperator((p) => p == 'marketplace.view');
    expect([view.operator, view.edit, view.approve, view.orders, view.money], [true, false, false, false, false]);
    const full = AdminStoreAccess.full;
    expect([full.operator, full.edit, full.approve, full.orders, full.money], [false, true, true, true, true]);
  });
}
