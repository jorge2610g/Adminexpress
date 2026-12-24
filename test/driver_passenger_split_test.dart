import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Conductores tiene el filtro «Modo pasajero»', () {
    final src = File('lib/admin_drivers_board.dart').readAsStringSync();
    expect(src, contains("'modo_pasajero'"));
    expect(src, contains('Modo pasajero'));
  });
}
