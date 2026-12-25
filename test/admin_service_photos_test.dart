import 'dart:convert';

import 'package:adminexpress/admin_driver_document_viewer.dart';
import 'package:adminexpress/admin_services_dialogs.dart';
import 'package:adminexpress/core/admin_zone_clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _id = '00000000-0000-4000-8000-000000000009';

Map<String, dynamic> _row = {};
Object? _photos;
bool _fails = false;
final _calls = <(String, Map<String, dynamic>)>[];

Map<String, dynamic> _service(String state, {String kind = 'ride', String service = 'envio'}) => {
      'id': _id, 'ref': 'AB12CD', 'kind': kind, 'service': service, 'state': state,
      'customer_name': 'Luisa Paredes', 'origin': 'Tarapacá 455', 'destination': 'La Tirana 3100',
      'total': 2800, 'currency': 'CLP', 'payment_method': 'cash', 'payment_status': 'pending',
      'created_at': '2026-12-24T15:00:00Z', 'can': <String>[], 'log': <Object>[],
    };

Map<String, dynamic> _photo({String? path, String? at, String? reason}) => {'path': path, 'at': at, 'skip_reason': reason};

List<Map<String, dynamic>> _sent(String name) => [for (final c in _calls) if (c.$1 == name) c.$2];

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(url: 'https://fotos.example', anonKey: 'test', httpClient: MockClient((request) async {
      final path = request.url.path, name = request.url.pathSegments.last;
      final sent = request.body.isEmpty ? null : jsonDecode(request.body);
      _calls.add((path.contains('/object/sign/') ? 'sign:$path' : name, Map<String, dynamic>.from(sent is Map ? sent : const {})));
      http.Response json(Object? body, [int code = 200]) =>
          http.Response(jsonEncode(body), code, headers: {'content-type': 'application/json'}, request: request);
      if (path.contains('/object/sign/')) return json({'signedURL': '/object/sign/x.jpg?token=1'});
      if ((name == 'admin_shipment_photos_v1' || name == 'admin_order_photos_v1') && _fails) return json({'message': 'no existe', 'code': 'PGRST202'}, 404);
      return json(switch (name) {
        'admin_service_detail_v1' => _row,
        'admin_shipment_photos_v1' || 'admin_order_photos_v1' => _photos,
        _ => null,
      });
    }));
  });
  tearDownAll(() async => Supabase.instance.dispose());
  setUp(() {
    _calls.clear();
    _fails = false;
    _photos = {'pickup': _photo(), 'delivery': _photo(), 'driver_name': 'Marta'};
    adminZoneCountry = 'BO';
  });
  tearDown(() => adminZoneCountry = null);

  Future<void> open(WidgetTester tester, {double width = 1280}) async {
    tester.view.physicalSize = Size(width, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: ServiceDialog(channel: 'preview', id: _id, superAdmin: false))));
    await settle(tester);
    addTearDown(() => tester.pumpWidget(const SizedBox()));
  }

  for (final width in [390.0, 1280.0]) {
    testWidgets('las dos fotos, lado a lado, con su hora y en grande (${width.toInt()} px)', (tester) async {
      _row = _service('fin');
      _photos = {
        'pickup': _photo(path: 'd/shipment-proof/t-pickup.jpg', at: '2026-12-24T15:10:00Z'),
        'delivery': _photo(path: 'd/shipment-proof/t-delivery.jpg', at: '2026-12-24T15:36:00Z'),
      };
      await open(tester, width: width);
      expect(tester.takeException(), isNull);
      expect(find.text('Fotos del envío'), findsOneWidget);
      expect(_sent('admin_shipment_photos_v1').single, {'p_channel': 'preview', 'p_ride_request_id': _id});
      expect(find.textContaining('11:10'), findsOneWidget);
      expect(find.textContaining('11:36'), findsOneWidget);
      expect(tester.getTopLeft(find.text('Al recoger')).dy, tester.getTopLeft(find.text('Al entregar')).dy);
      expect(_calls.where((c) => c.$1.contains('/parcel-evidence/d/shipment-proof/t-')), hasLength(2));

      await tester.ensureVisible(find.byKey(const ValueKey('photo-delivery')));
      await tester.tap(find.byKey(const ValueKey('photo-delivery')));
      await settle(tester);
      expect(find.byType(AdminDocumentViewer), findsOneWidget);
      expect(find.text('Al entregar · Envío #AB12CD'), findsOneWidget);
    });
  }

  testWidgets('sin foto: el motivo, «Todavía no» y «No se tomó» según la etapa', (tester) async {
    _row = _service('asig');
    await open(tester);
    expect(find.text('Todavía no'), findsNWidgets(2));

    await tester.pumpWidget(const SizedBox());
    _row = _service('curso');
    _photos = {'pickup': _photo(at: '2026-12-24T15:10:00Z', reason: 'La cámara no funciona'), 'delivery': _photo()};
    await open(tester);
    expect(find.text('No se pudo tomar: La cámara no funciona'), findsOneWidget);
    expect(find.textContaining('11:10'), findsOneWidget);
    expect(find.text('Todavía no'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    _row = _service('fin');
    _photos = {'pickup': _photo(), 'delivery': _photo()};
    await open(tester);
    expect(find.text('No se tomó'), findsNWidgets(2));
    expect(find.byType(AdminDocumentThumbnail), findsNothing);
  });

  testWidgets('se actualiza con la ficha y un fallo pasajero no la borra', (tester) async {
    _row = _service('curso');
    await open(tester);
    expect(find.text('Todavía no'), findsOneWidget);

    _photos = {'pickup': _photo(path: 'd/p.jpg', at: '2026-12-24T15:10:00Z'), 'delivery': _photo()};
    await tester.pump(const Duration(seconds: 12));
    await settle(tester);
    expect(find.byKey(const ValueKey('photo-pickup')), findsOneWidget);

    _fails = true;
    await tester.pump(const Duration(seconds: 12));
    await settle(tester);
    expect(find.byKey(const ValueKey('photo-pickup')), findsOneWidget);
  });

  for (final (name, fails, value) in [('la función falla o no existe', true, null), ('el servidor no da fotos', false, null)]) {
    testWidgets('$name: la ficha sigue igual, sin la sección', (tester) async {
      _row = _service('fin');
      _fails = fails;
      _photos = value;
      await open(tester);
      expect(_sent('admin_shipment_photos_v1'), hasLength(1));
      expect(find.text('Fotos del envío'), findsNothing);
      expect(find.text('Recorrido'), findsOneWidget);
      expect(find.text('Historial'), findsOneWidget);
      expect(find.textContaining('No se pudo actualizar'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('pedido de restaurante o súper con repartidor: las dos fotos', (tester) async {
    for (final service in ['rest', 'super']) {
      _calls.clear();
      _row = _service('fin', kind: 'order', service: service);
      _photos = {
        'pickup': _photo(path: 'd/order-proof/e-pickup.jpg', at: '2026-12-24T15:10:00Z'),
        'delivery': _photo(path: 'd/order-proof/e-delivery.jpg', at: '2026-12-24T15:36:00Z'),
      };
      await open(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('Fotos del pedido'), findsOneWidget, reason: service);
      expect(find.text('Fotos del envío'), findsNothing);
      expect(_sent('admin_order_photos_v1').single, {'p_channel': 'preview', 'p_order_id': _id});
      expect(_sent('admin_shipment_photos_v1'), isEmpty);
      await tester.ensureVisible(find.byKey(const ValueKey('photo-delivery')));
      await tester.tap(find.byKey(const ValueKey('photo-delivery')));
      await settle(tester);
      expect(find.text('Al entregar · Pedido #AB12CD'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('pedido sin repartidor o anterior: la ficha sigue igual', (tester) async {
    _row = _service('fin', kind: 'order', service: 'rest');
    _photos = null;
    await open(tester);
    expect(_sent('admin_order_photos_v1'), hasLength(1));
    expect(find.text('Fotos del pedido'), findsNothing);
    expect(find.text('Recorrido'), findsOneWidget);
  });

  testWidgets('viajes, fletes y entregas antiguas no piden fotos', (tester) async {
    for (final (kind, service) in [('ride', 'viaje'), ('delivery', 'envio')]) {
      _row = _service('fin', kind: kind, service: service);
      await open(tester);
      expect(find.text('Recorrido'), findsOneWidget, reason: '$kind $service');
      expect(find.text('Fotos del envío'), findsNothing, reason: '$kind $service');
      await tester.pumpWidget(const SizedBox());
    }
    expect(_sent('admin_shipment_photos_v1'), isEmpty);
    expect(_sent('admin_order_photos_v1'), isEmpty);
  });
}

/// La ficha consulta al servidor simulado en varios pasos; el círculo de carga impide `pumpAndSettle`.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}
