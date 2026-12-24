import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('el anuncio se guarda con su local y sus fechas', () {
    final src = File('lib/admin_marketplace.dart').readAsStringSync();
    final start = src.indexOf('Future<void> _editBanner(');
    final body = src.substring(
      start,
      src.indexOf('Future<void> _editHomeSection(', start),
    );
    expect(body, contains("'admin_marketplace_upsert_banner_v3'"));
    expect(body, contains("'p_merchant_id': merchantId"));
    // Se envían como instante, contados con la hora de la ciudad.
    expect(body, contains("'p_starts_at': startsAt == null ? null : zoneInstant(startsAt!)"));
    expect(body, contains("'p_ends_at': endsAt == null ? null : zoneInstant(endsAt!)"));
    expect(body, contains('Ninguno (aviso de Express)'));
    // Solo locales del mismo servicio: el servidor rechaza los demás.
    expect(body, contains("m['category_key']?.toString() == service"));
  });
}
