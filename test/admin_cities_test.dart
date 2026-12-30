import 'dart:convert';

import 'package:adminexpress/admin_cities_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:adminexpress/core/admin_controls.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _zone = {
  'id': 'iq', 'name': 'Iquique', 'country': 'Chile', 'country_code': 'CL', 'currency_code': 'CLP', 'active': true,
  'coverage_mode': 'radius', 'radius_km': 18, 'center_latitude': -20.23, 'center_longitude': -70.13, 'driver_registration_enabled': true, 'country_active': true,
  'passenger_landing_order': ['ride', 'delivery'],
};

void main() {
  final calls = <String, List<Map<String, dynamic>>>{};
  var restaurants = 'coming_soon';
  // Respuesta de admin_zone_market_open_v1; null = la base aún no la tiene.
  Map<String, dynamic>? marketOpen;
  String? openError;
  var trinidadOpen = true;
  var landing = ['ride', 'delivery'];

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(url: 'https://ciudades.example', anonKey: 'test', httpClient: MockClient((request) async {
      final name = request.url.pathSegments.last;
      final sent = request.body.isEmpty ? null : jsonDecode(request.body);
      final params = Map<String, dynamic>.from(sent is Map ? sent : const {});
      (calls[name] ??= []).add(params);
      if (name == 'admin_open_zone_market_v1' && openError != null) {
        return http.Response(jsonEncode({'message': openError, 'code': 'P0001'}), 400,
            headers: {'content-type': 'application/json'}, request: request);
      }
      final body = switch (name) {
        'admin_zone_market_open_v1' => marketOpen ?? [],
        'admin_environment_allowed' => true,
        'admin_country_list' => [
            {'country_code': 'CL', 'name': 'Chile', 'active': true, 'zones_active': 1},
            {'country_code': 'BO', 'name': 'Bolivia', 'active': true, 'zones_active': trinidadOpen ? 1 : 0},
          ],
        'admin_zone_list_for_country' => params['p_country_code'] == 'CL'
            ? [
                {..._zone, 'passenger_landing_order': landing},
              ]
            : [
                {..._zone, 'id': 'tr', 'name': 'Trinidad', 'country': 'Bolivia', 'country_code': 'BO', 'currency_code': 'BOB', 'active': trinidadOpen},
              ],
        'admin_security_zone_list' => [
            {'id': 's1', 'zone_id': 'iq', 'name': 'Sector nocturno', 'zone_type': 'caution', 'severity': 3, 'active': true},
          ],
        'admin_zone_service_list_env_v1' => [
            {'service_key': 'motorcycle', 'enabled': true, 'passenger_visible': true},
          ],
        'admin_zone_market_modules_v1' => [
            {'module_key': 'restaurants', 'state': restaurants},
            {'module_key': 'markets', 'state': 'hidden'},
          ],
        'admin_payment_method_catalog_list' => [
            {'provider_key': 'cash', 'display_name': 'Efectivo'},
          ],
        'admin_zone_payment_methods' => [
            {'provider_key': 'cash', 'enabled': true},
          ],
        _ => [],
      };
      return http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json'}, request: request);
    }));
  });
  tearDownAll(() async => Supabase.instance.dispose());
  setUp(() {
    calls.clear();
    restaurants = 'coming_soon';
    marketOpen = null;
    openError = null;
    trinidadOpen = true;
    landing = ['ride', 'delivery'];
  });

  Future<void> show(WidgetTester tester, {bool all = true, double width = 1200}) async {
    tester.view.physicalSize = Size(width, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: AdminCitiesPage(countryCode: 'CL', zoneId: 'iq', allCities: all))));
    await tester.pumpAndSettle();
  }

  for (final width in [1200.0, 390.0]) {
    testWidgets('las ciudades muestran solo lo activo, ancho $width', (tester) async {
      await show(tester, width: width);
      expect(find.text('Iquique'), findsOneWidget);
      expect(find.text('Trinidad'), findsNothing);
      expect(find.text('Viajes'), findsOneWidget);
      expect(find.text('Restaurante · muy pronto'), findsOneWidget);
      expect(find.textContaining('Súper'), findsNothing);
      expect(find.text('Envíos'), findsNothing);
      expect(find.text('Efectivo'), findsOneWidget);
      expect(find.text('Chile'), findsOneWidget);
      expect(find.textContaining('Bolivia'), findsNothing);
      await tester.tap(find.text('Países'));
      await tester.pumpAndSettle();
      expect(find.text('Países de operación'), findsOneWidget);
      expect(find.text('Bolivia'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('lo que no está en el inicio de la app no sale como activo', (tester) async {
    landing = ['delivery'];
    await show(tester);
    expect(find.text('Iquique'), findsOneWidget);
    expect(find.text('Viajes'), findsNothing);
  });

  testWidgets('quien no es administrador central solo ve la ciudad elegida', (tester) async {
    await show(tester, all: false);
    expect(find.text('Iquique'), findsOneWidget);
    expect(find.text('Trinidad'), findsNothing);
    expect(calls['admin_zone_list_for_country']!.map((c) => c['p_country_code']), ['CL']);
  });

  testWidgets('apagar una zona de riesgo conserva sus datos', (tester) async {
    await show(tester);
    await tester.tap(find.text('Zonas de riesgo'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(AdminSwitch));
    await tester.pumpAndSettle();
    final saved = calls['admin_upsert_security_zone']!.single;
    expect(saved['p_id'], 's1');
    expect(saved['p_active'], isFalse);
    expect(saved['p_name'], 'Sector nocturno');
    expect(saved['p_severity'], 3);
  });

  for (final open in [false, true]) {
    testWidgets(open ? 'elegir Activo abre Market y avisa que no hay locales' : 'guardar sin tocar no abre pedidos cerrados',
        (tester) async {
      restaurants = 'active';
      await show(tester);
      await tester.tap(find.text('Editar ciudad').first);
      await tester.pumpAndSettle();
      expect(find.textContaining('Express Market'), findsNothing);
      expect(find.text('Restaurante y Supermercado (Producción)'), findsOneWidget);
      expect(find.text('Activo: recibe pedidos. Muy pronto: se ve en la app, pero no se abre. Oculto: no se ve.'),
          findsOneWidget);
      final selector = find.byType(DropdownButtonFormField<String>).first;
      expect(find.descendant(of: selector, matching: find.text('Oculto')), findsWidgets);
      expect(find.textContaining('Todavía no hay locales'), findsNothing);
      if (open) {
        await tester.ensureVisible(selector);
        await tester.tap(selector);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Activo').last);
        await tester.pumpAndSettle();
        expect(find.textContaining('Todavía no hay locales'), findsOneWidget);
      }
      await tester.tap(find.text('Guardar zona y cobertura'));
      await tester.pumpAndSettle();
      final order = calls['admin_update_zone_landing']!.single['p_order'];
      expect(order, open ? ['ride', 'market'] : ['ride']);
      expect(calls['admin_marketplace_update_settings']?.length ?? 0, open ? 1 : 0);
      // Restaurante ya estaba guardado como activo: no hace falta escribirlo.
      expect(calls['admin_set_zone_market_module_v1'], isNull);
      expect(tester.takeException(), isNull);
    });
  }

  for (final error in [null, 'Configura primero las tarifas de entrega de esta ciudad.']) {
    testWidgets(error == null ? 'zona apagada: Activo la abre antes de guardar' : 'sin tarifas no se guarda nada',
        (tester) async {
      restaurants = 'active';
      marketOpen = {'channel_enabled': true, 'zone_enabled': false, 'has_rates': error == null, 'visible_merchants': 0};
      openError = error;
      await show(tester);
      await tester.tap(find.text('Editar ciudad').first);
      await tester.pumpAndSettle();
      final selector = find.byType(DropdownButtonFormField<String>).first;
      expect(find.descendant(of: selector, matching: find.text('Oculto')), findsWidgets);
      await tester.ensureVisible(selector);
      await tester.tap(selector);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Activo').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar zona y cobertura'));
      await tester.pumpAndSettle();
      expect(calls['admin_open_zone_market_v1']!.single, {'p_zone_id': 'iq', 'p_channel': 'production'});
      expect(calls['admin_marketplace_update_settings'], isNull);
      if (error == null) {
        expect(calls['admin_update_zone_landing']!.single['p_order'], ['ride', 'market']);
      } else {
        expect(calls['admin_zone_coverage_save'], isNull);
        expect(calls['admin_set_zone_market_module_v1'], isNull);
        expect(calls['admin_update_zone_landing'], isNull);
        expect(find.textContaining('Configura primero las tarifas'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('editar la ciudad de otro país no le cambia el país', (tester) async {
    // Arriba está elegida Iquique. Trinidad, cerrada, no sale en el selector: se abre desde aquí.
    trinidadOpen = false;
    await show(tester);
    await tester.tap(find.text('Editar ciudad').last);
    await tester.pumpAndSettle();
    expect(find.text('Editar zona · Trinidad'), findsOneWidget);
    expect(find.text('Bolivia · BO'), findsWidgets);
    expect(find.text('Chile · CL'), findsNothing);
    await tester.tap(find.text('Guardar zona y cobertura'));
    await tester.pumpAndSettle();
    final sent = calls.values.expand((c) => c).where((c) => c.containsKey('p_country_code') && c['p_name'] != null);
    expect(sent, isNotEmpty);
    expect(sent.every((c) => c['p_country_code'] == 'BO'), isTrue);
  });
}
