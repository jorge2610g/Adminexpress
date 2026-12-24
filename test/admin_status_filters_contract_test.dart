import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Contrato de los filtros de estado de Conductores y Usuarios.
void main() {
  late String panel;

  setUpAll(() {
    panel = File('lib/admin_panel.dart').readAsStringSync();
  });

  test('conductores usa la lista nueva y conserva todos los estados', () {
    final board = File('lib/admin_drivers_board.dart').readAsStringSync();
    expect(panel, contains('AdminDriversBoard('));
    expect(board, contains("'admin_drivers_board_v1'"));
    for (final tab in ['Todos', 'Conectados', 'Por aprobar', 'Con un problema', 'Activos', 'Suspendidos', 'Rechazados', 'Modo pasajero']) {
      expect(board, contains("'$tab'"), reason: tab);
    }
  });

  test('clientes usa la lista nueva y conserva sus estados', () {
    final board = File('lib/admin_customers_board.dart').readAsStringSync();
    expect(panel, contains('AdminCustomersBoard('));
    expect(board, contains("'admin_customers_board_v1'"));
    for (final tab in ['Todos', 'Frecuentes', 'Nuevos', 'Sin pedir', 'Sin avisos', 'Con deuda', 'Por activar', 'Suspendidos', 'Bloqueados']) {
      expect(board, contains("'$tab'"), reason: tab);
    }
    expect(panel, contains("'admin_set_account_status_v2'"));
  });

  test('cambiar de ciudad o entorno reinicia la lista con una clave nueva', () {
    expect(panel, contains(r"ValueKey('drivers-${_sectionChannel(4)}-$adminZoneId-$_driversTab')"));
    expect(panel, contains(r"ValueKey('customers-${_sectionChannel(5)}-$adminZoneId')"));
  });
}
