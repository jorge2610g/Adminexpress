import 'dart:io';

import 'package:adminexpress/admin_hex_grid.dart';
import 'package:adminexpress/admin_pricing_extras.dart';
import 'package:adminexpress/admin_pricing_model.dart';
import 'package:adminexpress/admin_pricing_page.dart';
import 'package:adminexpress/admin_rules.dart';
import 'package:adminexpress/core/admin_controls.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

const _grid = HexGrid(-14.8333, -64.9);

class _Api extends AdminExtrasApi {
  _Api({this.slots, this.saveError});

  bool enabled = false;
  List<Json>? slots;
  Object? saveError;
  final saved = <Json>[];
  final switched = <(String, String, bool)>[];
  var reads = 0;

  Json _data() => {
        'enabled': enabled,
        'currency': 'BOB',
        'timezone': 'America/La_Paz',
        'configured': true,
        'version': 4 + saved.length,
        'grid': {'lat': -14.8333, 'lng': -64.9, 'radius': 50},
        'settings': {
          'daily_cap': 60,
          'driver_daily_max': 10,
          'days': [1, 2, 3, 4, 5, 6, 7],
          'pays_rides': true,
          'pays_parcels': false,
        },
        'slots': slots ??
            [
              {'id': 'a', 'start': 420, 'end': 540, 'zones': []},
              {
                'id': 'b', 'start': 720, 'end': 840,
                'zones': [
                  {'id': 'z', 'name': 'Centro', 'amount': 2, 'cells': ['0,0', '1,0']},
                ],
              },
            ],
        'today': {'paid': 42, 'count': 23, 'drivers': 9},
      };

  @override
  Future<Json> get(String zoneId, String channel) async {
    reads++;
    return _data();
  }

  @override
  Future<Json> save(String zoneId, String channel, Json config) async {
    if (saveError != null) throw saveError!;
    saved.add(config);
    slots = [for (final s in rowList(config['slots'])) s];
    return _data();
  }

  @override
  Future<void> setEnabled(String zoneId, String channel, bool value) async {
    switched.add((zoneId, channel, value));
    enabled = value;
  }
}

Future<void> _show(WidgetTester tester, _Api api, {String channel = 'production', double width = 1040}) async {
  tester.view.physicalSize = Size(width, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: AdminPricingExtrasTab(
          zoneId: 'tr', zoneName: 'Trinidad', channel: channel, api: api, tiles: const SizedBox.shrink()),
    ),
  ));
  await tester.pumpAndSettle();
}

MapCamera _camera(WidgetTester tester) => MapCamera.of(tester.element(find.byType(AdminMapAttribution)));

Future<void> _tapAt(WidgetTester tester, LatLng point) async {
  final at = tester.getTopLeft(find.byType(FlutterMap)) + _camera(tester).latLngToScreenOffset(point);
  await tester.tapAt(at);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
}

/// Toca el mapa en el centro de un cuadrito.
Future<void> _tap(WidgetTester tester, String key) => _tapAt(tester, _grid.center(key));

/// Esquinas de un triángulo que no caen sobre ningún centro.
final _triangle = [_grid.point(-70, -60), _grid.point(350, -40), _grid.point(130, 330)];

List<Polygon> _polygons(WidgetTester tester, String key) {
  final found = find.byKey(ValueKey(key));
  return found.evaluate().isEmpty ? const [] : tester.widget<PolygonLayer>(found).polygons.cast<Polygon>();
}

