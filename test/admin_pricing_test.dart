import 'dart:async';
import 'dart:convert';

import 'package:adminexpress/admin_pricing_charges.dart';
import 'package:adminexpress/admin_pricing_demand.dart';
import 'package:adminexpress/admin_pricing_model.dart';
import 'package:adminexpress/admin_pricing_page.dart';
import 'package:adminexpress/admin_pricing_places.dart';
import 'package:adminexpress/admin_rules.dart';
import 'package:adminexpress/admin_pricing_rules.dart';
import 'package:adminexpress/admin_pricing_services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Json _fare(String scope, String? key, num base, num km, num min, {String mode = 'offer', String? zone = 'iq', num minute = 0}) =>
    {
      'id': '$scope-$key-$mode', 'scope_type': scope, 'service_key': key, 'zone_id': scope == 'zone_service' ? zone : null,
      'price_mode': mode, 'base_fare': base, 'per_km': km, 'minimum_fare': min, 'per_minute': minute,
      'surge_multiplier': 1, 'commission_percent': 10, 'active': true,
    };

Json _service(String key, String name, {String mode = 'both', bool on = true}) => {
      'id': key, 'service_key': key, 'name': name, 'vehicle_type': 'motorcycle', 'price_mode': mode,
      'enabled': on, 'passenger_visible': on, 'driver_visible': on, 'allow_bidding': true,
      'allow_fixed_price': true, 'scheduled_enabled': true, 'coming_soon': false, 'sort_order': 1,
    };

const _settings = <String, dynamic>{
  'enabled': true, 'min_requests': 3, 'radius_km': .75, 'window_minutes': 5, 'elevated_multiplier': 1.1,
  'high_multiplier': 1.2, 'critical_multiplier': 1.35, 'max_multiplier': 1.5, 'low_multiplier': .9,
  'low_min_drivers': 2, 'low_ratio': .5, 'elevated_ratio': 1.2, 'high_ratio': 2, 'critical_ratio': 3,
};

