import 'package:adminexpress/admin_operator_permissions.dart';
import 'package:flutter_test/flutter_test.dart';

OperatorPermission _p(String key, {bool ready = true}) =>
    OperatorPermission(key: key, moduleKey: key.split('.').first, group: key, label: key, ready: ready);

void main() {
  final catalog = [
    for (final key in [
      'dashboard.view', 'live_operations.view', 'drivers.view', 'safety_sos.view', 'safety_sos.resolve',
      'delivery.view', 'payments.view', 'users.view',
    ])
      _p(key),
    _p('reports.view', ready: false),
  ];

  test('las funciones solo de administrador central no se pueden dar', () {
    const central = ['operators', 'builds', 'settings', 'advanced_settings', 'audit', 'test_environments', 'qa_load'];
    expect(operatorCentralOnlyModules, containsAll(central));
    expect(operatorRows([for (final m in central) _p('$m.view')]), isEmpty);
  });

  test('solo se ofrece lo que el servidor marca como listo y ningún módulo se repite', () {
    final modules = [for (final row in operatorRows(catalog)) ...row.modules];
    expect(modules.toSet().length, modules.length);
    expect(modules, containsAll(['dashboard', 'drivers', 'delivery', 'payments', 'users']));
    expect(modules, isNot(contains('reports')));
  });

  test('En vivo y SOS respetan las dependencias del servidor', () {
    final sos = operatorPermissionsToggled({}, 'safety_sos.resolve', true);
    expect(sos, {'safety_sos.resolve', 'safety_sos.view', 'dashboard.view', 'drivers.view'});
    expect(operatorPermissionsToggled(sos, 'drivers.view', false), {'dashboard.view'});
  });
}
