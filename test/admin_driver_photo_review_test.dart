import 'dart:convert';
import 'dart:io';

import 'package:adminexpress/admin_detail_dialogs.dart';
import 'package:adminexpress/admin_drivers_board.dart';
import 'package:adminexpress/admin_push_target.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  final calls = <(String, Map<String, dynamic>)>[];
  var photos = <String, dynamic>{};
  var row = <String, dynamic>{};

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(url: 'https://fotos.example', anonKey: 'test', httpClient: MockClient((request) async {
      final name = request.url.pathSegments.last;
      Object? body = [];
      if (request.url.path.contains('/rpc/')) {
        final sent = request.body.isEmpty ? null : jsonDecode(request.body);
        calls.add((name, Map<String, dynamic>.from(sent is Map ? sent : const {})));
        body = switch (name) {
          'admin_driver_detail_v2' => {
              'user': {'full_name': 'Juan Pérez', 'account_status': 'active'},
              'driver': {'approval_status': 'approved', 'online_status': 'offline', 'profile_photo_path': 'd1/profile/p.jpg'},
              'vehicles': [
                {'id': 'v1', 'is_active': true, 'brand': 'Honda', 'model': 'CB125', 'vehicle_type': 'motorcycle',
                  'photo_paths': ['d1/vehicle/a.jpg']},
              ],
              'documents': [],
            },
          'admin_driver_vehicle_photos_v1' => photos,
          'admin_driver_summary_v1' => {'row': row},
          _ => [],
        };
      }
      return http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json'}, request: request);
    }));
  });
  tearDownAll(() async => Supabase.instance.dispose());
  setUp(() {
    calls.clear();
    photos = {
      'vehicle_id': 'v1',
      'waiting': false,
      'photos': [
        {'path': 'd1/vehicle/a.jpg', 'status': 'pending'},
      ],
    };
    row = {'approval_status': 'approved', 'account_status': 'active', 'active_mode': 'driver', 'now_state': '', 'issues': []};
  });

  Future<void> open(WidgetTester tester, {String? tab = 'Documentos', double width = 1100}) async {
    tester.view.physicalSize = Size(width, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => showAdminDriverEditor(context, 'd1', channel: 'preview', initialTab: tab),
          child: const Text('abrir'),
        ),
      ),
    ));
    await tester.tap(find.text('abrir'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  testWidgets('una foto sin revisar sale «Por revisar» y rechazarla pide motivo', (tester) async {
    await open(tester);
    expect(find.text('Fotos del vehículo'), findsOneWidget);
    expect(find.text('Por revisar'), findsOneWidget);
    expect(find.text('Se aprueban solas.'), findsNothing);

    await tester.tap(find.byTooltip('Rechazar'));
    await settle(tester);
    expect(find.text(kPhotoDisconnectText), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Foto borrosa');
    await tester.pump();
    await tester.tap(find.text('Rechazar foto'));
    await settle(tester);
    final sent = calls.firstWhere((c) => c.$1 == 'admin_driver_vehicle_photos_review_v1').$2;
    expect(sent, {'p_driver_id': 'd1', 'p_path': 'd1/vehicle/a.jpg', 'p_status': 'rejected',
      'p_reason': 'Foto borrosa', 'p_channel': 'preview'});
  });

  testWidgets('en una aprobada «Reabrir» es «Pedir otra foto»', (tester) async {
    photos['photos'] = [
      {'path': 'd1/vehicle/a.jpg', 'status': 'approved'},
    ];
    await open(tester, width: 390);
    expect(find.text('Aprobada'), findsOneWidget);
    expect(find.byTooltip('Reabrir'), findsNothing);
    expect(find.byTooltip('Pedir otra foto'), findsOneWidget);
    // La foto de perfil sin documento de identidad también se puede pedir.
    await tester.tap(find.widgetWithText(TextButton, 'Pedir otra foto'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'No se ve la cara');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Pedir otra foto'));
    await settle(tester);
    expect(calls.map((c) => c.$1), contains('admin_driver_request_profile_photo_v1'));
  });

  testWidgets('una rechazada solo se puede aprobar (o actualizar)', (tester) async {
    photos = {'vehicle_id': 'v1', 'waiting': true, 'photos': [
      {'path': 'd1/vehicle/a.jpg', 'status': 'rejected', 'reason': 'Foto borrosa'},
    ]};
    await open(tester);
    expect(find.text('Rechazada'), findsOneWidget);
    expect(find.text('Motivo: Foto borrosa'), findsOneWidget);
    expect(find.byTooltip('Aprobar'), findsOneWidget);
    expect(find.byTooltip('Reabrir'), findsNothing);
    expect(find.text('Esperando la foto nueva'), findsOneWidget);
  });

  testWidgets('sin fotos se puede cargar o pedir; si ya se pidió, se espera', (tester) async {
    photos = {'vehicle_id': 'v1', 'waiting': false, 'photos': []};
    await open(tester);
    expect(find.text('Falta'), findsOneWidget);
    expect(find.text('Cargar foto'), findsOneWidget);
    expect(find.text('Pedir foto al conductor'), findsOneWidget);
  });

  testWidgets('si ya se pidió dice «Esperando la foto nueva»', (tester) async {
    photos = {'vehicle_id': 'v1', 'waiting': true, 'photos': []};
    await open(tester);
    expect(find.text('Esperando la foto nueva'), findsOneWidget);
    expect(find.text('Pedir foto al conductor'), findsNothing);
  });

  testWidgets('con una foto pedida no está «Libre» y el resumen dice el motivo', (tester) async {
    row = {...row, 'now_state': 'libre', 'issues': ['foto_pedida'],
      'photo_requests': [{'kind': 'vehicle', 'label': 'Foto del vehículo', 'reason': 'Borrosa'}]};
    await open(tester, tab: null);
    expect(find.text('Libre'), findsNothing);
    expect(find.text('Falta que mande una foto'), findsWidgets);
    expect(find.text('Foto del vehículo: Borrosa'), findsOneWidget);
  });

  test('la lista muestra «Falta que mande una foto», pero un viaje en curso se sigue viendo', () {
    const base = {'approval_status': 'approved', 'issues': ['foto_pedida']};
    expect(driverNow({...base, 'now_state': ''}).$1, 'Falta que mande una foto');
    expect(driverNow({...base, 'now_state': 'libre'}).$1, 'Falta que mande una foto');
    expect(driverNow({...base, 'now_state': 'viaje'}).$1, 'En viaje');
  });

  test('tocar «Documento por revisar» abre la ficha de ese conductor en Documentos', () {
    AdminPushTarget? read(String kind, String ref) =>
        AdminPushTarget.fromData({'kind': kind, 'ref': ref, 'channel': 'preview'});
    expect(read('document', 'd1')!.driverRecord(['preview', 'production']), 'd1');
    expect(read('document', '')!.driverRecord(['preview']), isNull);
    expect(read('document', 'd1')!.driverRecord(['production']), isNull, reason: 'sin acceso a ese entorno');
    expect(read('driver', 'd1')!.driverRecord(['preview']), isNull);
    final panel = File('lib/admin_panel.dart').readAsStringSync();
    expect(panel, contains("_openDriverRecord(driver, 4, 'Documentos')"));
  });
}
