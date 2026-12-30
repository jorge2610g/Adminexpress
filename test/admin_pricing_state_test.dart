import 'dart:convert';

import 'package:adminexpress/admin_pricing_model.dart';
import 'package:adminexpress/admin_pricing_page.dart';
import 'package:adminexpress/admin_pricing_service_dialog.dart';
import 'package:adminexpress/admin_pricing_services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Los estados de «Servicios y precios» son los que de verdad ve la app.
Json _row(String key, String name, {bool on = false, bool? seen, bool soon = false, String mode = 'offer'}) => {
      'id': key, 'service_key': key, 'name': name, 'vehicle_type': 'motorcycle', 'price_mode': mode,
      'enabled': on, 'passenger_visible': seen ?? (on && !parcelVehicleKeys.contains(key)), 'driver_visible': on,
      'allow_bidding': true, 'allow_fixed_price': true, 'scheduled_enabled': true, 'coming_soon': soon,
      'sort_order': 1,
    };

PricingData _data({
  List<String> order = const ['delivery'],
  bool parcel = true,
  bool moto = true,
  bool auto = false,
  bool ride = false,
  bool plus = false,
  String channel = 'production',
}) =>
    PricingData(
      zone: {
        'id': 'iq',
        'name': 'Iquique',
        'currency_code': 'CLP',
        'country_code': 'CL',
        'passenger_landing_order': channel == 'production' ? order : ['ride'],
        if (channel == 'preview') 'passenger_landing_order_preview': order,
      },
      channel: channel,
      services: [
        _row('motorcycle', 'Moto Express', on: ride),
        _row('motorcycle_plus', 'Moto Plus', on: plus),
        _row('parcel', 'Envíos', on: parcel),
        _row('delivery', 'Delivery', on: parcel),
        _row('parcel_moto', 'Envío · Moto', on: moto),
        _row('parcel_auto', 'Envío · Auto', on: auto),
        _row('parcel_carga', 'Envío · Carga'),
      ],
    );

