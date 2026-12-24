import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('el servicio por zona elige entre ofertas, precio fijo o ambos', () {
    final src = File('lib/admin_pricing_service_dialog.dart').readAsStringSync();
    expect(src, contains('priceMode(initial)'));
    expect(src, contains('admin_set_zone_service_price_mode_env_v1'));
    for (final option in ["('both', 'Ambos')", "('offer', 'Solo ofertas')", "('fixed', 'Solo precio fijo')"]) {
      expect(src, contains(option));
    }
    // El modo se muestra y se guarda en ambos entornos, con el canal elegido.
    expect(src, contains("'p_channel': widget.channel"));
    // El interruptor viejo "Permitir precio fijo" ya no se muestra.
    expect(src, isNot(contains('Permitir precio fijo')));
  });

  test('las tarifas se crean por separado para ofertas y precio fijo', () {
    expect(File('lib/admin_pricing_service_dialog.dart').readAsStringSync(), contains("'p_price_mode': b.mode"));
    final src = File('lib/admin_pricing_fare_dialog.dart').readAsStringSync();
    expect(src, contains("'p_price_mode': fareMode"));
    expect(src, contains('Esta tarifa es para'));
  });

  test('las tarifas de respaldo tienen su botón Nueva tarifa', () {
    expect(File('lib/admin_pricing_fare_dialog.dart').readAsStringSync(), contains("ValueKey('fare-new-inline')"));
  });
}
