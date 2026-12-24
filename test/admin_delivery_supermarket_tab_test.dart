import 'dart:io';

import 'package:adminexpress/admin_marketplace.dart';
import 'package:adminexpress/admin_restaurant_editor.dart';
import 'package:adminexpress/admin_stores_list.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Las pestañas Restaurantes y Súper separan por category_key', () {
    expect(storeKind({'category_key': 'markets'}), 'Súper');
    expect(storeKind({'category_key': 'restaurants'}), 'Restaurante');
    expect(storeKind({}), 'Restaurante');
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
