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
  'coverage_mode': 'radius', 'radius_km': 18, 'driver_registration_enabled': true, 'country_active': true,
  'passenger_landing_order': ['ride', 'delivery'],
};

void main() {
  final calls = <String, List<Map<String, dynamic>>>{};

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(url: 'https://ciudades.example', anonKey: 'test', httpClient: MockClient((request) async {
      final name = request.url.pathSegments.last;
      final sent = request.body.isEmpty ? null : jsonDecode(request.body);
      final params = Map<String, dynamic>.from(sent is Map ? sent : const {});
      (calls[name] ??= []).add(params);
      final body = switch (name) {
        'admin_country_list' => [
            {'country_code': 'CL', 'name': 'Chile', 'active': true},
            {'country_code': 'BO', 'name': 'Bolivia', 'active': true},
          ],
        'admin_zone_list_for_country' => params['p_country_code'] == 'CL'
            ? [_zone]
            : [
                {..._zone, 'id': 'tr', 'name': 'Trinidad', 'country': 'Bolivia', 'currency_code': 'BOB'},
              ],
        'admin_security_zone_list' => [
            {'id': 's1', 'zone_id': 'iq', 'name': 'Sector nocturno', 'zone_type': 'caution', 'severity': 3, 'active': true},
          ],
        'admin_zone_service_list_env_v1' => [
            {'service_key': 'motorcycle', 'enabled': true, 'passenger_visible': true},
          ],
        'admin_zone_market_modules_v1' => [
            {'module_key': 'restaurants', 'state': 'coming_soon'},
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
  setUp(calls.clear);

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
      expect(find.text('Trinidad'), findsOneWidget);
      expect(find.text('Viajes'), findsNWidgets(2));
      expect(find.text('Restaurante · muy pronto'), findsNWidgets(2));
      expect(find.textContaining('Súper'), findsNothing);
      expect(find.text('Envíos'), findsNothing);
      expect(find.text('Efectivo'), findsNWidgets(2));
      expect(find.text('Chile y Bolivia'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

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
}
