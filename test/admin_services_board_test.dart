import 'package:adminexpress/admin_services_board.dart';
import 'package:adminexpress/admin_services_dialogs.dart';
import 'package:adminexpress/admin_services_model.dart';
import 'package:adminexpress/core/admin_responsive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> order({List<String> can = const [], String state = 'busca', String? alert}) => {
      'id': '00000000-0000-4000-8000-000000000001',
      'ref': 'C7D8E9',
      'kind': 'order',
      'service': 'restaurante',
      'state': state,
      'alert': alert,
      'customer_name': 'Valentina Rodríguez Quispe',
      'customer_phone': '+56 9 1234 5678',
      'merchant_name': 'Restaurante La Esquina del Puerto de Iquique',
      'driver_name': 'Marco Antonio Fernández Rojas',
      'origin': 'Calle Baquedano 1020, Iquique',
      'destination': 'Avenida Arturo Prat Chacón 3082, Iquique',
      'total': 121590,
      'currency': 'CLP',
      'payment_method': 'mercado_pago',
      'payment_status': 'paid',
      'created_at': '2026-12-23T15:00:00Z',
      'can': can,
    };

void main() {
  Future<void> pump(WidgetTester tester, double width, Widget child) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child))));
  }

  test('solo salen los botones que permite el servidor, en el orden de la maqueta', () {
    expect(serviceButtons(order()).map((b) => b.action), isEmpty);
    expect(serviceButtons(order(can: ['cancel', 'release', 'reassign'])).map((b) => b.label),
        ['Reasignar', 'Liberar', 'Cancelar']);
  });

  test('cada servicio cae en su pestaña y se busca por número, nombre o teléfono', () {
    expect(serviceInTab(order(), 'Buscando'), isTrue);
    expect(serviceInTab(order(), 'Por atender'), isFalse);
    expect(serviceInTab(order(alert: '12 min sin repartidor'), 'Por atender'), isTrue);
    for (final query in ['#c7d8e9', 'valentina', '12345678', 'baquedano']) {
      expect(serviceMatches(order(), query), isTrue, reason: query);
    }
    expect(serviceMatches(order(), 'otra persona'), isFalse);
  });

  for (final width in [360.0, 1280.0]) {
    testWidgets('la fila cabe en ${width.toInt()} px y su menú da la acción', (tester) async {
      String? action;
      await pump(tester, width, ServiceRowTile(
        row: order(can: ['reassign', 'cancel'], alert: 'El repartidor pidió reasignar: se me pinchó la rueda'),
        narrow: width < 700,
        onOpen: () {},
        onAction: (value) => action = value,
      ));
      expect(tester.takeException(), isNull);
      expect(find.textContaining('C7D8E9'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.more_vert_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reasignar'));
      await tester.pumpAndSettle();
      expect(action, 'reassign');
    });
  }

  testWidgets('los botones bajan bajo el título en teléfono y siguen al lado en escritorio', (tester) async {
    final bar = AdminBar(children: [
      const Expanded(child: Text('Suscripciones de conductores')),
      FilledButton(onPressed: () {}, child: const Text('Configurar')),
    ]);
    await pump(tester, 360, bar);
    expect(tester.getTopLeft(find.byType(FilledButton)).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(find.text('Suscripciones de conductores')).dy));
    await pump(tester, 1280, bar);
    expect(tester.getCenter(find.byType(FilledButton)).dy,
        closeTo(tester.getCenter(find.text('Suscripciones de conductores')).dy, 1));
  });

  testWidgets('las cifras van de dos en dos en teléfono', (tester) async {
    await pump(tester, 360, AdminTileWrap(children: [
      for (var i = 0; i < 4; i++) SizedBox(key: ValueKey(i), width: 190, height: 40),
    ]));
    double top(int i) => tester.getTopLeft(find.byKey(ValueKey(i))).dy;
    expect(top(0), top(1));
    expect(top(2), greaterThan(top(0)));
    expect(tester.getTopRight(find.byKey(const ValueKey(1))).dx, lessThanOrEqualTo(360));
  });

  test('el PIN se pide solo mientras sirve', () {
    expect(serviceMayHavePin(order(state: 'asig')), isTrue);
    expect(serviceMayHavePin(order(state: 'curso')), isTrue);
    for (final state in ['nuevo', 'prep', 'busca', 'fin', 'canc']) {
      expect(serviceMayHavePin(order(state: state)), isFalse, reason: state);
    }
    Map<String, dynamic> ride(String service, String state) => {...order(state: state), 'kind': 'ride', 'service': service};
    expect(serviceMayHavePin(ride('viaje', 'asig')), isTrue);
    expect(serviceMayHavePin(ride('viaje', 'curso')), isFalse);
    expect(serviceMayHavePin(ride('envio', 'asig')), isFalse);
  });

  for (final width in [300.0, 440.0]) {
    testWidgets('la tarjeta del PIN cabe en ${width.toInt()} px', (tester) async {
      await pump(tester, width, ServicePinCard(row: order(state: 'curso'), pin: const {'kind': 'delivery', 'code': '048213'}));
      expect(find.text('048213'), findsOneWidget);
      expect(find.text('PIN de entrega del cliente'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
