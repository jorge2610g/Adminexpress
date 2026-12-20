import 'dart:io';

import 'package:adminexpress/admin_marketplace.dart';
import 'package:adminexpress/admin_restaurant_editor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final rows = <Map<String, dynamic>>[
    {'name': 'Pizzería', 'category_key': 'restaurants'},
    {'name': 'Súper Norte', 'category_key': 'markets'},
    {'name': 'Sin categoría'},
  ];
  List<String> names(String? c) => filterMerchantsByCategory(rows, c)
      .map((r) => r['name'] as String)
      .toList();

  test('Restaurantes excluye los supermercados', () {
    expect(names('restaurants'), ['Pizzería', 'Sin categoría']);
  });
  test('Supermercado solo muestra category_key markets', () {
    expect(names(kMarketsCategoryKey), ['Súper Norte']);
  });
  test('Sin categoría no filtra', () {
    expect(names(null).length, 3);
  });

  test('Encabezado propio por pestaña, sin la frase compartida', () {
    final r = merchantTabLabels('restaurants');
    final m = merchantTabLabels(kMarketsCategoryKey);
    expect(r.title, 'Restaurantes');
    expect(r.subtitle, 'Restaurantes de la zona seleccionada.');
    expect(m.title, 'Supermercados');
    expect(m.subtitle, 'Supermercados de la zona seleccionada.');
    expect(m.newLabel, 'Nuevo supermercado');
    expect(r.subtitle.contains('compartida'), isFalse);
    expect(m.subtitle.contains('compartida'), isFalse);
  });

  test('Autoregistro de comercios desactivado', () {
    expect(kMerchantSelfSignupEnabled, isFalse);
  });

  test(
      'Crear cuenta de acceso usa admin-create-app-user con los datos del comercio',
      () {
    expect(
      merchantAccountBody(
        email: ' a@b.cl ',
        merchantName: ' Súper Norte ',
        channel: 'preview',
        zoneId: 'z1',
      ),
      {
        'email': 'a@b.cl',
        'full_name': 'Súper Norte',
        'account_type': 'restaurant',
        'channel': 'preview',
        'zone_id': 'z1',
      },
    );
    final src = File('lib/admin_restaurant_editor.dart').readAsStringSync();
    expect(src.contains("'admin-create-app-user'"), isTrue);
    expect(src.contains('admin_marketplace_assign_merchant_user'), isTrue);
    expect(src.contains('Crear cuenta de acceso'), isTrue);
  });
}
