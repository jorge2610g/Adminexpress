import 'package:adminexpress/admin_marketplace.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final rows = <Map<String, dynamic>>[
    {'name': 'Pizzería', 'category_key': 'restaurants'},
    {'name': 'Súper Norte', 'category_key': 'markets'},
    {'name': 'Sin categoría'},
  ];
  List<String> names(String? c) =>
      filterMerchantsByCategory(rows, c).map((r) => r['name'] as String).toList();

  test('Restaurantes excluye los supermercados', () {
    expect(names('restaurants'), ['Pizzería', 'Sin categoría']);
  });
  test('Supermercado solo muestra category_key markets', () {
    expect(names(kMarketsCategoryKey), ['Súper Norte']);
  });
  test('Sin categoría no filtra', () {
    expect(names(null).length, 3);
  });
}
