import 'package:flutter_test/flutter_test.dart';
import 'package:adminexpress/core/admin_service_bar_order.dart';

void main() {
  test('normaliza: descarta desconocidas y repetidas, completa faltantes', () {
    expect(normalizeServiceBarOrder(['markets', 'x', 'markets', 'ride']),
        ['markets', 'ride', 'restaurants', 'delivery']);
    expect(normalizeServiceBarOrder(null), serviceBarDefaultOrder);
    expect(normalizeServiceBarOrder('ride'), serviceBarDefaultOrder);
  });

  test('mover sube, baja y respeta los extremos', () {
    expect(moveServiceBarItem(serviceBarDefaultOrder, 1, -1),
        ['restaurants', 'ride', 'delivery', 'markets']);
    expect(moveServiceBarItem(serviceBarDefaultOrder, 2, 1),
        ['ride', 'restaurants', 'markets', 'delivery']);
    expect(moveServiceBarItem(serviceBarDefaultOrder, 0, -1),
        serviceBarDefaultOrder);
    expect(moveServiceBarItem(serviceBarDefaultOrder, 3, 1),
        serviceBarDefaultOrder);
  });

  test('vista previa', () {
    final order = ['markets', 'ride', 'restaurants', 'delivery'];
    expect(serviceBarVisibleKeys(order, {'ride', 'markets'}),
        ['markets', 'ride']);
    expect(serviceBarPreviewText(['Supermercado', 'Viajes']),
        'Supermercado · Viajes');
    expect(serviceBarPreviewText(['Viajes']),
        'Inicio · Historial · Billetera · Perfil');
    expect(serviceBarPreviewText([]),
        'Inicio · Historial · Billetera · Perfil');
  });
}
