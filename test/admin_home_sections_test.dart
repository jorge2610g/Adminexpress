import 'package:adminexpress/admin_home_sections.dart';
import 'package:adminexpress/core/admin_controls.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _merchants = [
  {'id': 'm1', 'name': 'Sushi Demo', 'category_key': 'restaurants', 'zone_id': 'z'},
  {'id': 'm2', 'name': 'Minimarket Demo', 'category_key': 'markets', 'zone_id': 'z'},
];

List<Map<String, dynamic>> _sections() => [
      {
        'id': 's1', 'kind': 'banners', 'service_key': null, 'rule': 'all', 'title': 'Banners principales', 'active': true,
        'item_ids': [],
        'banners': [
          {'title': 'Rolls', 'merchant_id': 'm1', 'starts_at': '2026-12-01T04:00:00Z'},
          {'title': 'Fruta', 'merchant_id': 'm2'},
        ],
      },
      {
        'id': 's2', 'kind': 'merchants', 'service_key': 'restaurants', 'rule': 'rating', 'title': 'Restaurantes destacados',
        'active': true, 'item_ids': [], 'banners': [],
      },
      {
        'id': 's3', 'kind': 'banners', 'service_key': null, 'rule': 'all', 'title': 'Banner publicitario', 'active': true,
        'item_ids': [], 'banners': [],
      },
    ];

void main() {
  final calls = <(String, Map<String, dynamic>)>[];
  var fail = false;

  setUp(() {
    calls.clear();
    fail = false;
  });

  Future<dynamic> rpc(String name, Map<String, dynamic> params) async {
    calls.add((name, params));
    if (name == 'admin_home_sections_list') return _sections();
    if (name == 'admin_marketplace_merchant_detail') {
      return {
        'products': [
          {'id': 'p-${params['p_merchant_id']}', 'name': 'Plato ${params['p_merchant_id']}', 'active': true},
        ],
      };
    }
    if (fail) throw 'sin red';
    return 'nuevo';
  }

  Future<void> pump(WidgetTester tester,
      {Size size = const Size(1300, 900), bool readOnly = false, String? zone = 'z', Set<String>? services}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: AdminHomeSections(
            channel: 'preview',
            zoneId: zone,
            merchants: _merchants,
            readOnly: readOnly,
            rpc: rpc,
            servicesLoader: () async => services ?? {'viaje'},
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  List<String> names() => [for (final c in calls) c.$1];

  testWidgets('filas con su detalle y aviso según los servicios', (tester) async {
    await pump(tester);
    for (final text in [
      'Inicio de la app',
      '2 banners · Restaurante y Súper',
      'Locales · mejor calificados',
      'Sin banners: no se ve en la app',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.textContaining('Se ve cuando Restaurante'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final services in [
    {'envio', 'rest'},
    {'envio', 'super'},
    {'viaje', 'envio', 'rest', 'super'},
  ]) {
    testWidgets('con $services dice que se ve', (tester) async {
      await pump(tester, services: services);
      expect(find.textContaining('El cliente ve estas secciones'), findsOneWidget);
    });
  }

  testWidgets('solo con Restaurante y Súper avisa que falta otro', (tester) async {
    await pump(tester, services: {'rest', 'super'});
    expect(find.textContaining('junto con Viajes o Envíos'), findsOneWidget);
  });

  testWidgets('apagar manda la sección completa, sin perder banners', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('home-on-s1')));
    await tester.pumpAndSettle();
    expect(find.text('Oculta en la app'), findsOneWidget);
    final params = calls.last.$2;
    expect(calls.last.$1, 'admin_home_section_save');
    expect(params['p_active'], isFalse);
    expect(params['p_id'], 's1');
    expect(params['p_title'], 'Banners principales');
    expect(params['p_banners'], _sections().first['banners']);
  });

  testWidgets('si falla, vuelve atrás y avisa', (tester) async {
    await pump(tester);
    fail = true;
    await tester.tap(find.byTooltip('Bajar Banners principales'));
    await tester.pumpAndSettle();
    expect(calls.firstWhere((c) => c.$1 == 'admin_home_sections_order').$2['p_ids'], ['s2', 's1', 's3']);
    expect(find.textContaining('No se pudo guardar'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Banners principales')).dy,
        lessThan(tester.getTopLeft(find.text('Restaurantes destacados')).dy));
  });

  testWidgets('en el teléfono subir, bajar y editar van en el menú', (tester) async {
    await pump(tester, size: const Size(390, 844));
    expect(find.byTooltip('Bajar Banners principales'), findsNothing);
    await tester.tap(find.byTooltip('Acciones').first);
    await tester.pumpAndSettle();
    expect(find.text('Subir'), findsNothing);
    await tester.tap(find.text('Bajar'));
    await tester.pumpAndSettle();
    expect(names(), contains('admin_home_sections_order'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('elegidos a mano: exige uno, carga productos al abrir y guarda en orden', (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip('Agregar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Productos'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Título'), 'Lo nuestro');
    await tester.tap(find.text('Con descuento'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Elegidos a mano').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('Elige al menos un producto.'), findsOneWidget);
    expect(names(), isNot(contains('admin_marketplace_merchant_detail')));

    await tester.tap(find.text('Elegir productos (0)'));
    await tester.pumpAndSettle();
    // Solo los locales del servicio elegido.
    expect(find.text('Plato m2'), findsNothing);
    await tester.tap(find.text('Plato m1'));
    await tester.tap(find.widgetWithText(FilledButton, 'Listo'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();
    final params = calls.lastWhere((c) => c.$1 == 'admin_home_section_save').$2;
    expect(params['p_id'], isNull);
    expect(params['p_kind'], 'products');
    expect(params['p_rule'], 'manual');
    expect(params['p_item_ids'], ['p-m1']);
  });

  testWidgets('editar un banner conserva los demás y sus fechas; eliminar pide confirmar', (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip('Editar Banners principales'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Editar Rolls'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Frase'), 'Rolls hoy');
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();
    final banners = calls.lastWhere((c) => c.$1 == 'admin_home_section_save').$2['p_banners'] as List;
    expect(banners, hasLength(2));
    expect(banners[0]['title'], 'Rolls hoy');
    expect(DateTime.parse(banners[0]['starts_at'] as String), DateTime.utc(2026, 12, 1, 4));
    expect(banners[1]['title'], 'Fruta');

    await tester.tap(find.text('Eliminar sección'));
    await tester.pumpAndSettle();
    expect(names(), isNot(contains('admin_home_section_delete')));
    await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
    await tester.pumpAndSettle();
    expect(names(), contains('admin_home_section_delete'));
  });

  testWidgets('solo lectura y sin ciudad', (tester) async {
    await pump(tester, readOnly: true);
    expect(find.text('Agregar'), findsNothing);
    expect(find.byTooltip('Editar Banners principales'), findsNothing);
    expect(tester.widget<AdminSwitch>(find.byKey(const ValueKey('home-on-s1'))).onChanged, isNull);

    calls.clear();
    await pump(tester, zone: null);
    expect(find.textContaining('Elige una ciudad'), findsOneWidget);
    expect(calls, isEmpty);
  });
}
