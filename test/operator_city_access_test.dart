import 'dart:convert';

import 'package:adminexpress/admin_cities_page.dart';
import 'package:adminexpress/admin_operator_permissions.dart';
import 'package:adminexpress/admin_pricing_places.dart';
import 'package:adminexpress/admin_pricing_page.dart';
import 'package:adminexpress/admin_pricing_services.dart';
import 'package:adminexpress/admin_rules.dart';
import 'package:adminexpress/admin_zone_access.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

AdminPricingAccess _pricing(Set<String> keys) => AdminPricingAccess.forOperator(keys.contains);
AdminCityAccess _city(Set<String> keys) => AdminCityAccess.forOperator(keys.contains);

const _service = {
  'id': 'm', 'service_key': 'motorcycle', 'name': 'Moto Express', 'vehicle_type': 'motorcycle', 'price_mode': 'both',
  'enabled': true, 'passenger_visible': true, 'driver_visible': true, 'allow_bidding': true,
  'allow_fixed_price': true, 'scheduled_enabled': true, 'coming_soon': false, 'sort_order': 1,
};

PricingData _data() => const PricingData(
      zone: {'id': 'iq', 'name': 'Iquique', 'currency_code': 'CLP', 'passenger_landing_order': ['ride']},
      services: [_service],
      increment: 1,
      steps: {'motorcycle': []},
    );

