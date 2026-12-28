import 'dart:convert';
import 'dart:io';

import 'package:adminexpress/admin_service_track.dart';
import 'package:adminexpress/admin_services_dialogs.dart';
import 'package:adminexpress/core/admin_zone_clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _id = '00000000-0000-4000-8000-000000000021';
Map<String, dynamic> _row = {};
Object? _track;
bool _fails = false;
final _sent = <Map<String, dynamic>>[];

Map<String, dynamic> _ride(String state, {String? driver = 'd1', Object? drop = -20.2400}) => {
      'id': _id, 'ref': 'AB12CD', 'kind': 'ride', 'service': 'viaje', 'state': state,
      'customer_name': 'Andrés Muñoz', 'driver_name': driver == null ? null : 'Pedro Soto', 'driver_id': driver,
      'origin': 'Terminal Rodoviario', 'destination': 'Playa Cavancha', 'reason': 'El pasajero no responde',
      'total': 3500, 'currency': 'CLP', 'payment_method': 'cash', 'payment_status': 'pending',
      'created_at': '2026-12-24T15:00:00Z', 'can': <String>[], 'log': <Object>[],
      'points': {'pickup_lat': -20.2200, 'pickup_lng': -70.1500, 'drop_lat': drop, 'drop_lng': -70.1500},
    };

int _at(String iso) => DateTime.parse(iso).millisecondsSinceEpoch ~/ 1000;

Map<String, dynamic> _cancelled({String last = '2026-12-24T15:17:40Z', String by = 'driver', Object? device}) => {
      'path': [
        [-20.2100, -70.1500, 0, _at('2026-12-24T15:12:00Z')],
        [-20.2150, -70.1500, 0, _at(last)],
      ],
      'device': device, 'ended_by': by, 'accepted_at': '2026-12-24T15:12:00Z', 'ended_at': '2026-12-24T15:18:00Z', 'started_at': null,
    };

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    // La memoria de los cuadros del mapa pide una carpeta que aquí no existe.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'), (_) async => Directory.systemTemp.createTempSync('mapa').path);
    await Supabase.initialize(url: 'https://mapa.example', anonKey: 'test', httpClient: MockClient((request) async {
      final name = request.url.pathSegments.last;
      http.Response json(Object? body, [int code = 200]) =>
          http.Response(jsonEncode(body), code, headers: {'content-type': 'application/json'}, request: request);
      if (name == 'admin_service_track_v1') {
        _sent.add(Map<String, dynamic>.from(jsonDecode(request.body) as Map));
        return _fails ? json({'message': 'no', 'code': 'PGRST202'}, 404) : json(_track);
      }
      return json(name == 'admin_service_detail_v1' ? _row : null);
    }));
  });
  tearDownAll(() async => Supabase.instance.dispose());
  setUp(() {
    _sent.clear();
    _fails = false;
    adminZoneCountry = 'BO';
  });
  tearDown(() => adminZoneCountry = null);

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> open(WidgetTester tester, {double width = 1280}) async {
    tester.view.physicalSize = Size(width, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: ServiceDialog(channel: 'production', id: _id, superAdmin: false))));
    await settle(tester);
    addTearDown(() => tester.pumpWidget(const SizedBox()));
  }

  test('cancelado por el conductor: quién, cuándo, a qué distancia y en qué iba', () {
    final t = ServiceTrack.of(_ride('canc'), _cancelled(device: {'lat': -20.2203, 'lng': -70.15}));
    final facts = Map.fromEntries([for (final (k, v) in t.facts()) MapEntry(k, v)]);
    expect(t.endLabel, 'Canceló aquí');
    expect(facts['Canceló'], 'Pedro Soto (conductor)');
    expect(facts['Cuándo'], endsWith('6 min después de tomarlo'));
    expect(facts['Cuándo'], contains('11:18'));
    expect(facts['Dónde estaba el conductor'], 'A 550 m del punto de recogida');
    expect(facts['En qué iba'], 'Antes de subir al pasajero');
    expect(facts['Fue a buscarlo'], '550 m');
    expect(facts['Teléfono del pasajero al pedir'], 'A 30 m del punto de recogida');
  });

  test('si canceló el pasajero no se dice que el conductor canceló ahí', () {
    expect(ServiceTrack.of(_ride('canc'), _cancelled(by: 'customer')).endLabel, 'Aquí estaba al cancelarse');
  });

  test('un punto viejo no se presenta como el lugar donde canceló', () {
    final t = ServiceTrack.of(_ride('canc'), _cancelled(last: '2026-12-24T15:13:00Z'));
    expect(t.endLabel, 'Última ubicación');
    expect(t.facts().map((f) => f.$1), contains('Última ubicación del conductor'));
    expect(t.facts().map((f) => f.$1), isNot(contains('Dónde estaba el conductor')));
  });

  test('sin conductor y sin teléfono guardado', () {
    final facts = Map.fromEntries([
      for (final (k, v) in ServiceTrack.of(_ride('canc', driver: null), {'path': <Object>[]}).facts()) MapEntry(k, v)
    ]);
    expect(facts, {'Conductor': 'Nadie lo había tomado', 'Teléfono del pasajero al pedir': 'No quedó guardado'});
  });

  for (final width in [390.0, 1280.0]) {
    testWidgets('completado: el mapa sale en la ficha y en grande (${width.toInt()} px)', (tester) async {
      _row = _ride('fin');
      _track = {
        'path': [
          [-20.2150, -70.1500, 0, _at('2026-12-24T15:12:00Z')],
          [-20.2200, -70.1500, 0, _at('2026-12-24T15:15:00Z')],
          [-20.2201, -70.1500, 1, _at('2026-12-24T15:16:00Z')],
          [-20.2399, -70.1500, 1, _at('2026-12-24T15:30:00Z')],
        ],
        'device': null, 'ended_by': 'driver', 'accepted_at': '2026-12-24T15:12:00Z',
        'started_at': '2026-12-24T15:16:00Z', 'ended_at': '2026-12-24T15:30:05Z',
      };
      await open(tester, width: width);
      expect(tester.takeException(), isNull);
      expect(_sent.single, {'p_channel': 'production', 'p_id': _id});
      expect(find.text('Mapa del viaje'), findsOneWidget);
      expect(find.byType(FlutterMap), findsOneWidget);
      expect(find.text('Terminó aquí'), findsOneWidget);
      expect(find.text('2,2 km'), findsOneWidget);
      await tester.tap(find.text('Ver mapa grande'));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.byType(FlutterMap), findsNWidgets(2));
    });
  }

  testWidgets('si falla la carga queda la ruta y se puede reintentar', (tester) async {
    _row = _ride('canc');
    _track = _cancelled();
    _fails = true;
    await open(tester);
    expect(find.text('No se pudo cargar el recorrido.'), findsOneWidget);
    expect(find.byType(FlutterMap), findsOneWidget);
    _fails = false;
    await tester.tap(find.text('Reintentar'));
    await settle(tester);
    expect(find.text('Canceló aquí'), findsOneWidget);
  });

  testWidgets('sin destino ni recorrido no se rompe', (tester) async {
    _row = _ride('canc', drop: null);
    _track = {'path': <Object>[]};
    await open(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('El recorrido del conductor no quedó guardado. Se conserva 90 días.'), findsOneWidget);
  });
}
