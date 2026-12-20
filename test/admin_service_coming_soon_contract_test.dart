import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Servicios: cada servicio tiene su botón «Muy pronto» por zona', () {
    final src = File('lib/admin_control_sections.dart').readAsStringSync();
    expect(src, contains('Mostrar «Muy pronto» en \$zoneName'));
    expect(src, contains('admin_set_zone_service_coming_soon_env_v1'));
    expect(src, contains("if (row['coming_soon'] == true) 'Muy pronto'"));
  });

  test('Funciones de la app ya no trae los interruptores sueltos', () {
    final src = File('lib/admin_feature_switches_card.dart').readAsStringSync();
    expect(src, isNot(contains('auto_coming_soon_enabled')));
    expect(src, isNot(contains('motocar_coming_soon_enabled')));
  });
}
