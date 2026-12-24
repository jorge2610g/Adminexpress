import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Servicios: cada servicio tiene su botón «Muy pronto» por zona', () {
    final src = File('lib/admin_pricing_service_dialog.dart').readAsStringSync();
    expect(src, contains('Mostrar «Muy pronto» en \${d.zoneName}'));
    expect(src, contains('admin_set_zone_service_coming_soon_env_v1'));
    expect(src, contains("('Muy pronto', 'No se ve en la app ni se puede pedir.')"));
  });

  test('Funciones de la app ya no trae los interruptores sueltos', () {
    final src = File('lib/admin_rules.dart').readAsStringSync();
    expect(src, isNot(contains('auto_coming_soon_enabled')));
    expect(src, isNot(contains('motocar_coming_soon_enabled')));
  });
}