void main() {
  final fares = [
    _fare('global', null, 100, 100, 100, zone: null),
    _fare('zone_service', 'motorcycle', 1000, 350, 1200),
    _fare('zone_service', 'motorcycle', 1200, 400, 1400, mode: 'fixed'),
  ];

  test('la calculadora sigue al servidor: tarifa, mínimo, tramos y redondeo', () {
    final offer = effectiveFare(fares, 'iq', 'motorcycle', 'offer');
    final fixed = effectiveFare(fares, 'iq', 'motorcycle', 'fixed');
    expect(fareAmount(offer, [], 5, 1), 2750);
    expect(fareAmount(fixed, [], 5, 1), 3200);
    expect(fareAmount(offer, [], 0, 1), 1200); // mínimo
    expect(effectiveFare(fares, 'iq', 'xl', 'fixed')!['scope_type'], 'global');
    expect(fareKey(fares, 'iq', 'parcel_moto', 'offer'), 'parcel');
    // Multiplicador fijo y redondeo a 0,50.
    expect(fareAmount({...offer!, 'base_fare': 8, 'per_km': .33, 'minimum_fare': 0, 'surge_multiplier': 1.5}, [], 1, .5), 12.5);
    final steps = [
      {'up_to_km': 3, 'fare': 10},
      {'up_to_km': 5, 'fare': 14},
    ];
    expect(fareAmount(offer, steps, 3, .01), 10);
    expect(fareAmount(offer, steps, 3.1, .01), 14);
    expect(fareAmount(offer, steps, 6.2, .01), 18); // 14 + 2 km × 2
    // Lo que no se puede saber no se muestra.
    expect(fareAmount(_fare('zone_service', 'a', 1, 1, 1, minute: 2), [], 5, 1), isNull);
    expect(fareAmount(null, [], 5, 1), isNull);
    expect(fareAmount(offer, null, 5, 1), isNull);
    expect(fareAmount(offer, [], 5, null), isNull);
  });

  test('las etiquetas de demanda son el aumento guardado', () {
    expect([1.1, 1.2, 1.35, 1.5, .9].map(demandPercent), ['+10 %', '+20 %', '+35 %', '+50 %', '-10 %']);
  });

  final calls = <String, Map<String, dynamic>>{};
  final log = <(String, Map<String, dynamic>)>[];
  var savedSteps = <Json>[];
  Map<String, dynamic>? demandSettings = _settings;
  Future<void>? Function(Map<String, dynamic>)? hold;
  var summaryFails = false;
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(url: 'https://precios.example', anonKey: 'test', httpClient: MockClient((request) async {
      final name = request.url.pathSegments.last;
      final sent = request.body.isEmpty ? null : jsonDecode(request.body);
      final params = Map<String, dynamic>.from(sent is Map ? sent : const {});
      calls[name] = params;
      log.add((name, params));
      if (name == 'admin_distance_fare_steps_replace') savedSteps = [for (final s in params['p_steps'] as List) Json.from(s as Map)];
      await hold?.call(params);
      final late = params['p_zone_id'] == 'iq' && hold != null;
      final body = name == 'admin_dynamic_pricing_qa_state_scoped'
          ? {'settings': late ? {...?demandSettings, 'window_minutes': 7} : demandSettings}
          : switch (name) {
              'admin_distance_fare_steps_get' => {'steps': savedSteps},
              'admin_settings_get' => <String, dynamic>{},
              'admin_feature_switch_scopes_v1' => {'rules': [], 'zones': [], 'log': []},
              'admin_demand_summary_v1' => {'days': 30, 'total': late ? 999 : 412, 'normal': 404, 'raised': 0, 'lowered': 8},
              _ => null,
            };
      if (name == 'admin_demand_summary_v1' && summaryFails) {
        return http.Response('{"message":"falla"}', 500, request: request);
      }
      return http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json'}, request: request);
    }));
  });
  tearDownAll(() async => Supabase.instance.dispose());
  setUp(() {
    calls.clear();
    log.clear();
    savedSteps = [];
  });

  Future<void> show(WidgetTester tester, Widget page, {double width = 1200}) async {
    tester.view.physicalSize = Size(width, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: page)));
    await tester.pumpAndSettle();
  }

  PricingData data() => PricingData(
        zone: {'id': 'iq', 'name': 'Iquique', 'currency_code': 'CLP'},
        services: [_service('motorcycle', 'Moto Express'), _service('xl', 'XL', on: false)],
        fares: fares,
        increment: 1,
        steps: const {'motorcycle': [], 'xl': []},
      );

  for (final width in [1200.0, 390.0]) {
    testWidgets('Servicios: precios, calculadora y ancho $width', (tester) async {
      await show(tester, AdminPricingServicesTab(data: data(), channel: 'production', canFares: true, onChanged: () {}),
          width: width);
      expect(find.text('Moto Express'), findsOneWidget);
      expect(find.text('Apagado'), findsOneWidget);
      expect(find.textContaining('CLP 3.200'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('pricing-km')), '10');
      await tester.pump();
      expect(find.textContaining('CLP 5.200'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('guardar un servicio solo escribe la tarifa que cambió', (tester) async {
    await show(tester, AdminPricingServicesTab(data: data(), channel: 'production', canFares: true, onChanged: () {}));
    await tester.tap(find.text('Moto Express'));
    await tester.pumpAndSettle();
    final box = find.byKey(const ValueKey('fare-fixed'));
    await tester.enterText(find.descendant(of: box, matching: find.byType(TextField)).first, '1300');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(calls.keys, ['admin_upsert_service', 'admin_set_zone_service_env_v1', 'admin_upsert_fare_rule']);
    final saved = calls['admin_upsert_fare_rule']!;
    expect(saved['p_price_mode'], 'fixed');
    expect(saved['p_base_fare'], 1300);
    expect(saved['p_per_km'], 400);
    expect(saved['p_commission_percent'], 10);
  });

  testWidgets('cambiar el servicio no convierte la tarifa general en propia', (tester) async {
    final inherited = PricingData(
        zone: data().zone,
        services: [_service('xl', 'XL')],
        fares: fares,
        increment: 1,
        steps: const {'xl': []});
    await show(tester, AdminPricingServicesTab(data: inherited, channel: 'production', canFares: true, onChanged: () {}));
    await tester.tap(find.text('XL'));
    await tester.pumpAndSettle();
    // Reescribir el mismo número no es cambiar la tarifa.
    final box = find.byKey(const ValueKey('fare-offer'));
    await tester.enterText(find.descendant(of: box, matching: find.byType(TextField)).first, '100.0');
    await tester.tap(find.text('Solo ofertas'));
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(calls.containsKey('admin_upsert_fare_rule'), isFalse);
    expect(calls['admin_set_zone_service_price_mode_env_v1']!['p_price_mode'], 'offer');
  });

  testWidgets('cambiar solo el modo de precio guarda el servicio completo', (tester) async {
    final row = {..._service('motorcycle', 'Moto Express'), 'allow_fixed_price': false};
    await show(
        tester,
        AdminPricingServicesTab(
            data: PricingData(zone: data().zone, services: [row], fares: fares, increment: 1, steps: const {}),
            channel: 'production',
            canFares: true,
            onChanged: () {}));
    await tester.tap(find.text('Moto Express'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Solo precio fijo'));
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(calls['admin_upsert_service']!['p_allow_fixed_price'], isFalse);
    expect(calls['admin_set_zone_service_env_v1']!['p_allow_fixed_price'], isFalse);
    expect(calls['admin_set_zone_service_price_mode_env_v1']!['p_price_mode'], 'fixed');
    expect(calls.containsKey('admin_upsert_fare_rule'), isFalse);
  });

  final tiers = <Json>[
    {'up_to_km': 3, 'fare': 3000},
    {'up_to_km': 5, 'fare': 3500},
    {'up_to_km': 7, 'fare': 4000},
    {'up_to_km': 8, 'fare': 4500},
  ];
  PricingData parcels({bool on = false, List<Json> steps = const [], List<String> order = const ['delivery'], String channel = 'production'}) =>
      PricingData(
        zone: {
          'id': 'iq', 'name': 'Iquique', 'currency_code': 'CLP',
          'passenger_landing_order': order, 'passenger_landing_order_preview': order,
        },
        services: [_service('parcel', 'Envíos', mode: 'fixed', on: on), _service('delivery', 'Delivery', on: on)],
        fares: [_fare('zone_service', 'parcel', 1000, 200, 1200, mode: 'fixed')],
        increment: 1,
        channel: channel,
        steps: {'parcel': steps, 'delivery': const []},
      );

  testWidgets('con escalones solo se ven los escalones y la comisión', (tester) async {
    await show(tester,
        AdminPricingServicesTab(data: parcels(steps: tiers), channel: 'production', canFares: true, onChanged: () {}),
        width: 390);
    await tester.tap(find.text('Envíos'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Mandan los escalones'), findsOneWidget);
    expect(find.text('Hasta 7 km: CLP 4.000'), findsOneWidget);
    expect(find.text('Más de 8 km: suma CLP 500 por cada km que empieza'), findsOneWidget);
    for (final hidden in ['Base', 'Por km', 'Mínimo', 'Más opciones']) {
      expect(find.text(hidden), findsNothing);
    }
    expect(find.text('Comisión de Express · %'), findsOneWidget);
    expect(find.textContaining('5 km = CLP 3.500', findRichText: true), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('guardar escalones avisa dentro de la ventana y cabe en el teléfono', (tester) async {
    savedSteps = tiers;
    var refreshed = 0;
    await show(tester,
        AdminPricingServicesTab(data: parcels(), channel: 'production', canFares: true, onChanged: () => refreshed++),
        width: 390);
    await tester.tap(find.text('Envíos'));
    await tester.pumpAndSettle();
    expect(find.text('Base'), findsOneWidget);
    await tester.tap(find.text('Precio por tramos de distancia'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getRect(find.text('Guardar escalones')).right, lessThan(390 - 14));
    await tester.tap(find.text('Guardar escalones'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ya cobra por escalones'), findsOneWidget);
    expect(calls['admin_distance_fare_steps_replace']!['p_steps'], tiers);
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Mandan los escalones'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(refreshed, 1);
  });

  for (final channel in ['production', 'preview']) {
    testWidgets('el interruptor de Envíos enciende sus dos filas y la portada: $channel', (tester) async {
      await show(
          tester,
          AdminPricingServicesTab(
              data: parcels(order: const ['ride'], channel: channel), channel: channel, canFares: true, onChanged: () {}),
          width: 390);
      await tester.tap(find.text('Envíos'));
      await tester.pumpAndSettle();
      expect(find.text('Nadie lo ve en Iquique.'), findsOneWidget);
      await tester.tap(find.text('Envíos encendido'));
      await tester.pumpAndSettle();
      expect(find.text('Toca Guardar para encenderlo en Iquique.'), findsOneWidget);
      expect(log.where((c) => c.$1 == 'admin_set_zone_service_env_v1'), isEmpty);
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      final last = {
        for (final (name, p) in log)
          if (name == 'admin_set_zone_service_env_v1') '${p['p_service_key']}': p,
      };
      expect(last.keys.toSet(), {'parcel', 'delivery'});
      for (final p in last.values) {
        expect([p['p_channel'], p['p_enabled'], p['p_passenger_visible'], p['p_driver_visible']],
            [channel, true, true, true]);
      }
      expect(calls['admin_update_zone_landing_order_env_v1'],
          {'p_zone_id': 'iq', 'p_channel': channel, 'p_order': ['ride', 'delivery']});
    });
  }

  testWidgets('apagar Envíos funciona aunque sea el único servicio', (tester) async {
    await show(tester,
        AdminPricingServicesTab(data: parcels(on: true), channel: 'production', canFares: true, onChanged: () {}));
    await tester.tap(find.text('Envíos'));
    await tester.pumpAndSettle();
    expect(find.text('Se puede pedir en Iquique.'), findsOneWidget);
    await tester.tap(find.text('Envíos encendido'));
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    final last = {
      for (final (name, p) in log)
        if (name == 'admin_set_zone_service_env_v1') '${p['p_service_key']}': p['p_passenger_visible'],
    };
    expect(last, {'parcel': false, 'delivery': false});
    expect(calls.containsKey('admin_update_zone_landing_order_env_v1'), isFalse);
  });

  test('con una sola fila de Envíos activa el panel no dice Activo', () {
    final d = parcels(on: true);
    expect(d.stateOf(d.services.first), 'Activo');
    final half = PricingData(zone: d.zone, services: [d.services.first, _service('delivery', 'Delivery', on: false)]);
    expect(half.stateOf(half.services.first), 'Apagado');
  });

  test('un tramo incompleto no da precio y Prueba solo se iguala si redondea igual', () {
    expect(
        fareAmount(null, [
          {'up_to_km': null, 'fare': 10},
        ], 3, 1),
        isNull);
    expect(
        fareAmount(null, [
          {'up_to_km': 3, 'fare': null},
        ], 3, 1),
        isNull);
  });

  testWidgets('Prueba lee y guarda sus propios precios', (tester) async {
    await loadPricing(channel: 'preview', countryCode: 'CL', zoneId: 'iq', canFares: true);
    final data = PricingData(
        zone: const {'id': 'iq', 'name': 'Iquique', 'currency_code': 'CLP'},
        services: [_service('motorcycle', 'Moto Express')],
        channel: 'preview');
    await show(tester, AdminPricingChargesTab(data: data));
    await show(tester, AdminPricingPlacesTab(data: data, rules: AdminRulesController(), canEditRules: false));
    await show(tester, const AdminPricingDemandTab(zoneId: 'iq', channel: 'preview', showSummary: true));
    for (final name in [
      'admin_zone_cancellation_fee_get',
      'admin_fare_rounding_get',
      'admin_special_fare_list',
      'admin_fare_time_rules_list',
      'admin_dynamic_pricing_qa_state_scoped',
      'admin_demand_summary_v1',
    ]) {
      expect(calls[name]?['p_channel'], 'preview', reason: name);
    }
  });

  for (final (name, broken) in [('sin ajustes', <String, dynamic>{}), ('con ajustes incompletos', {'enabled': true})]) {
    testWidgets('Demanda $name: avisa, deja reintentar y no deja guardar', (tester) async {
      demandSettings = broken.isEmpty ? null : broken;
      addTearDown(() => demandSettings = _settings);
      await show(tester, const AdminPricingDemandTab(zoneId: 'iq'));
      expect(find.text('Cambiar'), findsNothing);
      expect(find.byType(Switch), findsNothing);
      demandSettings = _settings;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('Cambiar'), findsOneWidget);
    });
  }

  testWidgets('Demanda: la respuesta tardía de otra ciudad se descarta', (tester) async {
    final slow = Completer<void>();
    hold = (params) => params['p_zone_id'] == 'iq' ? slow.future : null;
    addTearDown(() => hold = null);
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<void> pump(String zone) => tester.pumpWidget(
        MaterialApp(home: Scaffold(body: AdminPricingDemandTab(zoneId: zone, showSummary: true))));
    await pump('iq');
    await pump('tr');
    await tester.pumpAndSettle();
    expect(find.text('999'), findsNothing);
    slow.complete();
    await tester.pumpAndSettle();
    expect(find.text('999'), findsNothing);
    expect(find.text('412'), findsOneWidget);
    expect(find.text('7 min'), findsNothing);
  });

  for (final typed in ['-20', '20']) {
    testWidgets('Demanda: la baja se acepta escrita como $typed', (tester) async {
      await show(tester, const AdminPricingDemandTab(zoneId: 'iq'));
      await tester.tap(find.text('Cambiar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('demand-low_multiplier')), typed);
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(calls['admin_update_dynamic_pricing_settings']!['p_low_multiplier'], .8);
    });
  }

  testWidgets('Demanda: fuera de lo que admite el servidor no se guarda', (tester) async {
    await show(tester, const AdminPricingDemandTab(zoneId: 'iq'));
    await tester.tap(find.text('Cambiar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('demand-low_multiplier')), '-60');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('va de 0 a 50'), findsOneWidget);
    expect(calls.containsKey('admin_update_dynamic_pricing_settings'), isFalse);
  });

  testWidgets('Lluvia: solo cerca de Trinidad, con Prueba y Producción', (tester) async {
    Future<void> open(String name, double lat, double lng) async {
      final rules = AdminRulesController();
      addTearDown(rules.dispose);
      tester.view.physicalSize = const Size(1200, 2600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: AdminPricingPlacesTab(
                  key: ValueKey(name),
                  data: PricingData(
                      zone: {'id': name, 'name': name, 'center_latitude': lat, 'center_longitude': lng},
                      services: const []),
                  rules: rules,
                  canEditRules: true))));
      // El estado del clima sigue cargando (usa una función del servidor): no se espera a que termine.
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await open('Beni', -14.83, -64.9);
    expect(find.text('Por ahora solo mide el clima de Trinidad.'), findsOneWidget);
    expect(find.text('Prueba'), findsWidgets);
    expect(find.text('Producción'), findsWidgets);
    await open('Iquique', -20.23, -70.135);
    expect(find.textContaining('clima de Trinidad'), findsNothing);
  });

  testWidgets('Demanda: muestra lo real y guarda sin cambiar lo demás', (tester) async {
    await show(tester, const AdminPricingDemandTab(zoneId: 'iq'));
    for (final text in ['+10 %', '+20 %', '+35 %', '+50 %', '750 m', '5 min']) {
      expect(find.text(text), findsOneWidget);
    }
    expect(find.textContaining('Simulación'), findsNothing);
    await tester.tap(find.text('Cambiar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    final saved = calls['admin_update_dynamic_pricing_settings']!;
    expect(saved['p_channel'], 'production');
    expect(saved['p_elevated_multiplier'], 1.1);
    expect(saved['p_low_multiplier'], .9);
    expect(saved['p_max_multiplier'], 1.5);
    expect(saved['p_min_requests'], 3);
  });

  testWidgets('Demanda: el conteo de 30 días es el del servidor, también en cero', (tester) async {
    await show(tester, const AdminPricingDemandTab(zoneId: 'iq', showSummary: true));
    expect(calls['admin_demand_summary_v1'], {'p_channel': 'production', 'p_zone_id': 'iq', 'p_days': 30});
    for (final text in ['Qué pasó en 30 días', '412', '404', '0', '8']) {
      expect(find.text(text), findsOneWidget);
    }
  });

  testWidgets('Demanda: si el conteo falla se avisa y se puede reintentar', (tester) async {
    summaryFails = true;
    await show(tester, const AdminPricingDemandTab(zoneId: 'iq', showSummary: true));
    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.text('Pedidos'), findsNothing);
    summaryFails = false;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text('412'), findsOneWidget);
  });

  testWidgets('Demanda: sin ser administrador central no se consulta el conteo', (tester) async {
    await show(tester, const AdminPricingDemandTab(zoneId: 'iq'));
    expect(calls.containsKey('admin_demand_summary_v1'), isFalse);
    expect(find.text('Qué pasó en 30 días'), findsNothing);
  });

  testWidgets('Reglas de viajes cabe en el teléfono', (tester) async {
    await show(
        tester,
        const AdminPricingTripRulesTab(channel: 'production', zoneId: 'iq', canEdit: true, canEditRules: true),
        width: 390);
    expect(find.text('Buscar conductor'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
