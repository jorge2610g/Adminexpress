import 'package:adminexpress/admin_restaurant_editor.dart';
import 'package:adminexpress/business_hours.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _show(WidgetTester tester, String from, String to) async {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final merchant = <String, dynamic>{
    'id': 'm1',
    'zone_id': 'z1',
    'category_key': 'restaurants',
    'name': 'Pizza Tattu',
    'business_hours': {
      'mon': [
        {'from': from, 'to': to},
      ],
    },
  };
  await tester.pumpWidget(MaterialApp(
    home: AdminRestaurantEditorPage(
      merchant: merchant,
      categories: const [
        {'category_key': 'restaurants', 'name': 'Restaurantes'},
      ],
      zones: const [
        {'id': 'z1', 'name': 'Iquique', 'city': 'Iquique', 'country_code': 'CL'},
      ],
      preloadedDetail: {'merchant': merchant, 'products': const []},
      preloadedUsers: const [],
      preloadedCommission: null,
    ),
  ));
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(find.text('Horarios'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  test('un tramo puede cerrar al día siguiente; no a la misma hora', () {
    expect(businessRangeValid('18:00', '00:00'), isTrue);
    expect(businessRangeValid('18:00', '02:00'), isTrue);
    expect(businessRangeValid('09:00', '09:00'), isFalse);
    expect(businessRangeOvernight('18:00', '00:00'), isTrue);
    expect(businessRangeOvernight('18:00', '02:00'), isTrue);
    expect(businessRangeOvernight('09:00', '22:00'), isFalse);
  });

  testWidgets('avisa que cierra al día siguiente', (tester) async {
    await _show(tester, '18:00', '02:00');
    expect(find.text('Cierra al día siguiente'), findsOneWidget);
  });

  testWidgets('a las 00:00 no hace falta el aviso', (tester) async {
    await _show(tester, '18:00', '00:00');
    expect(find.text('Cierra al día siguiente'), findsNothing);
  });

  testWidgets('no guarda un tramo que abre y cierra a la misma hora',
      (tester) async {
    await _show(tester, '09:00', '09:00');
    await tester.tap(find.text('Guardar cambios'));
    await tester.pump();
    expect(
        find.text(
            'Lunes: la apertura y el cierre no pueden ser la misma hora.'),
        findsOneWidget);
  });
}
