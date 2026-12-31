import 'dart:convert';

import 'package:adminexpress/admin_alerts_integrity.dart';
import 'package:adminexpress/admin_control_sections.dart';
import 'package:adminexpress/admin_driver_tutorials.dart';
import 'package:adminexpress/admin_operator_permissions.dart';
import 'package:adminexpress/admin_pricing_demand.dart';
import 'package:adminexpress/admin_promo_access.dart';
import 'package:adminexpress/admin_reports_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

OperatorPermission _p(String key) =>
    OperatorPermission(key: key, moduleKey: key.split('.').first, group: key, label: key);

void main() {
  final calls = <String>[];

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(url: 'https://operador.example', anonKey: 'test', httpClient: MockClient((request) async {
      final name = request.url.pathSegments.last;
      calls.add(name);
      final body = switch (name) {
        'admin_dynamic_pricing_qa_state_scoped' => {
            'settings': {
              'enabled': true, 'min_requests': 3, 'radius_km': 1, 'window_minutes': 5, 'elevated_ratio': 1.2,
              'high_ratio': 2, 'critical_ratio': 3, 'elevated_multiplier': 1.1, 'high_multiplier': 1.2,
              'critical_multiplier': 1.35, 'max_multiplier': 1.5, 'low_min_drivers': 2, 'low_ratio': .5, 'low_multiplier': .9,
            },
          },
        'admin_demand_summary_v1' => {'total': 7, 'normal': 5, 'raised': 1, 'lowered': 1},
        'admin_driver_tutorials_v1' => {
            'tutorials': [
              {'id': 'v', 'title': 'Primer viaje', 'published': true, 'required': false, 'sort_order': 0},
            ],
          },
        'admin_driver_integrity_list' => [
            {'driver_id': 'c', 'driver_name': 'Ana', 'cycle': 3, 'warnings': 3, 'suspended': false},
          ],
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

  test('las filas nuevas y sus dependencias', () {
    final catalog = [
      for (final key in [
        'trips.view', 'drivers.view', 'manual_dispatch.view', 'manual_dispatch.create', 'driver_priority.view',
        'driver_priority.edit', 'dynamic_pricing.view', 'dynamic_pricing.edit', 'reports.view', 'reports.export',
        'integrity.view', 'integrity.review', 'tutorials.view', 'tutorials.edit',
      ])
        _p(key),
    ];
    final rows = {for (final r in operatorRows(catalog)) r.id: r};
    expect(rows['dynamic_pricing']!.viewOnly, isTrue);
    expect(rows['dynamic_pricing']!.keys, {'dynamic_pricing.view'});
    expect(rows['driver_priority']!.keys, {'driver_priority.view'});
    expect(rows['reports']!.keys, {'reports.view', 'reports.export'});
    expect(operatorPermissionsToggled({}, 'manual_dispatch.create', true),
        {'manual_dispatch.create', 'manual_dispatch.view', 'trips.view'});
    expect(operatorPermissionsToggled({'trips.view', 'manual_dispatch.view', 'manual_dispatch.create'}, 'trips.view', false),
        {'manual_dispatch.view'});
    expect(operatorPermissionsToggled({}, 'driver_priority.view', true), {'driver_priority.view', 'drivers.view'});
    expect(operatorPermissionsToggled({'driver_priority.view', 'drivers.view'}, 'drivers.view', false), isEmpty);
    expect(AdminPromoAccess.forOperator({'driver_priority.view'}.contains).priority, isFalse);
    expect(AdminPromoAccess.forOperator({'driver_priority.view', 'drivers.view'}.contains).priority, isTrue);
  });

  testWidgets('Reportes: sin «Exportar» no sale el botón, y no pide el total de las ciudades', (tester) async {
    for (final canExport in [false, true]) {
      calls.clear();
      await show(tester, AdminReportsPage(
        key: ValueKey(canExport),
        channel: 'production', zoneId: 'iq', canExport: canExport,
        cities: () async => [{'id': 'iq', 'name': 'Iquique', 'country_code': 'CL'}],
        rpc: (name, params) async {
          calls.add(name);
          return {'total': 1, 'completed': 1, 'cancelled': 0, 'by_day': [], 'by_service': [], 'why': []};
        },
      ));
      expect(find.text('Exportar'), canExport ? findsOneWidget : findsNothing);
      expect(calls, ['admin_report_detail_v1']);
    }
  });

  testWidgets('Demanda: el operador mira, no cambia', (tester) async {
    await show(tester, const AdminPricingDemandTab(zoneId: 'iq', showSummary: true, readOnly: true));
    expect(find.text('Cambiar'), findsNothing);
    expect(find.bySemanticsLabel('Precio por demanda'), findsNothing);
    expect(find.text('Qué pasó en 30 días'), findsOneWidget);
    expect(find.textContaining('lo cambia el administrador principal'), findsOneWidget);
  });

  testWidgets('Tutoriales con «Ver»: sin subir ni acciones', (tester) async {
    await show(tester, const SingleChildScrollView(child: AdminDriverTutorialsPage(channel: 'production', zoneId: 'iq', canEdit: false)));
    expect(find.text('Primer viaje'), findsOneWidget);
    expect(find.byKey(const ValueKey('tutorial-new')), findsNothing);
    expect(find.byIcon(Icons.edit_outlined), findsNothing);
    expect(find.byType(PopupMenuButton<int>), findsNothing);
  });

  testWidgets('Redes del operador: solo su ciudad', (tester) async {
    await show(tester, SingleChildScrollView(
      child: AdminSocialLinksSettingsCard(
        canEdit: true, zoneId: 'iq', zoneOnly: true,
        loader: (_) async => {'zone_id': 'iq', 'zone_name': 'Iquique', 'country_code': 'CL', 'country_name': 'Chile', 'links': []},
      ),
    ));
    expect(find.text('General'), findsNothing);
    expect(find.text('Todo Chile'), findsNothing);
    expect(find.byKey(const ValueKey('social-passenger:tiktok')), findsOneWidget);
  });

  testWidgets('Sancionados sin «Suspender conductores»: no se ofrece inhabilitar', (tester) async {
    for (final canDisable in [false, true]) {
      await show(tester, AdminSanctionedTab(
          key: ValueKey(canDisable), channel: 'production', zoneId: 'iq', revision: 0, canDisable: canDisable));
      expect(find.text('Inhabilitar'), canDisable ? findsOneWidget : findsNothing);
    }
  });
}
