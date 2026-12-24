import 'package:adminexpress/admin_home.dart';
import 'package:adminexpress/admin_shell.dart';
import 'package:adminexpress/core/admin_zone_clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _row(String id, String service, String state, DateTime at, {num total = 1000}) => {
      'id': id, 'ref': id, 'service': service, 'kind': service == 'viaje' ? 'ride' : 'order', 'state': state,
      'created_at': zoneInstant(at).toIso8601String(), 'total': total, 'currency': 'BOB',
      'origin': 'Avenida del Mercado con un nombre muy largo 1234', 'destination': 'Plaza principal José Ballivián',
      'merchant_name': 'Pizzería Demo',
    };

void main() {
  setUp(() => adminZoneCountry = 'BO');
  tearDown(() => adminZoneCountry = null);

  test('los pedidos por hora usan la hora de la ciudad y llenan los huecos', () {
    final rows = [_row('1', 'viaje', 'fin', DateTime(2026, 12, 24, 9, 5)), _row('2', 'viaje', 'fin', DateTime(2026, 12, 24, 9, 50)),
      _row('3', 'viaje', 'canc', DateTime(2026, 12, 24, 23, 10))];
    final hours = adminOrdersPerHour(rows, DateTime(2026, 12, 24, 23, 30));
    expect(hours.first, (9, 2));
    expect(hours.last, (23, 1));
    expect(hours.length, 15);
  });

  test('sin pedidos quedan 8 horas en cero', () {
    expect(adminOrdersPerHour(const [], DateTime(2026, 12, 24, 15, 30)), [for (var h = 8; h <= 15; h++) (h, 0)]);
    expect(adminOrdersPerHour(const [], DateTime(2026, 12, 24, 3)), [for (var h = 0; h <= 7; h++) (h, 0)]);
  });

  for (final width in [390.0, 1400.0]) {
    testWidgets('sin pedidos el gráfico sale y no desborda a $width', (tester) async {
      tester.view.physicalSize = Size(width, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: AdminHomePage(
            tasks: const [],
            rows: const [],
            kinds: const ['viaje', 'envio', 'rest', 'super'],
            metrics: const {},
            onRefresh: () async {},
          ),
        ),
      ));
      final bars = adminOrdersPerHour(const [], zoneNow());
      expect(bars.length, 8);
      for (final (h, _) in bars) {
        final size = tester.getSize(find.byKey(ValueKey('hora-$h')));
        expect(size.height, closeTo(3.6, .01));
        expect(size.width, greaterThan(0));
      }
      expect(find.text('Pedidos por hora'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  test('saluda según la hora', () {
    expect([3, 9, 15, 21].map(adminGreeting), ['Buenas noches', 'Buenos días', 'Buenas tardes', 'Buenas noches']);
  });

  for (final width in [320.0, 390.0, 1000.0, 1400.0]) {
    testWidgets('Inicio, barra y selector caben a $width', (tester) async {
      tester.view.physicalSize = Size(width, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final now = zoneNow();
      final taps = <String>[];
      adminPending.value = const {6: 1, 40: 7, 41: 120};
      addTearDown(() => adminPending.value = const {});
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Column(children: [
            AdminTopBar(
              title: 'Inicio',
              scope: AdminScopePill(city: 'Trinidad', detail: 'Producción', preview: false, onTap: () => taps.add('ciudad')),
              onNewTrip: width < 600 ? null : () {},
              onRefresh: () {},
              account: const Icon(Icons.account_circle_outlined),
            ),
            Expanded(
              child: AdminHomePage(
                tasks: [
                  AdminHomeTask('Emergencias', 'Atender ahora', 1, Icons.sos_rounded, Colors.red, () => taps.add('sos')),
                  AdminHomeTask('Pedidos con problema', 'Sin repartidor, sin respuesta o sin reembolso', 5, Icons.receipt, Colors.orange, () {}),
                  AdminHomeTask('Solicitudes', 'x', 0, Icons.person, Colors.blue, () {}),
                ],
                rows: [
                  _row('a', 'viaje', 'fin', now, total: 1250.5), _row('b', 'rest', 'busca', now), _row('c', 'super', 'canc', now),
                ],
                kinds: const ['viaje', 'envio', 'rest', 'super'],
                metrics: const {'drivers_online': 4, 'drivers_available': 2},
                onRefresh: () async {},
                onMap: () {},
                onOpen: (id) => taps.add(id),
              ),
            ),
          ]),
          bottomNavigationBar: AdminBottomBar(
            selected: 0,
            items: [for (final g in adminMenu) ...g.$2],
            onSelected: (s) => taps.add('ir $s'),
            onMore: () => taps.add('más'),
          ),
        ),
      ));
      expect(find.text('6 cosas esperan por ti'), findsOneWidget);
      expect(find.text('99+'), findsOneWidget);
      // La que está en cero también se ve, después de las que esperan respuesta.
      expect(find.text('Solicitudes'), findsWidgets);
      // El texto de ayuda solo cabe en computadora; en el teléfono los cuadros van de dos en dos.
      expect(find.text('x'), width < 700 ? findsNothing : findsOneWidget);
      if (width < 700) {
        expect(tester.getTopLeft(find.text('Emergencias')).dx, lessThan(tester.getTopLeft(find.text('Pedidos con problema')).dx));
        expect(tester.getTopLeft(find.text('Emergencias')).dy, tester.getTopLeft(find.text('Pedidos con problema')).dy);
      }
      final last = tester.getTopLeft(find.text('Solicitudes').first), first = tester.getTopLeft(find.text('Emergencias'));
      expect(last.dy > first.dy || last.dx > first.dx, isTrue);
      for (final t in ['Trinidad', 'Emergencias', 'Pedidos', 'Más']) {
        await tester.tap(find.text(t).last);
      }
      await tester.tap(find.textContaining('Pizzería Demo →'));
      expect(taps, ['ciudad', 'sos', 'ir 43', 'más', 'b']);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('las tarjetas en cero se ven, abren su módulo y no inventan ceros', (tester) async {
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final taps = <String>[];
    Future<void> show(int? money) => tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: AdminHomePage(
              tasks: [
                AdminHomeTask('Solicitudes', 'x', 0, Icons.person, Colors.blue, () => taps.add('sol')),
                AdminHomeTask('Dinero por aprobar', 'y', money, Icons.wallet, Colors.green, () => taps.add('din')),
              ],
              rows: const [],
              kinds: const ['viaje'],
              metrics: const {},
              onRefresh: () async {},
            ),
          ),
        ));
    await show(0);
    expect(find.text('Todo en orden'), findsOneWidget);
    await tester.tap(find.text('Solicitudes'));
    await tester.tap(find.text('Dinero por aprobar'));
    expect(taps, ['sol', 'din']);
    await show(null);
    expect(find.text('—'), findsOneWidget);
    expect(find.text('Todo en orden'), findsNothing);
    await show(2);
    expect(find.text('2 cosas esperan por ti'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Dinero por aprobar')).dx, lessThan(tester.getTopLeft(find.text('Solicitudes')).dx));
  });
}
