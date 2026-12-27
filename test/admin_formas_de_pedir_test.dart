import 'dart:convert';

import 'package:adminexpress/admin_alerts_emergencies.dart';
import 'package:adminexpress/admin_control_sections.dart';
import 'package:adminexpress/admin_detail_dialogs.dart';
import 'package:adminexpress/admin_pricing_rules.dart';
import 'package:adminexpress/admin_services_board.dart';
import 'package:adminexpress/admin_services_dialogs.dart';
import 'package:adminexpress/admin_services_model.dart';
import 'package:adminexpress/admin_trip_ranking_export.dart';
import 'package:adminexpress/core/admin_friendly_labels.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _id = '00000000-0000-4000-8000-000000000011';

/// Fila de `admin_service_rows_v1`: no trae la forma de pedir.
Map<String, dynamic> _ride({bool agreed = false, num? total, String state = 'busca', List<String> can = const []}) => {
      'id': _id, 'ref': 'FP12AB', 'kind': 'ride', 'service': 'viaje', 'state': state,
      'customer_name': 'Luisa Paredes', 'origin': 'Tarapacá 455',
      'destination': agreed ? null : 'La Tirana 3100',
      'total': total, 'currency': 'CLP', 'payment_method': 'cash', 'payment_status': 'pending',
      'created_at': '2026-12-26T15:00:00Z', 'can': can, 'log': <Object>[],
    };

Map<String, dynamic> _request(String mode) => {
      'id': _id, 'status': 'searching', 'pricing_mode': mode, 'proposed_fare': null,
      'pickup_address': 'Tarapacá 455', 'destination_address': mode == 'agreed' ? null : 'La Tirana 3100',
      'payment_method': 'cash', 'currency': 'CLP', 'category': 'motorcycle', 'zone_id': 'iq',
      'passenger_name': 'Luisa Paredes',
    };

Map<String, dynamic> _row = {};
List<Map<String, dynamic>> _requests = [];
final _calls = <(String, Map<String, dynamic>)>[];

List<Map<String, dynamic>> _sent(String name) => [for (final c in _calls) if (c.$1 == name) c.$2];

