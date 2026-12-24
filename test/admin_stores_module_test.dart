import 'package:adminexpress/admin_stores_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('la lista de locales muestra hoy, filtra y ofrece las acciones', (tester) async {
    tester.view.physicalSize = const Size(1360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Map<String, dynamic>? opened;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AdminStoresList(
          channel: 'preview',
          zoneId: 'z',
          merchants: const [
            {'name': 'Pizzería Demo', 'category_key': 'restaurants', 'courier_mode': 'both', 'rating': 4.7},
            {'name': 'Minimarket Demo', 'category_key': 'markets', 'open_override': false},
          ],
          todayLoader: () async => {
            'currency': 'CLP',
            'orders': {
              'total': 14,
              'sales': 98000,
              'top_merchants': [
                {'name': 'Pizzería Demo', 'orders': 14, 'sales': 98000}
              ],
            },
          },
          onRefresh: () async {},
          onNew: () {},
          onOpen: (m) => opened = m,
          onEnter: (_) {},
          onPreview: (_) {},
          onEdit: (_) {},
          onServices: (_) {},
          onAccess: (_) {},
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('2 locales · 14 pedidos hoy · CLP 98.000 vendidos'), findsOneWidget);
    // Al entrar se ve lo que está por aprobar, no todos los locales.
    expect(find.text('No hay locales por aprobar.'), findsOneWidget);
    expect(find.text('Pizzería Demo'), findsNothing);
    await tester.tap(find.text('Todos'));
    await tester.pumpAndSettle();
    for (final t in ['Nuevo local', 'Buscar local', 'Qué usa', 'Menú + repartidor', '★ 4,7', '14 pedidos']) {
      expect(find.text(t), findsWidgets, reason: t);
    }
    await tester.tap(find.byTooltip('Acciones').first);
    await tester.pumpAndSettle();
    for (final t in ['Entrar a su panel', 'Editar local', 'Qué usa y tarifas', 'Correo y contraseña', 'Vista del local (como la ve el cliente)']) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cerrados'));
    await tester.pumpAndSettle();
    expect(find.text('Pizzería Demo'), findsNothing);
    await tester.tap(find.text('Minimarket Demo'));
    expect(opened?['name'], 'Minimarket Demo');
    expect(tester.takeException(), isNull);
  });
}
