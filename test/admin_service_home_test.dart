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