void main() {
  test('rejilla: el centro de cada cuadrito vuelve a su clave', () {
    expect(_grid.cellAt(const LatLng(-14.8333, -64.9)), '0,0');
    for (var q = -20; q <= 20; q++) {
      for (var r = -20; r <= 20; r++) {
        expect(_grid.cellAt(_grid.center('$q,$r')), '$q,$r');
      }
    }
    // Vértices a 50 m: el hexágono mide 100 m de punta a punta, de arriba abajo.
    final v = _grid.vertices('0,0');
    expect((v[3].latitude - v[0].latitude) * 110540, closeTo(100, .001));
  });

  test('rejilla: misma cuenta de cuadritos que la app (radio 50)', () {
    // La misma tabla está en la prueba de la app del conductor.
    expect([
      for (final (x, y) in [(0, 0), (87, 0), (43, 75), (-260, 140)]) _grid.cellAt(_grid.point(x * 1.0, y * 1.0)),
      _grid.cellAt(const LatLng(-14.8301, -64.8962)),
      _grid.cellAt(const LatLng(-14.84, -64.91)),
    ], ['0,0', '1,0', '0,1', '-4,2', '2,5', '-7,-10']);
  });

  test('rejilla: el polígono de puntos exactos se rellena con los centros de dentro', () {
    // Un rectángulo de 200 m por 100 m alrededor del origen y la fila de arriba.
    final box = [_grid.point(-100, -40), _grid.point(100, -40), _grid.point(100, 90), _grid.point(-100, 90)];
    expect(_grid.fill(box), {'-1,0', '0,0', '1,0', '-1,1', '0,1'});
    expect(_grid.fill(box.sublist(0, 2)), isEmpty);
    // Tan chico que no tiene ningún centro dentro.
    expect(_grid.fill([_grid.point(10, 10), _grid.point(20, 10), _grid.point(15, 20)]), isEmpty);
    expect(_grid.fill([_grid.point(0, 0), _grid.point(90000, 0), _grid.point(0, 90000)]), isNull);
    // Áreas: un grupo, dos separados y un anillo con su hueco.
    expect(_grid.areas({'0,0'}).single.outer, hasLength(6));
    expect(_grid.areas({'0,0', '1,0'}).single.outer, hasLength(10));
    expect(_grid.areas({'0,0', '5,0'}), hasLength(2));
    final ring = {'1,0', '1,-1', '0,-1', '-1,0', '-1,1', '0,1'};
    expect(_grid.areas(ring).single.holes, hasLength(1));
    // La etiqueta va en un cuadrito de la zona, aunque el medio caiga en el hueco.
    expect(ring, contains(_grid.interior(ring).first));
  });

  testWidgets('dibujar, listo, monto y guardar manda el JSON del contrato', (tester) async {
    final api = _Api();
    await _show(tester, api);
    expect(find.text('0 zonas de 7:00 a 9:00'), findsOneWidget);
    await tester.tap(find.text('Dibujar zona'));
    await tester.pumpAndSettle();
    expect(find.text('Toca el mapa para marcar los bordes'), findsOneWidget);
    expect(find.text('Guardar'), findsNothing);
    await _tapAt(tester, _triangle[0]);
    await _tapAt(tester, _triangle[1]);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Listo')).onPressed, isNull);
    await _tapAt(tester, _triangle[2]);
    // De lejos no hay rejilla; se ve el polígono por los puntos exactos tocados.
    expect(_polygons(tester, 'extras-grid'), isEmpty);
    expect(find.text('Acerca el mapa para ver los cuadritos'), findsOneWidget);
    final draft = _polygons(tester, 'extras-draft').single.points;
    for (var i = 0; i < 3; i++) {
      expect(draft[i].latitude, closeTo(_triangle[i].latitude, 1e-6));
      expect(draft[i].longitude, closeTo(_triangle[i].longitude, 1e-6));
    }
    await tester.tap(find.text('Listo'));
    await tester.pumpAndSettle();
    final cells = _grid.fill(_triangle)!;
    expect(cells.length, greaterThan(5));
    expect(find.text('Zona 1 · ${cells.length} cuadritos'), findsOneWidget);
    await tester.tap(find.text('+ Bs 3').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Cambiar nombre'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('extras-text')), 'Mercado');
    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Terminar'));
    await tester.pumpAndSettle();
    expect(find.text('Tienes cambios sin guardar.'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('extras-cap')), '80');
    await tester.tap(find.text('Dom'));
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    final sent = api.saved.single;
    expect(sent.keys, ['version', 'grid', 'settings', 'slots']);
    expect(sent['version'], 4);
    expect(sent['grid'], {'lat': -14.8333, 'lng': -64.9});
    expect(sent['settings'], {
      'daily_cap': 80,
      'driver_daily_max': 10,
      'days': [1, 2, 3, 4, 5, 6],
      'pays_rides': true,
      'pays_parcels': false,
    });
    final slots = sent['slots'] as List;
    expect(slots, hasLength(2));
    expect(slots[0]['start'], 420);
    expect(slots[0]['end'], 540);
    final zone = (slots[0]['zones'] as List).single as Map;
    expect(zone.keys, ['name', 'amount', 'cells']);
    expect(zone['name'], 'Mercado');
    expect(zone['amount'], 3);
    expect((zone['cells'] as List).toSet(), cells);
    expect((slots[1]['zones'] as List).single['name'], 'Centro');
    expect(find.text('Tienes cambios sin guardar.'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('una zona nueva no pisa los cuadritos de otra y un toque agrega o quita', (tester) async {
    final api = _Api();
    await _show(tester, api);
    await tester.tap(find.text('12:00 a 14:00'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dibujar zona'));
    await tester.pumpAndSettle();
    for (final p in _triangle) {
      await _tapAt(tester, p);
    }
    await tester.tap(find.text('Listo'));
    await tester.pumpAndSettle();
    // Quitar un cuadrito y volverlo a poner; el de la otra zona no se toma.
    await _tap(tester, '0,3');
    await _tap(tester, '-2,0');
    await tester.tap(find.text('Terminar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    final zones = (api.saved.single['slots'] as List)[1]['zones'] as List;
    final first = (zones[0]['cells'] as List).toSet(), second = (zones[1]['cells'] as List).toSet();
    expect(first, {'0,0', '1,0'});
    expect(second.intersection(first), isEmpty);
    expect(second, isNot(contains('0,3')));
    expect(second, contains('-2,0'));
  });

  testWidgets('un polígono sin centros dentro deja el cuadrito tocado', (tester) async {
    final api = _Api();
    await _show(tester, api);
    await tester.tap(find.text('Dibujar zona'));
    await tester.pumpAndSettle();
    for (final (x, y) in [(8.0, 8.0), (25.0, 8.0), (15.0, 25.0)]) {
      await _tapAt(tester, _grid.point(x, y));
    }
    await tester.tap(find.text('Listo'));
    await tester.pumpAndSettle();
    expect(find.text('Zona 1 · 1 cuadrito'), findsOneWidget);
  });

  testWidgets('de lejos la zona es un polígono; de cerca se ven sus cuadritos', (tester) async {
    final cells = [
      for (var q = -9; q <= 9; q++)
        for (var r = -9; r <= 9; r++)
          if ((q + r).abs() <= 9) '$q,$r',
    ];
    final api = _Api(slots: [
      {
        'id': 'a', 'start': 420, 'end': 540,
        'zones': [
          {'id': 'z', 'name': 'Grande', 'amount': 2, 'cells': cells},
        ],
      },
    ]);
    await _show(tester, api);
    expect(_polygons(tester, 'extras-areas'), hasLength(1));
    expect(_polygons(tester, 'extras-cells'), isEmpty);
    // La etiqueta cae en un cuadrito de la propia zona.
    final label = find.byKey(const ValueKey('extras-label-0'));
    final at = tester.getCenter(label) - tester.getTopLeft(find.byType(FlutterMap));
    expect(cells, contains(_grid.cellAt(_camera(tester).screenOffsetToLatLng(at))));
    expect(tester.getSize(label).height, greaterThanOrEqualTo(44));

    final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
    expect(map.options.initialZoom, 14);
    MapController.of(tester.element(find.byType(AdminMapAttribution))).move(_grid.center('0,0'), 18);
    await tester.pumpAndSettle();
    final near = _polygons(tester, 'extras-cells');
    expect(near.length, inExclusiveRange(0, cells.length));
    expect(near.first.borderStrokeWidth, 1);
  });

  testWidgets('copiar del horario anterior pide confirmar solo si ya hay zonas', (tester) async {
    final api = _Api();
    await _show(tester, api);
    await tester.tap(find.text('Copiar del horario anterior'));
    await tester.pumpAndSettle();
    expect(find.text('1 zona de 7:00 a 9:00'), findsOneWidget);
    await tester.tap(find.text('Copiar del horario anterior'));
    await tester.pumpAndSettle();
    expect(find.text('Reemplazar'), findsOneWidget);
  });

  testWidgets('editar y borrar el horario elegido; el horario que se cruza no entra', (tester) async {
    final api = _Api();
    await _show(tester, api);
    await tester.tap(find.text('Agregar horario'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agregar'));
    await tester.pumpAndSettle();
    expect(find.text('Se cruza con otro horario.'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Editar o borrar el horario'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Borrar horario'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Borrar'));
    await tester.pumpAndSettle();
    expect(find.text('7:00 a 9:00'), findsNothing);
    expect(find.text('1 zona de 12:00 a 14:00'), findsOneWidget);
  });

  testWidgets('encender en Producción pide confirmación; apagar no', (tester) async {
    final api = _Api();
    await _show(tester, api);
    expect(find.text('Apagado: los conductores no ven las zonas.'), findsOneWidget);
    // Apagado, el editor sigue visible para prepararlo.
    expect(find.text('Dibujar zona'), findsOneWidget);
    final sw = find.byType(AdminSwitch).first;
    await tester.tap(sw);
    await tester.pumpAndSettle();
    expect(find.textContaining('Express empezará a pagar'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(api.switched, isEmpty);
    await tester.tap(sw);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Encender'));
    await tester.pumpAndSettle();
    expect(api.switched, [('tr', 'production', true)]);
    expect(find.textContaining('Encendido en Trinidad · Producción'), findsOneWidget);
    await tester.tap(sw);
    await tester.pumpAndSettle();
    expect(api.switched.last, ('tr', 'production', false));
  });

  testWidgets('en Prueba enciende sin preguntar', (tester) async {
    final api = _Api();
    await _show(tester, api, channel: 'preview');
    await tester.tap(find.byType(AdminSwitch).first);
    await tester.pumpAndSettle();
    expect(api.switched, [('tr', 'preview', true)]);
  });

  testWidgets('versión vieja: muestra el mensaje y deja recargar', (tester) async {
    const message = 'Alguien más cambió los adicionales. Vuelve a cargar.';
    final api = _Api(saveError: const PostgrestException(message: message, code: 'P0001'));
    await _show(tester, api, width: 390);
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(find.text(message), findsOneWidget);
    await tester.tap(find.textContaining('Recargar'));
    await tester.pumpAndSettle();
    expect(find.text(message), findsNothing);
    expect(api.reads, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sin horarios se dice claro y se puede agregar uno', (tester) async {
    final api = _Api(slots: []);
    await _show(tester, api);
    expect(find.textContaining('Todavía no hay horarios'), findsOneWidget);
    expect(find.text('Dibujar zona'), findsNothing);
    await tester.tap(find.text('Agregar horario'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agregar'));
    await tester.pumpAndSettle();
    expect(find.text('0 zonas de 7:00 a 9:00'), findsOneWidget);
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect((api.saved.single['slots'] as List).single, {'start': 420, 'end': 540, 'zones': []});
  });

  test('el interruptor vive solo en la pestaña, que confirma en Producción', () {
    final others = [
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
        if (f.readAsStringSync().contains("'driver_zone_extras_enabled'")) f.uri.pathSegments.last,
    ]..sort();
    expect(others, ['admin_pricing_extras.dart', 'admin_rules.dart']);
  });

  test('la pestaña va entre Demanda y Cobros y solo para el administrador central', () {
    List<String> tabs(String role) => pricingTabs(role: role, allowed: (_) => true).keys.toList();
    expect(tabs('super_admin'), ['services', 'places', 'demand', 'extras', 'charges', 'rules']);
    expect(tabs('operator'), isNot(contains('extras')));
    expect(tabs('zone_monitor'), isNot(contains('extras')));
    expect(AdminPricingPage.labels['extras'], 'Adicionales');
    expect(adminRuleTitle('driver_zone_extras_enabled'), 'Adicionales por zona y hora');
  });
}
