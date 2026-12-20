import 'dart:io';

import 'package:adminexpress/admin_delivery_unified.dart';
import 'package:adminexpress/admin_marketplace_requirements.dart';
import 'package:adminexpress/admin_restaurant_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Rediseño de las pantallas de restaurantes. Las pruebas de diseño (sin overflow en móvil y
/// escritorio) corren siempre; los goldens de escritorio solo con EXPRESS_GOLDEN=1:
///   EXPRESS_GOLDEN=1 flutter test --update-goldens test/admin_restaurant_redesign_test.dart
final bool _golden = Platform.environment['EXPRESS_GOLDEN'] == '1';

Future<void> _fonts() async {
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/root/flutter-sdk-new';
  final dir = '$root/bin/cache/artifacts/material_fonts';
  if (!Directory(dir).existsSync()) return;
  Future<ByteData> r(String n) async =>
      ByteData.view(Uint8List.fromList(await File('$dir/$n').readAsBytes()).buffer);
  final f = FontLoader('Roboto')
    ..addFont(r('Roboto-Regular.ttf'))
    ..addFont(r('Roboto-Medium.ttf'))
    ..addFont(r('Roboto-Bold.ttf'));
  await f.load();
  final i = FontLoader('MaterialIcons')..addFont(r('MaterialIcons-Regular.otf'));
  await i.load();
}

const _zones = [
  {'id': 'z1', 'name': 'Iquique', 'city': 'Iquique', 'country_code': 'CL'},
  {'id': 'z2', 'name': 'Santiago', 'city': 'Santiago', 'country_code': 'CL'},
  {'id': 'z3', 'name': 'Trinidad', 'city': 'Trinidad', 'country_code': 'BO'},
];

final _categories = [
  {'category_key': 'restaurants', 'name': 'Restaurantes'},
];

final _merchant = <String, dynamic>{
  'id': 'm1',
  'zone_id': 'z1',
  'category_key': 'restaurants',
  'name': 'Pizza Tattu',
  'description': 'Pizzas a la piedra con masa madre, ingredientes frescos y delivery rápido.',
  'address': 'Arturo Pérez Canto 2050',
  'active': true,
  'production_visible': true,
  'is_sponsored': false,
  'open_override': true,
  'rating': 5,
  'eta_min_minutes': 15,
  'eta_max_minutes': 40,
  'delivery_fee': 3000,
  'minimum_order': 0,
  'sort_order': 100,
  'courier_mode': 'both',
  'tags': ['pizza', 'familiar', 'masa madre'],
  'latitude': -20.2307,
  'longitude': -70.1357,
  'business_hours': {
    'mon': [
      {'from': '12:00', 'to': '15:30'},
      {'from': '19:00', 'to': '23:30'},
    ],
    'tue': [
      {'from': '12:00', 'to': '15:30'},
    ],
    'fri': [
      {'from': '12:00', 'to': '00:30'},
    ],
  },
};

final _products = <Map<String, dynamic>>[
  {'id': 'p1', 'name': 'Pizza', 'price': 7500, 'currency_code': 'CLP', 'is_featured': false},
  {'id': 'p2', 'name': 'Bebida 1,5 L', 'price': 2000, 'currency_code': 'CLP', 'is_featured': true},
];

final _users = <Map<String, dynamic>>[
  {'user_id': 'u1', 'email': 'dueno@example.com', 'full_name': 'Dueña', 'role': 'manager', 'active': true},
];

final _requirements = <Map<String, dynamic>>[
  {'id': 'r1', 'label': 'Cédula del representante legal', 'description': 'Foto por ambos lados', 'required': true, 'active': true},
  {'id': 'r2', 'label': 'Inicio de actividades (SII)', 'description': 'PDF o foto', 'required': true, 'active': true},
  {'id': 'r3', 'label': 'Datos bancarios', 'description': 'Formulario para transferencias', 'required': false, 'active': true},
  {'id': 'r4', 'label': 'Fotos del local', 'description': 'Fachada y cocina', 'required': false, 'active': false},
];

Widget _editor({Map<String, dynamic>? commission}) => AdminRestaurantEditorPage(
      preloadedCommission: commission,
      merchant: _merchant,
      categories: _categories,
      zones: [for (final z in _zones) Map<String, dynamic>.from(z)],
      preloadedDetail: {'merchant': _merchant, 'products': _products},
      preloadedUsers: _users,
    );

Widget _quick() => Builder(
      builder: (context) => Container(
        color: const Color(0xFF6B7280),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860, maxHeight: 760),
          child: Material(
            color: const Color(0xFFF4F6FB),
            borderRadius: BorderRadius.circular(28),
            clipBehavior: Clip.antiAlias,
            child: MerchantQuickView(
              row: _merchant,
              products: _products,
              channel: 'production',
              readOnly: false,
              busy: false,
              onClose: () {},
              onSponsored: (_) {},
              onFeatured: (_, __) async {},
              onOpenPanel: () {},
              onBanner: () {},
            ),
          ),
        ),
      ),
    );

Widget _local() => Scaffold(
      appBar: AppBar(title: const Text('Vista administrativa del local')),
      body: MerchantLocalView(
        merchant: _merchant,
        products: _products,
        channel: 'production',
        onOpenPanel: () {},
        onOpenPortal: () {},
      ),
    );