/// Nada en pantalla puede decir «null» ni mostrar un precio en cero.
void _clean(WidgetTester tester) {
  expect(tester.takeException(), isNull);
  expect(find.textContaining('null'), findsNothing);
  expect(find.textContaining(RegExp(r'(\$|CLP) 0\b')), findsNothing);
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(url: 'https://formas.example', anonKey: 'test', httpClient: MockClient((request) async {
      final name = request.url.pathSegments.last;
      final sent = request.body.isEmpty ? null : jsonDecode(request.body);
      _calls.add((name, Map<String, dynamic>.from(sent is Map ? sent : const {})));
      final body = switch (name) {
        'admin_service_detail_v1' => _row,
        'admin_service_drivers_v1' => [
            {'id': 'd1', 'name': 'Marta Rojas', 'busy': false}
          ],
        'admin_trip_detail_v2' => {
            'request': _row,
            'trip': <String, dynamic>{},
            'passenger': {'name': 'Luisa Paredes'},
          },
        'admin_open_service_requests_v2' => {'rides': _requests, 'deliveries': <Object>[]},
        'admin_available_drivers_v2' => [
            {'id': 'd1', 'name': 'Marta Rojas', 'zone_id': 'iq', 'vehicle_types': ['motorcycle']}
          ],
        'admin_zone_list_for_country' => [
            {'id': 'iq', 'currency_code': 'CLP', 'country_code': 'CL'}
          ],
        'admin_feature_switch_scopes_v1' => {'rules': [], 'zones': [], 'log': []},
        'admin_settings_get' => <String, dynamic>{},
        _ => null,
      };
      return http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json'}, request: request);
    }));
  });
  tearDownAll(() async => Supabase.instance.dispose());
  setUp(_calls.clear);

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> show(WidgetTester tester, Widget child, {double width = 1280, double height = 1600}) async {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
    await settle(tester);
    addTearDown(() => tester.pumpWidget(const SizedBox()));
  }

  test('precio y destino nulos se dicen con palabras', () {
    final offer = _ride(), agreed = _ride(agreed: true, can: const ['assign', 'cancel']);
    expect(serviceMoney(offer), 'Sin precio todavía');
    expect(serviceMoney(_ride(state: 'canc')), 'Sin precio');
    expect(serviceMoney(_ride(total: 2800)), contains('2.800'));
    expect(serviceNeedsFare(offer), isTrue);
    expect(serviceNeedsFare(_ride(total: 2800)), isFalse);
    expect(serviceMoney(agreed), 'Precio acordado entre ellos');
    expect(serviceTo(agreed), 'Sin destino');
    expect(servicePay(agreed), isEmpty);
    expect(servicePayStatus(agreed), isEmpty);
    expect(serviceNeedsFare(agreed), isFalse);
    expect(serviceMayHavePin(_ride(agreed: true, state: 'asig')), isFalse);
    expect(serviceButtons(agreed).map((b) => b.action), ['cancel']);
    // Un pedido sin total sigue como antes.
    expect(serviceMoney({'kind': 'order', 'total': null}), '—');

    final csv = servicesCsv([offer, agreed]);
    expect(csv, contains('Sin precio todavía'));
    expect(csv, contains('Precio acordado entre ellos'));
    expect(csv, contains('Sin destino'));
    expect(csv, isNot(contains('null')));
  });

  test('las formas nuevas tienen nombre y salen en el CSV de viajes', () {
    expect(friendlyPricingMode('driver_offer'), 'Tarifa propuesta por el conductor');
    expect(friendlyPricingMode('agreed'), 'Sin destino');
    final csv = adminTripsCsv([
      {'status': 'completed', 'destination_address': null, 'final_fare': null, 'currency': 'CLP'},
    ]);
    expect(csv, contains('Sin destino'));
    expect(csv, contains('Precio acordado entre ellos'));
  });

  for (final width in [360.0, 1280.0]) {
    testWidgets('las filas sin precio ni destino caben en ${width.toInt()} px', (tester) async {
      await show(
          tester,
          Column(children: [
            for (final row in [_ride(), _ride(agreed: true)])
              ServiceRowTile(row: row, narrow: width < 700, onOpen: () {}, onAction: (_) {}),
          ]),
          width: width);
      expect(find.textContaining('Sin precio todavía'), findsOneWidget);
      expect(find.textContaining('Precio acordado entre ellos'), findsOneWidget);
      expect(find.textContaining('Sin destino'), findsOneWidget);
      _clean(tester);
    });

    testWidgets('la ficha de un viaje sin destino no muestra pago en ${width.toInt()} px', (tester) async {
      _row = _ride(agreed: true, state: 'curso');
      await show(tester, const ServiceDialog(channel: 'preview', id: _id, superAdmin: false), width: width);
      expect(find.textContaining('Precio acordado entre ellos'), findsWidgets);
      expect(find.textContaining('Sin destino'), findsWidgets);
      expect(find.text('Forma de pago'), findsNothing);
      expect(find.text('Estado del pago'), findsNothing);
      _clean(tester);
    });
  }

  testWidgets('la ficha de un viaje sin oferta aceptada dice «Sin precio todavía»', (tester) async {
    _row = _ride();
    await show(tester, const ServiceDialog(channel: 'preview', id: _id, superAdmin: false));
    expect(find.textContaining('Sin precio todavía'), findsWidgets);
    _clean(tester);
  });

  Future<void> openAssign(WidgetTester tester, Map<String, dynamic> row, double width) async {
    await show(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => runServiceAction(context, channel: 'preview', row: row, action: 'assign', superAdmin: false),
            child: const Text('Abrir'),
          ),
        ),
        width: width);
    await tester.tap(find.text('Abrir'));
    await settle(tester);
  }

  for (final width in [360.0, 1280.0]) {
    testWidgets('asignar un viaje sin precio exige la tarifa (${width.toInt()} px)', (tester) async {
      await openAssign(tester, _ride(), width);
      await tester.tap(find.text('Marta Rojas'));
      await tester.pump();
      FilledButton assign() => tester.widget(find.widgetWithText(FilledButton, 'Asignar'));
      expect(assign().onPressed, isNull);
      await tester.enterText(find.byKey(const ValueKey('assign-fare')), '0');
      await tester.pump();
      expect(assign().onPressed, isNull);
      await tester.enterText(find.byKey(const ValueKey('assign-fare')), '3.500');
      await tester.pump();
      _clean(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Asignar'));
      await settle(tester);
      final sent = _sent('admin_service_action_v1').single;
      expect(sent['p_action'], 'assign');
      expect(sent['p_driver_id'], 'd1');
      expect(sent['p_fare'], 3500);
      expect(_sent('admin_assign_ride_v2'), isEmpty);
    });
  }

  testWidgets('asignar un viaje con precio no cambia', (tester) async {
    await openAssign(tester, _ride(total: 2800), 1280);
    expect(find.byKey(const ValueKey('assign-fare')), findsNothing);
    await tester.tap(find.text('Marta Rojas'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Asignar'));
    await settle(tester);
    expect(_sent('admin_service_action_v1').single['p_action'], 'assign');
    expect(_sent('admin_service_action_v1').single.containsKey('p_fare'), isFalse);
    expect(_sent('admin_assign_ride_v2'), isEmpty);
  });

  for (final mode in ['driver_offer', 'agreed']) {
    for (final width in [390.0, 1280.0]) {
      testWidgets('el detalle del viaje $mode cabe en ${width.toInt()} px', (tester) async {
        _row = _request(mode);
        await show(
            tester,
            Builder(
              builder: (context) => TextButton(
                onPressed: () => showAdminTripDetail(context, _id, channel: 'preview'),
                child: const Text('Abrir'),
              ),
            ),
            width: width,
            height: 2400);
        await tester.tap(find.text('Abrir'));
        await settle(tester);
        final agreed = mode == 'agreed';
        expect(find.text(agreed ? 'Precio acordado entre ellos' : 'Sin precio todavía'), findsNWidgets(2));
        expect(find.text(agreed ? 'Sin destino' : 'Tarifa propuesta por el conductor'), findsWidgets);
        expect(find.text('Método solicitado'), agreed ? findsNothing : findsOneWidget);
        _clean(tester);
      });
    }

    testWidgets('el despacho manual muestra el viaje $mode', (tester) async {
      _requests = [_request(mode)];
      await show(tester, const AdminDispatchPage(), width: 1280);
      final agreed = mode == 'agreed';
      expect(find.textContaining(agreed ? 'Precio acordado entre ellos' : 'Sin precio todavía'), findsOneWidget);
      if (agreed) expect(find.textContaining('Sin destino'), findsOneWidget);
      final button = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Asignar'));
      // Sin destino solo lo acepta un conductor.
      expect(button.onPressed, agreed ? isNull : isNotNull);
      _clean(tester);
      if (agreed) return;
      await tester.tap(find.widgetWithText(FilledButton, 'Asignar'));
      await settle(tester);
      final confirm = find.descendant(of: find.byType(AlertDialog), matching: find.byType(FilledButton));
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      await tester.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)), '3500');
      await tester.pump();
      expect(tester.widget<FilledButton>(confirm).onPressed, isNotNull);
      _clean(tester);
    });
  }

  testWidgets('la emergencia de un viaje sin destino no muestra un guion', (tester) async {
    await show(
        tester,
        AdminEmergencyDetailDialog(
          canResolve: false,
          onResolve: () async => true,
          loadDetail: () async => {
            'emergency': {'id': 'e1', 'status': 'open', 'created_at': '2026-12-26T15:00:00Z'},
            'trip': {'id': _id, 'status': 'in_progress', 'pickup': 'Tarapacá 455', 'destination': null, 'final_fare': null, 'currency': 'CLP'},
          },
        ));
    expect(find.textContaining('Sin destino'), findsWidgets);
    expect(find.textContaining('Precio acordado entre ellos'), findsWidgets);
    _clean(tester);
  });

  testWidgets('el interruptor sale en Reglas de viajes con su explicación', (tester) async {
    await show(
        tester,
        const AdminPricingTripRulesTab(channel: 'production', zoneId: 'iq', canEdit: true, canEditRules: true),
        width: 390,
        height: 3200);
    expect(find.text('Formas de pedir'), findsOneWidget);
    expect(find.text('Más formas de pedir un viaje'), findsOneWidget);
    expect(find.byKey(const ValueKey('rule-ride_request_modes_enabled')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