void main() {
  final calls = <(String, Map<String, dynamic>)>[];
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(url: 'https://estados.example', anonKey: 'test', httpClient: MockClient((request) async {
      final sent = request.body.isEmpty ? null : jsonDecode(request.body);
      calls.add((request.url.pathSegments.last, Map<String, dynamic>.from(sent is Map ? sent : const {})));
      return http.Response('null', 200, headers: {'content-type': 'application/json'}, request: request);
    }));
  });
  tearDownAll(() async => Supabase.instance.dispose());
  setUp(calls.clear);

  String state(PricingData d, String key) => d.stateOf(d.service(key)!);
  List<String> saved() => [
        for (final (name, p) in calls)
          if (name == 'admin_set_zone_service_env_v1') '${p['p_service_key']}:${p['p_enabled']}',
      ];
  Object? order() => calls.where((c) => c.$1 == 'admin_update_zone_landing_order_env_v1').firstOrNull?.$2['p_order'];

  test('cada vehículo tiene su estado y el conteo no los suma aparte de Envíos', () {
    final d = _data();
    expect(state(d, 'parcel'), 'Activo');
    expect(state(d, 'parcel_moto'), 'Activo');
    expect(state(d, 'parcel_auto'), 'Apagado');
    expect(state(d, 'parcel_carga'), 'Apagado');
    expect(d.shown.map((s) => s['service_key']), isNot(contains('delivery')));
    expect(d.activeCount, 1);
    // Sin ningún vehículo encendido la app ofrece Moto.
    expect(state(_data(moto: false), 'parcel_moto'), 'Activo');
    // Con Envíos apagado no se listan.
    expect(_data(parcel: false).shown.map((s) => s['service_key']), isNot(contains('parcel_moto')));
    // «Muy pronto» en «parcel» pasa al vehículo encendido.
    final soon = _data();
    soon.service('parcel')!['coming_soon'] = true;
    expect(state(soon, 'parcel_moto'), 'Muy pronto');
    expect(state(soon, 'parcel_auto'), 'Apagado');
  });

  test('lo que no está en el inicio no sale como activo, en cada entorno', () {
    for (final channel in ['production', 'preview']) {
      final d = _data(ride: true, channel: channel);
      expect(state(d, 'motorcycle'), 'Apagado', reason: channel);
      expect(d.activeCount, 1);
      final noParcel = _data(order: const ['ride'], ride: true, channel: channel);
      expect(state(noParcel, 'parcel'), 'Apagado', reason: channel);
      expect(state(noParcel, 'motorcycle'), 'Activo', reason: channel);
    }
  });

  test('el último vehículo no se apaga', () async {
    final d = _data();
    await expectLater(saveServiceState(d, d.service('parcel_moto')!, 'Apagado', channel: 'production'),
        throwsA(contains('Deja al menos un vehículo')));
    expect(calls, isEmpty);
  });

  test('un vehículo se enciende en su fila y en el entorno elegido', () async {
    final d = _data(channel: 'preview');
    await saveServiceState(d, d.service('parcel_auto')!, 'Activo', channel: 'preview');
    expect(saved(), ['parcel_auto:true']);
    expect(calls.single.$2['p_channel'], 'preview');
  });

  test('Envíos guarda «parcel», «delivery» y el inicio juntos, sin tocar Viajes', () async {
    final on = _data(order: const ['ride'], ride: true, parcel: false);
    await saveServiceState(on, on.service('parcel')!, 'Activo', channel: 'production');
    expect(saved(), ['parcel:true', 'delivery:true']);
    expect(order(), ['ride', 'delivery']);

    calls.clear();
    final off = _data(order: const ['ride', 'delivery'], ride: true);
    await saveServiceState(off, off.service('parcel')!, 'Apagado', channel: 'production');
    expect(saved(), ['parcel:false', 'delivery:false']);
    expect(order(), ['ride']);
  });

  test('la ciudad no se queda sin ningún servicio', () async {
    final d = _data();
    await expectLater(saveServiceState(d, d.service('parcel')!, 'Apagado', channel: 'production'),
        throwsA(contains('al menos un servicio')));
    final rides = _data(order: const ['ride'], parcel: false, ride: true);
    await expectLater(saveServiceState(rides, rides.service('motorcycle')!, 'Apagado', channel: 'production'),
        throwsA(contains('al menos un servicio')));
    expect(calls, isEmpty);
  });

  test('un viaje activo pone Viajes en el inicio y apagar el último lo quita', () async {
    final d = _data();
    await saveServiceState(d, d.service('motorcycle')!, 'Activo', channel: 'production');
    expect(saved(), ['motorcycle:true']);
    expect(order(), ['delivery', 'ride']);

    calls.clear();
    final two = _data(order: const ['ride', 'delivery'], ride: true, plus: true);
    await saveServiceState(two, two.service('motorcycle')!, 'Apagado', channel: 'production');
    expect(order(), isNull);

    calls.clear();
    final last = _data(order: const ['ride', 'delivery'], ride: true);
    await saveServiceState(last, last.service('motorcycle')!, 'Apagado', channel: 'production');
    expect(saved(), ['motorcycle:false']);
    expect(order(), ['delivery']);
  });

  Future<void> show(WidgetTester tester, PricingData d) async {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: AdminPricingServicesTab(data: d, channel: 'production', canFares: true, onChanged: () {}))));
    await tester.pumpAndSettle();
  }

  testWidgets('el editor de un vehículo solo ofrece Activo o Apagado y guarda', (tester) async {
    await show(tester, _data());
    await tester.tap(find.text('Envío · Auto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quién lo ve'));
    await tester.pumpAndSettle();
    expect(find.text('Muy pronto'), findsNothing);
    expect(find.text('Lo ven los conductores'), findsNothing);
    await tester.tap(find.widgetWithText(ListTile, 'Activo'));
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(saved(), ['parcel_auto:true']);
  });

  testWidgets('un modo que no se usa sale «—» aunque haya tramos', (tester) async {
    await show(
        tester,
        PricingData(
          zone: const {'id': 'iq', 'name': 'Iquique', 'currency_code': 'CLP'},
          services: [_row('motorcycle', 'Moto Express', on: true, mode: 'fixed')],
          increment: 1,
          steps: const {
            'motorcycle': [
              {'up_to_km': 3, 'fare': 10}
            ]
          },
        ));
    expect(find.text('—'), findsOneWidget);
    expect(find.text('Por tramos'), findsOneWidget);
  });
}
