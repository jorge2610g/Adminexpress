import 'package:flutter_test/flutter_test.dart';
import 'package:adminexpress/admin_operator_permissions.dart';

const _catalog = [
  OperatorPermission(key: 'drivers.view', moduleKey: 'drivers', group: 'Conductores', label: 'Ver conductores'),
  OperatorPermission(key: 'drivers.approve', moduleKey: 'drivers', group: 'Conductores', label: 'Aprobar conductores'),
  OperatorPermission(key: 'drivers.view_documents', moduleKey: 'drivers', group: 'Conductores', label: 'Ver cédula', sensitive: true),
  OperatorPermission(key: 'trips.view', moduleKey: 'trips', group: 'Viajes', label: 'Ver viajes'),
  OperatorPermission(key: 'trips.cancel', moduleKey: 'trips', group: 'Viajes', label: 'Cancelar viajes'),
  OperatorPermission(key: 'dashboard.view', moduleKey: 'dashboard', group: 'Dashboard', label: 'Ver dashboard'),
  OperatorPermission(key: 'live_operations.view', moduleKey: 'live_operations', group: 'Operación en vivo', label: 'Ver operación en vivo'),
  OperatorPermission(key: 'users.view', moduleKey: 'users', group: 'Usuarios', label: 'Ver usuarios'),
];

void main() {
  test('marcar una acción completa el Ver de su módulo', () {
    final r = operatorPermissionsToggled({}, 'drivers.approve', true);
    expect(r, containsAll(['drivers.approve', 'drivers.view']));
  });

  test('quitar el Ver quita todo el módulo', () {
    final r = operatorPermissionsToggled(
        {'drivers.view', 'drivers.approve', 'trips.view'}, 'drivers.view', false);
    expect(r, {'trips.view'});
  });

  test('operación en vivo pide dashboard y conductores', () {
    final r = operatorPermissionsToggled({}, 'live_operations.view', true);
    expect(r, containsAll(['live_operations.view', 'dashboard.view', 'drivers.view']));
    final back = operatorPermissionsToggled(r, 'drivers.view', false);
    expect(back.contains('live_operations.view'), isFalse);
  });

  test('derivar el Ver de los módulos antiguos', () {
    expect(operatorViewPermissionsFor(['drivers', 'trips', 'delivery'], _catalog),
        {'drivers.view', 'trips.view'});
  });

  test('marcar y desmarcar un módulo completo', () {
    final on = operatorPermissionsSetModule({}, _catalog, 'trips', true);
    expect(on, {'trips.view', 'trips.cancel'});
    expect(operatorPermissionsSetModule(on, _catalog, 'trips', false), isEmpty);
  });

  test('Nada, Ver y Todo salen del catálogo y de los permisos', () {
    final rows = operatorRows(_catalog);
    final drivers = rows.firstWhere((r) => r.id == 'drivers');
    expect(operatorLevel({}, drivers), OperatorLevel.none);
    expect(operatorLevel({'drivers.view'}, drivers), OperatorLevel.view);
    expect(operatorLevel({'drivers.view', 'drivers.approve'}, drivers), OperatorLevel.custom);
    expect(operatorLevel({'drivers.view', 'drivers.approve', 'drivers.view_documents'}, drivers), OperatorLevel.all);
    expect(operatorSetLevel({'trips.view'}, _catalog, drivers, OperatorLevel.all),
        {'trips.view', 'drivers.view', 'drivers.approve', 'drivers.view_documents'});
  });

  test('Inicio y En vivo se dan juntos y añaden Conductores', () {
    final home = operatorRows(_catalog).first;
    expect(home.name, 'Inicio y En vivo');
    expect(operatorSetLevel({}, _catalog, home, OperatorLevel.view),
        {'dashboard.view', 'live_operations.view', 'drivers.view'});
  });
  permisosEtapa2();
}

void permisosEtapa2() {
  test('el catálogo marca los módulos que aún no funcionan para operadores', () {
    final parsed = parseOperatorPermissionCatalog([
      {'key': 'fares.edit', 'module_key': 'fares', 'group_label': 'Tarifas', 'label': 'Editar', 'sensitive': false, 'ready': true},
      {'key': 'zones.edit', 'module_key': 'zones', 'group_label': 'Zonas', 'label': 'Editar zonas', 'sensitive': false, 'ready': false},
    ]);
    expect(parsed[0].ready, isTrue);
    expect(parsed[1].ready, isFalse);
  });

  test('lo que aún no funciona o es solo del administrador central no se ofrece', () {
    final rows = operatorRows(const [
      OperatorPermission(key: 'zones.view', moduleKey: 'zones', group: 'Zonas', label: 'Ver zonas', ready: false),
      OperatorPermission(key: 'audit.view', moduleKey: 'audit', group: 'Auditoría', label: 'Ver'),
      OperatorPermission(key: 'delivery.view', moduleKey: 'delivery', group: 'Delivery', label: 'Ver entregas'),
    ]);
    expect(rows.map((r) => r.name), ['Delivery']);
  });
}
