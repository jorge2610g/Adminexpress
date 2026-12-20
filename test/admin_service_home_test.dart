import 'package:adminexpress/admin_service_home.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final rows = <Map<String, dynamic>>[
    {'title': 'General'},
    {'title': 'Vacío', 'merchant_category_key': ''},
    {'title': 'Rest', 'merchant_category_key': 'restaurants'},
    {'title': 'Súper', 'merchant_category_key': 'markets'},
  ];
  List<String> titles(String? s) =>
      filterByService(rows, s).map((r) => r['title'] as String).toList();

  homeSectionParamsTests();

  test('filtro por servicio', () {
    expect(titles(null), ['General', 'Vacío']);
    expect(titles('restaurants'), ['Rest']);
    expect(titles('markets'), ['Súper']);
  });

  test('clave de etiqueta sin tildes ni símbolos', () {
    expect(tagKeyFromName('Frutas y Verduras'), 'frutas_y_verduras');
    expect(tagKeyFromName('  Carnes & Pescados '), 'carnes_pescados');
    expect(tagKeyFromName('Panadería Ñandú'), 'panaderia_nandu');
  });

  test('servicio de un comercio según su categoría', () {
    expect(serviceForMerchantCategory('markets'), 'markets');
    expect(serviceForMerchantCategory('pizza'), 'restaurants');
    expect(serviceForMerchantCategory(null), 'restaurants');
  });

  testWidgets('el selector muestra las tres opciones y avisa el cambio',
      (tester) async {
    String? picked = 'ninguno';
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ServiceScopeSelector(value: null, onChanged: (v) => picked = v),
      ),
    ));
    expect(find.text('General'), findsOneWidget);
    expect(find.text('Restaurantes'), findsOneWidget);
    expect(find.text('Supermercado'), findsOneWidget);
    await tester.tap(find.text('Supermercado'));
    expect(picked, 'markets');
  });
}

void homeSectionParamsTests() {
  test('upsert de sección: manda país y conserva config y fechas al editar',
      () {
    final p = homeSectionUpsertParams(
      row: {
        'id': 's1',
        'zone_id': 'z1',
        'country_code': 'BO',
        'config': {'a': 1},
        'starts_at': '2026-01-01T00:00:00Z',
        'ends_at': '2026-02-01T00:00:00Z',
        'merchant_category_key': 'markets',
      },
      zoneId: 'z9',
      countryCode: 'PE',
      service: 'restaurants',
      key: 'k',
      title: 't',
      subtitle: 's',
      type: 'merchants',
      rule: 'popular',
      sortOrder: 5,
      active: true,
      previewVisible: true,
      productionVisible: false,
    );
    expect(p['p_country_code'], 'BO');
    expect(p['p_zone_id'], 'z1');
    expect(p['p_config'], {'a': 1});
    expect(p['p_starts_at'], '2026-01-01T00:00:00Z');
    expect(p['p_ends_at'], '2026-02-01T00:00:00Z');
    expect(p['p_merchant_category_key'], 'markets');
  });

  test('upsert de sección nueva: país elegido y servicio actual', () {
    final p = homeSectionUpsertParams(
      row: null,
      zoneId: 'z9',
      countryCode: 'PE',
      service: 'restaurants',
      key: 'k',
      title: 't',
      subtitle: '',
      type: 'merchants',
      rule: 'popular',
      sortOrder: 100,
      active: true,
      previewVisible: false,
      productionVisible: false,
    );
    expect(p['p_country_code'], 'PE');
    expect(p['p_zone_id'], 'z9');
    expect(p['p_config'], isEmpty);
    expect(p['p_merchant_category_key'], 'restaurants');
    expect(p['p_id'], isNull);
  });
}