Widget _requirementsView() => Scaffold(
      appBar: AppBar(title: const Text('Requisitos de restaurantes')),
      body: AdminRequirementsView(
        zones: [for (final z in _zones) Map<String, dynamic>.from(z)],
        requirements: _requirements,
        zoneId: 'z1',
        loading: false,
        onSelectZone: (_) async {},
        onAdd: () {},
        onEdit: (_) {},
        onDelete: (_) {},
        onToggle: (_) {},
      ),
    );

Future<void> _show(WidgetTester tester, Widget home, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(fontFamily: 'Roboto', useMaterial3: true),
    home: home,
  ));
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  setUpAll(_fonts);

  final screens = <String, Widget Function()>{
    'editor': _editor,
    'ficha rápida': _quick,
    'vista del local': _local,
    'requisitos': _requirementsView,
  };

  group('sin desbordes', () {
    for (final entry in screens.entries) {
      for (final size in const [Size(390, 800), Size(1440, 900)]) {
        testWidgets('${entry.key} a ${size.width.toInt()} px', (tester) async {
          await _show(tester, entry.value(), size);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  testWidgets('el editor mantiene sus pestañas y la acción de guardar', (tester) async {
    await _show(tester, _editor(), const Size(1440, 900));
    for (final t in ['Datos', 'Fotos', 'Ubicación', 'Horarios', 'Pedidos y envío', 'Credenciales']) {
      expect(find.text(t), findsOneWidget);
    }
    expect(find.text('Guardar cambios'), findsOneWidget);
    expect(find.text('ASÍ LO VE EL CLIENTE'), findsOneWidget);
    expect(find.text('Estado del local'), findsOneWidget);
    expect(find.text('Restaurante activo'), findsOneWidget);
    await tester.tap(find.text('Credenciales'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Ir al panel del restaurante'), findsOneWidget);
  });

  testWidgets('la visibilidad del editor sigue el entorno elegido', (tester) async {
    // Producción visible, Prueba oculto: en Prueba el local sale oculto.
    final merchant = {..._merchant, 'production_visible': true, 'preview_visible': false};
    Widget editor(String channel) => AdminRestaurantEditorPage(
          channel: channel,
          merchant: merchant,
          categories: _categories,
          zones: [for (final z in _zones) Map<String, dynamic>.from(z)],
          preloadedDetail: {'merchant': merchant, 'products': _products},
          preloadedUsers: _users,
          preloadedCommission: null,
        );
    await _show(tester, editor('preview'), const Size(1440, 900));
    expect(find.text('Oculto para clientes'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
    await _show(tester, editor('production'), const Size(1440, 900));
    expect(find.text('Visible para clientes'), findsWidgets);
  });

  testWidgets('comisión de Express: tarjeta, ejemplo en vivo y validación', (tester) async {
    await _show(tester, _editor(commission: {'commission_percent': 10, 'is_default': true}),
        const Size(1440, 900));
    await tester.tap(find.text('Pedidos y envío'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Comisión de Express'), findsOneWidget);
    expect(find.text('Valor por defecto'), findsOneWidget);
    expect(find.text('Pedido de CLP 10.000 → comisión CLP 1.000'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('commission_percent')), '2,5');
    await tester.pump();
    expect(find.text('Pedido de CLP 10.000 → comisión CLP 250'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('commission_percent')), '150');
    await tester.pump();
    expect(find.text('Escribe un porcentaje entre 0 y 100.'), findsOneWidget);
    expect(find.textContaining('Pedido de CLP 10.000'), findsNothing);
  });

  testWidgets('sin función de comisión en el servidor la tarjeta no aparece', (tester) async {
    await _show(tester, _editor(), const Size(1440, 900));
    await tester.tap(find.text('Pedidos y envío'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Comisión de Express'), findsNothing);
  });

  testWidgets('la ficha rápida no inventa cifras', (tester) async {
    await _show(tester, _quick(), const Size(1440, 900));
    expect(find.text('Ir al panel del restaurante'), findsOneWidget);
    expect(find.text('Productos'), findsOneWidget);
    expect(find.textContaining('Ventas'), findsNothing);
    expect(find.textContaining('Deuda'), findsNothing);
  });

  testWidgets('requisitos cuenta activos y obligatorios de la lista', (tester) async {
    await _show(tester, _requirementsView(), const Size(1440, 900));
    expect(find.text('Requisitos activos'), findsOneWidget);
    expect(find.text('3'), findsOneWidget); // activos
    expect(find.text('2'), findsOneWidget); // obligatorios
  });

  if (_golden) {
    testWidgets('golden admin_restaurante_pedidos_comision', (tester) async {
      await _show(tester, _editor(commission: {'commission_percent': 10, 'is_default': true}),
          const Size(1440, 1000));
      await tester.tap(find.text('Pedidos y envío'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await expectLater(find.byType(MaterialApp),
          matchesGoldenFile('goldens/admin_restaurante_pedidos_comision.png'));
    });
    for (final e in {
      'admin_restaurante_editar_datos': _editor,
      'admin_restaurante_ficha_rapida': _quick,
      'admin_restaurante_vista_local': _local,
      'admin_restaurante_requisitos': _requirementsView,
    }.entries) {
      testWidgets('golden ${e.key}', (tester) async {
        await _show(tester, e.value(), const Size(1440, 1000));
        await expectLater(
            find.byType(MaterialApp), matchesGoldenFile('goldens/${e.key}.png'));
      });
    }
  }
}
