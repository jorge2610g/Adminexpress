import 'package:adminexpress/admin_customers_board.dart';
import 'package:adminexpress/admin_drivers_board.dart';
import 'package:adminexpress/admin_stores_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void _size(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Map<String, dynamic> _empty() => {'rows': [], 'counts': {}, 'money': false};

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.pump(const Duration(milliseconds: 400));
}

/// Pide la pestaña y lo escrito en cada carga.
Future<List<String>> _people(WidgetTester tester, {required bool drivers, String? initialTab}) async {
  _size(tester, const Size(1400, 900));
  final asked = <String>[];
  Future<Map<String, dynamic>> loader(String search, String tab, int limit, int offset) async {
    asked.add('$tab:$search');
    return _empty();
  }

  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: drivers
          ? AdminDriversBoard(
              channel: 'preview',
              zoneId: 'z',
              zoneName: 'Iquique',
              initialTab: initialTab ?? 'por_aprobar',
              revision: 0,
              showMoney: false,
              can: (_) => true,
              onOpen: (_) async {},
              onStatus: (_, __) async {},
              loader: loader,
            )
          : AdminCustomersBoard(channel: 'preview', zoneId: 'z', zoneName: 'Iquique', showMoney: true, loader: loader),
    ),
  ));
  await tester.pump();
  return asked;
}

void main() {
  test('las pestañas van en el orden pedido y «Todos» queda al final', () {
    expect([for (final t in driverTabs) t.$2], [
      'Por aprobar', 'Activos', 'Conectados', 'Con un problema', 'Suspendidos', 'Rechazados', 'Modo pasajero', 'Todos',
    ]);
    expect([for (final t in customerTabs) t.$2], [
      'Nuevos', 'Frecuentes', 'Sin pedir', 'Sin avisos', 'Con deuda', 'Por activar', 'Suspendidos', 'Bloqueados', 'Todos',
    ]);
  });

  for (final (name, drivers, first) in const [('conductores', true, 'por_aprobar'), ('clientes', false, 'nuevos')]) {
    testWidgets('$name: al entrar pide solo «$first» y al buscar pasa a «Todos»', (tester) async {
      final asked = await _people(tester, drivers: drivers);
      expect(asked, ['$first:']);

      await _type(tester, 'ana');
      expect(asked.last, 'todos:ana');
      await _type(tester, '');
      expect(asked.last, '$first:');

      // Si se toca otra pestaña mientras se busca, se respeta.
      await _type(tester, 'ana');
      await tester.tap(find.text('Suspendidos'));
      await tester.pump();
      expect(asked.last, 'suspendidos:ana');
      await _type(tester, 'ana m');
      expect(asked.last, 'suspendidos:ana m');
      await tester.tap(find.byTooltip('Borrar'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(asked.last, 'suspendidos:');
      expect(asked, isNot(contains('todos:')));
    });
  }

  testWidgets('un acceso directo abre su pestaña', (tester) async {
    expect(await _people(tester, drivers: true, initialTab: 'problema'), ['problema:']);
  });

  Future<List<String>> stores(WidgetTester tester, Size size,
      {List<Map<String, dynamic>>? applications, Object? error}) async {
    _size(tester, size);
    final sent = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AdminStoresList(
          channel: 'preview',
          zoneId: null,
          merchants: const [
            {'name': 'Pizzería Demo', 'category_key': 'restaurants'},
          ],
          applications: applications,
          applicationsError: error,
          onRetryApplications: () => sent.add('reintentar'),
          onApprove: (a) => sent.add('aprobar ${a['id']}'),
          onReject: (a) => sent.add('rechazar ${a['id']}'),
          onDocuments: (a) => sent.add('documentos ${a['id']}'),
          onRefresh: () async {},
          onNew: () {},
          onOpen: (_) => sent.add('abrir'),
          onEnter: null,
          onPreview: (_) {},
          onEdit: (_) {},
          onServices: (_) {},
          onAccess: (_) {},
        ),
      ),
    ));
    await tester.pump();
    return sent;
  }

  const request = {
    'id': 'a1',
    'restaurant_name': 'Sabores Demo',
    'email': 'demo@example.com',
    'address': 'Calle 1',
    'created_at': '2026-12-20T15:00:00Z',
    'requirements': [{}],
  };

  for (final size in const [Size(1360, 900), Size(390, 844)]) {
    testWidgets('locales abre en «Pendientes» con sus botones (${size.width.toInt()})', (tester) async {
      final sent = await stores(tester, size, applications: [request]);
      expect(find.text('Sabores Demo'), findsOneWidget);
      expect(find.textContaining('Restaurante · demo@example.com · 20/12/2026'), findsOneWidget);
      expect(find.text('Pizzería Demo'), findsNothing);
      expect(find.text('Qué usa'), findsNothing);
      expect(find.text('Súper'), findsNothing);
      for (final label in ['Aprobar', 'Rechazar', 'Documentos · 1']) {
        await tester.ensureVisible(find.text(label));
        await tester.tap(find.text(label));
      }
      expect(sent, ['aprobar a1', 'rechazar a1', 'documentos a1']);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('buscar pasa a «Todos», que no lleva solicitudes, y al borrar vuelve', (tester) async {
    await stores(tester, const Size(1360, 900), applications: [request]);
    await tester.enterText(find.byType(TextField), 'demo');
    await tester.pump();
    expect(find.text('Pizzería Demo'), findsOneWidget);
    expect(find.text('Sabores Demo'), findsNothing);
    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    expect(find.text('Sabores Demo'), findsOneWidget);
    expect(find.text('Pizzería Demo'), findsNothing);
  });

  testWidgets('si las solicitudes no cargan se puede reintentar', (tester) async {
    final sent = await stores(tester, const Size(1360, 900), error: 'sin red');
    await tester.tap(find.text('Reintentar'));
    expect(sent, ['reintentar']);
    expect(find.text('No hay locales por aprobar.'), findsNothing);
  });
}
