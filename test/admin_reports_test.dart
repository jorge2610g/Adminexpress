import 'package:adminexpress/admin_reports_audit.dart';
import 'package:adminexpress/core/admin_zone_clock.dart';
import 'package:adminexpress/admin_reports_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _detail(String currency) => {
      'currency': currency, 'total': 10, 'completed': 6, 'cancelled': 2, 'amount': 1500, 'new_customers': 3,
      'by_day': [{'day': '2026-12-23', 'total': 10, 'completed': 6}],
      'by_service': [{'service': 'viaje', 'total': 8, 'completed': 5}],
      'why': [{'reason': 'sin_conductor', 'total': 2}],
    };

void main() {
  Future<List<(String, Map<String, dynamic>?)>> pump(WidgetTester tester, Widget Function(Future<dynamic> Function(String, Map<String, dynamic>?)) page,
      {double width = 1200}) async {
    tester.view.physicalSize = Size(width, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final calls = <(String, Map<String, dynamic>?)>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: page((name, params) async {
          calls.add((name, params));
          return switch (name) {
            'admin_report_summary_v2' => {'trips_total': 40, 'delivery_total': 3, 'emergencies': 1},
            'admin_report_detail_v1' => _detail(params!['p_zone_id'] == 'tr' ? 'BOB' : 'CLP'),
            'admin_audit_list_v2' => [
                {'admin_user_id': 'op', 'admin_name': 'Operador Demo', 'action': 'x', 'general': true, 'created_at': '2026-12-01T10:00:00Z'},
              ],
            'admin_panel_access_list' => [{'user_id': 'op', 'access_role': 'operator'}],
            _ => null,
          };
        }),
      ),
    ));
    await tester.pumpAndSettle();
    return calls;
  }

  Future<List<Map<String, dynamic>>> cities() async => [
        {'id': 'iq', 'name': 'Iquique', 'country_code': 'CL'},
        {'id': 'tr', 'name': 'Trinidad', 'country_code': 'BO'},
      ];

  for (final width in [390.0, 1200.0]) {
    testWidgets('todas las ciudades van por separado, cada una en su moneda ($width)', (tester) async {
      final calls = await pump(tester, width: width, (rpc) => AdminReportsPage(channel: 'preview', zoneId: null, cities: cities, rpc: rpc));
      expect(calls.where((c) => c.$1 == 'admin_report_detail_v1').map((c) => c.$2!['p_zone_id']), ['iq', 'tr']);
      for (final t in ['Iquique', 'Trinidad', 'CLP 1.500', 'Bs 1.500', 'En todas las ciudades', 'Emergencias']) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      expect(find.text('75 %'), findsNWidgets(2));
      expect(find.text('No hubo conductor'), findsNWidgets(2));
    });
  }

  testWidgets('una ciudad: lleva a los cancelados y puede cambiar de período', (tester) async {
    var cancelled = 0;
    final calls = await pump(tester,
        (rpc) => AdminReportsPage(channel: 'production', zoneId: 'iq', cities: cities, onCancelled: () => cancelled++, rpc: rpc));
    expect(find.text('Trinidad'), findsNothing);
    await tester.tap(find.text('Ver esos pedidos'));
    expect(cancelled, 1);
    calls.clear();
    await tester.tap(find.text('Hoy'));
    await tester.pumpAndSettle();
    expect(calls.map((c) => c.$1), ['admin_report_detail_v1']);
    expect(find.text('En todas las ciudades'), findsNothing);
  });

  testWidgets('sin ser administrador central no pide el detalle por ciudad', (tester) async {
    adminZoneCountry = 'CL';
    addTearDown(() => adminZoneCountry = null);
    final calls = await pump(tester, (rpc) => AdminReportsPage(channel: 'production', zoneId: 'iq', cities: cities, detail: false, rpc: rpc));
    expect(calls.map((c) => c.$1), ['admin_report_summary_v2']);
  });

  testWidgets('los días son los de la ciudad y sin zona horaria se dice', (tester) async {
    final calls = await pump(tester, (rpc) => AdminReportsPage(channel: 'preview', zoneId: null, cities: () async => [
          {'id': 'tr', 'name': 'Trinidad', 'country_code': 'BO'},
          {'id': 'x', 'name': 'Otra', 'country_code': 'ZZ'},
        ], rpc: rpc));
    expect(calls.map((c) => c.$1), ['admin_report_summary_v2', 'admin_report_detail_v1']);
    // La medianoche de Bolivia son las 04:00 UTC.
    expect(calls.last.$2!['p_from'], endsWith('T04:00:00.000Z'));
    expect(find.textContaining('No se conoce la zona horaria de Otra'), findsOneWidget);
  });

  testWidgets('un resumen incompleto es un error, no ceros', (tester) async {
    adminZoneCountry = 'CL';
    addTearDown(() => adminZoneCountry = null);
    await pump(tester, (_) => AdminReportsPage(
        channel: 'preview', zoneId: 'iq', cities: cities, detail: false, rpc: (_, __) async => <String, dynamic>{}));
    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.text('En todas las ciudades'), findsNothing);
  });

  test('la planilla separa las ciudades', () {
    final csv = reportsCsv([(name: '=Iquique', data: _detail('CLP'))], {'emergencies': 1});
    expect(csv, contains('"\'=Iquique";"Pagado por clientes (CLP)";"1500"'));
    expect(csv, contains('"Todas las ciudades";"Emergencias";"1"'));
  });

  testWidgets('quién hizo qué separa operadores', (tester) async {
    final calls = await pump(tester, (rpc) => AdminAuditTrailPage(channel: 'preview', zoneId: 'iq', zoneName: 'Iquique', rpc: rpc));
    expect(calls.where((c) => c.$1 == 'admin_audit_list_v2').map((c) => c.$2),
        [{'p_channel': 'preview', 'p_limit': 300, 'p_zone_id': 'iq'}]);
    await tester.tap(find.text('Operadores'));
    await tester.pumpAndSettle();
    expect(find.text('Operador Demo · General'), findsOneWidget);
    await tester.tap(find.text('Sistema'));
    await tester.pumpAndSettle();
    expect(find.text('Sin acciones.'), findsOneWidget);
  });
}
