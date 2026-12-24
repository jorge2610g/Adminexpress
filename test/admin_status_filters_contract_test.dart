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

  test('usuarios muestra todos por defecto y ofrece rechazados y bloqueados', () {
    expect(panel, contains('String? userStatus;'));
    expect(panel, contains("'admin_customer_list_v1',"));
    expect(panel, contains("'p_status': userStatus,"));
    expect(panel, contains("label: 'Rechazados'"));
    expect(panel, contains("label: 'Bloqueados'"));
  });

  test('cambiar de filtro reinicia la lista con una clave nueva', () {
    expect(panel, contains(r"ValueKey('drivers-${_sectionChannel(4)}-$adminZoneId-$_driversTab')"));
    expect(panel, contains("ValueKey('users-' + revision.toString() + (userStatus ?? 'all'))"));
  });
}