void main() {
  final calls = <String, List<Map<String, dynamic>>>{};

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(url: 'https://operador.example', anonKey: 'test', httpClient: MockClient((request) async {
      final name = request.url.pathSegments.last;
      final sent = request.body.isEmpty ? null : jsonDecode(request.body);
      (calls[name] ??= []).add(Map<String, dynamic>.from(sent is Map ? sent : const {}));
      final body = switch (name) {
        'admin_environment_allowed' => true,
        'admin_country_list' => [
            {'country_code': 'CL', 'name': 'Chile', 'active': true},
          ],
        'admin_zone_list_for_country' => [
            {
              'id': 'iq', 'name': 'Iquique', 'country': 'Chile', 'country_code': 'CL', 'currency_code': 'CLP',
              'active': true, 'coverage_mode': 'radius', 'radius_km': 10, 'center_latitude': -20.2,
              'center_longitude': -70.1, 'passenger_landing_order': ['ride'],
            },
          ],
        'admin_zone_service_list_env_v1' => [_service],
        'admin_zone_market_modules_v1' => [],
        'admin_special_fare_list' => [
            {'id': 'l', 'name': 'Aeropuerto', 'zone_type': 'airport', 'service_key': '*', 'fixed_fare': 5000},
          ],
        'admin_fare_time_rules_list' => {'rules': [], 'currency': 'CLP'},
        _ => [],
      };
      return http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json'}, request: request);
    }));
  });
  tearDownAll(() async => Supabase.instance.dispose());
  setUp(calls.clear);

  Future<void> show(WidgetTester tester, Widget page) async {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: page)));
    await tester.pumpAndSettle();
  }

  Widget services(AdminPricingAccess access) => AdminPricingServicesTab(
      data: _data(), channel: 'production', canFares: true, onChanged: () {}, access: access);

  test('«Ver» no abre ningún cambio; cada permiso, solo lo suyo', () {
    final view = _pricing({'services.view', 'fares.view'});
    expect([view.operator, view.editServices, view.editFares, view.seeDrivers], [true, false, false, false]);
    final city = _city({'zones.view', 'partners.view'});
    expect([city.editCity, city.viewPartners, city.editPartners, city.partnerMoney], [false, true, false, false]);
    expect(_city({'partners.edit'}).partnerMoney, isFalse);
    const full = AdminCityAccess.full;
    expect([full.operator, full.editCity, full.viewPartners, full.editPartners, full.partnerMoney],
        [false, true, true, true, true]);
  });

  test('comisión y pagos extra piden «fares.money» además de «fares.edit»', () {
    expect(_pricing({'fares.view', 'fares.edit'}).editPay, isFalse);
    expect(_pricing({'fares.view', 'fares.money'}).editPay, isFalse);
    expect(_pricing({'fares.view', 'fares.edit', 'fares.money'}).editPay, isTrue);
    expect(AdminPricingAccess.full.editPay, isTrue);
    expect(operatorPermissionsToggled(const {}, 'fares.money', true), {'fares.money', 'fares.edit', 'fares.view'});
    expect(operatorPermissionsToggled(const {'fares.view', 'fares.edit', 'fares.money'}, 'fares.edit', false),
        {'fares.view'});
  });

  test('las filas nuevas y los aliados, que se abren desde «Ciudades»', () {
    OperatorPermission p(String key) =>
        OperatorPermission(key: key, moduleKey: key.split('.').first, group: key, label: key);
    final catalog = [for (final k in ['services.view', 'zones.view', 'zones.edit', 'partners.view', 'partners.money']) p(k)];
    final rows = operatorRows(catalog);
    expect(rows.map((r) => r.name), ['Servicios', 'Ciudades y aliados']);
    expect(operatorPermissionsToggled(const {}, 'partners.money', true),
        {'partners.money', 'partners.view', 'zones.view'});
    expect(operatorPermissionsToggled(const {'zones.view', 'partners.view'}, 'zones.view', false), isEmpty);
  });

  test('las pestañas del operador salen con «Precios» y con «Servicios»', () {
    List<String> tabs(Set<int> sections) =>
        pricingTabs(role: 'operator', allowed: sections.contains).keys.toList();
    expect(tabs({16}), ['services']);
    expect(tabs({8}), ['fares', 'places', 'extras', 'modes', 'charges']);
  });

  testWidgets('solo «Ver»: precios a la vista y ningún botón de cambiar', (tester) async {
    await show(tester, services(_pricing({'services.view', 'fares.view'})));
    expect(find.text('Moto Express'), findsOneWidget);
    expect(find.byType(PopupMenuButton<int>), findsNothing);
    expect(find.byIcon(Icons.more_vert_rounded), findsNothing);
    expect(find.text('Tarifas de respaldo'), findsNothing);
    await tester.tap(find.text('Moto Express'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('con «Servicios» no toca el catálogo ni el precio', (tester) async {
    await show(tester, services(_pricing({'services.view', 'services.edit'})));
    await tester.tap(find.text('Moto Express'));
    await tester.pumpAndSettle();
    expect(find.text('Quién lo ve'), findsOneWidget);
    expect(find.text('Precio'), findsNothing);
    expect(find.text('Nombre y vehículo'), findsNothing);
    expect(find.text('Permitir ofertas'), findsNothing);
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(calls.keys, ['admin_set_zone_service_env_v1']);
  });

  testWidgets('con «Precios» cambia el precio, no el catálogo ni el servicio', (tester) async {
    await show(tester, services(_pricing({'services.view', 'fares.view', 'fares.edit'})));
    await tester.tap(find.text('Moto Express'));
    await tester.pumpAndSettle();
    expect(find.text('Quién lo ve'), findsNothing);
    final box = find.byKey(const ValueKey('fare-offer'));
    await tester.enterText(find.descendant(of: box, matching: find.byType(TextField)).first, '1300');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(calls.keys, ['admin_upsert_fare_rule']);
    expect(calls['admin_upsert_fare_rule']!.single['p_scope_type'], 'zone_service');
  });

  testWidgets('lugares y horarios con «Ver»: sin agregar, editar ni lluvia', (tester) async {
    final rules = AdminRulesController();
    addTearDown(rules.dispose);
    await show(
        tester,
        AdminPricingPlacesTab(
            data: _data(), rules: rules, canEditRules: false, access: _pricing({'fares.view'})));
    expect(find.text('Aeropuerto'), findsOneWidget);
    expect(find.text('Agregar lugar'), findsNothing);
    expect(find.text('Agregar horario'), findsNothing);
    expect(find.byIcon(Icons.edit_outlined), findsNothing);
  });

  testWidgets('Ciudades: el operador no crea, no ve riesgo, países ni pagos', (tester) async {
    await show(tester, AdminCitiesPage(countryCode: 'CL', zoneId: 'iq', access: _city({'zones.view'})));
    expect(find.text('Iquique'), findsOneWidget);
    for (final text in ['Nueva ciudad', 'Zonas de riesgo', 'Países', 'Editar ciudad', 'Servicios y barra']) {
      expect(find.text(text), findsNothing, reason: text);
    }
    expect(find.byIcon(Icons.more_vert_rounded), findsNothing);
    expect(calls.containsKey('admin_security_zone_list'), isFalse);
  });

  testWidgets('Ciudades: con «cambiar» guarda solo servicios, portada y barra', (tester) async {
    await show(tester,
        AdminCitiesPage(countryCode: 'CL', zoneId: 'iq', access: _city({'zones.view', 'zones.edit'})));
    await tester.tap(find.text('Servicios y barra'));
    await tester.pumpAndSettle();
    for (final text in [
      'Zona activa',
      'Administrar países',
      'Moneda',
      'Registro de conductores en esta zona',
      'Restaurante y Supermercado (Producción)',
    ]) {
      expect(find.text(text), findsNothing, reason: text);
    }
    expect(find.byType(DropdownButtonFormField<String>), findsNothing);
    await tester.tap(find.text('Guardar servicios'));
    await tester.pumpAndSettle();
    for (final rpc in [
      'admin_zone_coverage_save',
      'admin_update_zone_landing',
      'admin_open_zone_market_v1',
      'admin_set_zone_market_module_v1',
      'admin_marketplace_update_settings',
    ]) {
      expect(calls.containsKey(rpc), isFalse, reason: rpc);
    }
    expect(calls['admin_update_zone_landing_order_env_v1']!.single['p_channel'], 'production');
    expect(tester.takeException(), isNull);
  });
}
