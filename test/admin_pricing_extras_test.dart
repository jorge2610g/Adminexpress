import 'dart:io';

import 'package:adminexpress/admin_extras_geometry.dart';
import 'package:adminexpress/admin_extras_map.dart';
import 'package:adminexpress/admin_extras_model.dart';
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

const _a = '11111111-1111-4111-8111-111111111111', _b = '22222222-2222-4222-8222-222222222222';

/// Cuadrado de unos 660 m de lado.
List<List<double>> _square(double lat, double lng) => [
      [lat - .003, lng - .003],
      [lat - .003, lng + .003],
      [lat + .003, lng + .003],
      [lat + .003, lng - .003],
    ];

Json _active({String id = 'ev1', String place = _a, String name = 'Centro'}) => {
      'event_id': id,
      'place_id': place,
      'name': name,
      'amount': 2,
      'passengers': 3,
      'drivers': 1,
      'started_at': '2026-12-25T17:12:00Z',
      'trips': 4,
    };

class _Api extends AdminExtrasApi {
  _Api({this.saveError});

  bool enabled = true, demandOn = false;
  Object? saveError, demandError, stopError, placeError;
  final placeSet = <(String, bool)>[];
  Json? raw, liveRaw;
  List<Json> places = [
    {'id': _a, 'name': 'Centro', 'polygon': _square(-14.833, -64.900)},
    {'id': _b, 'name': 'Norte', 'polygon': _square(-14.833, -64.890)},
  ];
  List<Json> slots = [
    {'id': 's1', 'start': 420, 'end': 540, 'zones': []},
    {
      'id': 's2',
      'start': 720,
      'end': 840,
      'zones': [
        {'place_id': _a, 'name': 'Centro', 'amount': 2},
      ],
    },
  ];
  List<Json> active = [];
  final saved = <Json>[];
  final switched = <(String, String, bool)>[];
  final stopped = <String>[];
  var reads = 0, liveReads = 0;

  Json _data() => {
        'enabled': enabled,
        'currency': 'BOB',
        'timezone': 'America/La_Paz',
        'configured': true,
        'version': 4 + saved.length,
        'center': {'lat': -14.833, 'lng': -64.895},
        'settings': {
          'daily_cap': 60,
          'driver_daily_max': 10,
          'days': [1, 2, 3, 4, 5, 6, 7],
          'pays_rides': true,
          'pays_parcels': false,
        },
        'demand': {
          'on': demandOn,
          'min_passengers': 2,
          'window_minutes': 15,
          'radius_m': 1500,
          'min_amount': 1,
          'max_amount': 3,
          'hold_minutes': 15,
          'daily_cap': 60,
          'start_minute': 0,
          'end_minute': 1440,
        },
        'places': places,
        'slots': slots,
        'today': {'paid': 42, 'count': 23, 'drivers': 9},
      };

  Json _live() => {
        'now': '13:20',
        'spent': 34,
        'cap': 60,
        'active': active,
        'quiet': ['Norte'],
        'today': [
          {
            'event_id': 'old',
            'name': 'Universidad',
            'amount': 2,
            'started_at': '2026-12-25T16:05:00Z',
            'ended_at': '2026-12-25T16:40:00Z',
            'passengers': 9,
            'drivers': 2,
            'trips': 7,
            'paid': 14,
            'end_reason': 'drivers_arrived',
          },
        ],
      };

  @override
  Future<Json> get(String zoneId, String channel) async {
    reads++;
    return raw ?? _data();
  }

  @override
  Future<Json> save(String zoneId, String channel, Json config) async {
    if (saveError != null) throw saveError!;
    saved.add(config);
    // Como el servidor: guardar no toca el interruptor de cada barrio.
    final off = {for (final p in places) if (p['active'] == false) p['id']};
    places = [for (final p in rowList(config['places'])) {...p, if (off.contains(p['id'])) 'active': false}];
    slots = [for (final s in rowList(config['slots'])) s];
    demandOn = (config['demand'] as Map)['on'] == true;
    return _data();
  }

  @override
  Future<Json> demand(String zoneId, String channel) async {
    liveReads++;
    if (demandError != null) throw demandError!;
    return liveRaw ?? _live();
  }

  @override
  Future<Json> stopDemand(String eventId) async {
    if (stopError != null) throw stopError!;
    stopped.add(eventId);
    active = [];
    return _live();
  }

  @override
  Future<void> setPlaceActive(String placeId, bool active) async {
    if (placeError != null) throw placeError!;
    placeSet.add((placeId, active));
    places = [for (final p in places) p['id'] == placeId ? {...p, 'active': active} : p];
  }

  @override
  Future<void> setEnabled(String zoneId, String channel, bool value) async {
    switched.add((zoneId, channel, value));
    enabled = value;
  }
}

Future<void> _show(WidgetTester tester, _Api api,
    {String channel = 'production', double width = 1100, double height = 2600, bool canEdit = true}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: AdminPricingExtrasTab(
        zoneId: 'tr',
        zoneName: 'Trinidad',
        channel: channel,
        api: api,
        canEdit: canEdit,
        tiles: const SizedBox.shrink(),
        clock: () => DateTime.utc(2026, 12, 25, 17, 20),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

MapCamera _camera(WidgetTester tester) => MapCamera.of(tester.element(find.byType(AdminMapAttribution)));

Offset _screen(WidgetTester tester, LatLng p) =>
    tester.getTopLeft(find.byType(FlutterMap)) + _camera(tester).latLngToScreenOffset(p);

Future<void> _tapAt(WidgetTester tester, Offset at) async {
  await tester.tapAt(at);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
}

/// Toca el mapa a `dx, dy` píxeles de su centro.
Future<void> _tapMap(WidgetTester tester, double dx, double dy) =>
    _tapAt(tester, tester.getCenter(find.byType(FlutterMap)) + Offset(dx, dy));

Future<void> _press(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

Future<void> _startBarrio(WidgetTester tester, String name) async {
  await _press(tester, 'Dibujar barrio');
  await tester.enterText(find.byKey(const ValueKey('extras-text')), name);
  await _press(tester, 'Aceptar');
}

ExtrasDraft _draft(WidgetTester tester) => tester.widget<ExtrasMap>(find.byType(ExtrasMap)).draft!;

Future<void> _menu(WidgetTester tester, String place, String option) async {
  await tester.ensureVisible(find.byTooltip('Opciones de $place'));
  await tester.tap(find.byTooltip('Opciones de $place'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(option));
  await tester.pumpAndSettle();
}

Finder _switchOf(String place) => find.descendant(
    of: find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'Adicional de $place'),
    matching: find.byType(AdminSwitch));

Finder _rowSwitch(String id) =>
    find.descendant(of: find.byKey(ValueKey('extras-place-$id')), matching: find.byType(AdminSwitch));

Future<void> _flip(WidgetTester tester, Finder sw) async {
  await tester.ensureVisible(sw);
  await tester.pumpAndSettle();
  await tester.tap(sw);
  await tester.pumpAndSettle();
}

Map<String, num> _painted(WidgetTester tester) => tester.widget<ExtrasMap>(find.byType(ExtrasMap)).amounts;

/// Cierra la pestaña para que no quede el reloj de refresco.
Future<void> _close(WidgetTester tester) => tester.pumpWidget(const SizedBox());

void main() {
  test('contorno: las mismas reglas y palabras que el servidor', () {
    const p = [LatLng(0, 0), LatLng(0, .01), LatLng(.01, .01), LatLng(.01, 0)];
    expect(extrasPolygonError('X', p), isNull);
    expect(extrasPolygonError('X', [p[0], p[1]]), 'El barrio «X» debe tener entre 3 y 400 puntos');
    expect(extrasPolygonError('X', List.filled(401, p[0])), 'El barrio «X» debe tener entre 3 y 400 puntos');
    expect(extrasPolygonError('X', [p[0], p[2], p[1], p[3]]), 'El barrio «X» tiene lados que se cruzan');
    expect(extrasPolygonError('X', [p[0], p[0], p[1]]), contains('puntos repetidos seguidos'));
    expect(extrasPolygonError('X', p, city: const LatLng(1, 1)), contains('más de 60 km'));
    expect(extrasNewId(), matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
    expect(extrasContains(p, extrasLabelSpot(p)), isTrue);
  });

  testWidgets('dibujar un barrio, ponerle monto y guardar manda el JSON del contrato', (tester) async {
    final api = _Api()
      ..places = []
      ..slots = [
        {'id': 's1', 'start': 420, 'end': 540, 'zones': []},
      ];
    await _show(tester, api);
    expect(find.text('Todavía no hay barrios'), findsOneWidget);
    await _startBarrio(tester, 'Mercado');
    expect(find.text('Guardar'), findsNothing);
    await _tapMap(tester, -100, -100);
    await _tapMap(tester, 100, -100);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Listo')).onPressed, isNull);
    await _tapMap(tester, 100, 100);
    await _tapMap(tester, 0, 0);
    await _press(tester, 'Deshacer');
    await _tapMap(tester, -100, 100);
    expect(_draft(tester).points, hasLength(4));
    final drawn = [..._draft(tester).points];
    // Tocar el primer punto cierra.
    await _tapAt(tester, _screen(tester, drawn.first));
    expect(find.text('Dibujar barrio'), findsOneWidget);
    expect(find.text('No paga adicional a esta hora. Elige cuánto.'), findsOneWidget);
    await _press(tester, '+ Bs 3');
    expect(find.text('Tienes cambios sin guardar.'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('extras-cap')), '80');
    await _press(tester, 'Dom');
    await _press(tester, 'Guardar');

    final sent = api.saved.single;
    expect(sent.keys, ['version', 'settings', 'demand', 'places', 'slots']);
    expect(sent['version'], 4);
    expect(sent['settings'], {
      'daily_cap': 80,
      'driver_daily_max': 10,
      'days': [1, 2, 3, 4, 5, 6],
      'pays_rides': true,
      'pays_parcels': false,
    });
    expect(sent['demand'], {
      'on': false,
      'min_passengers': 2,
      'window_minutes': 15,
      'radius_m': 1500,
      'min_amount': 1,
      'max_amount': 3,
      'hold_minutes': 15,
      'daily_cap': 60,
      'start_minute': 0,
      'end_minute': 1440,
    });
    final place = (sent['places'] as List).single as Map;
    expect(place.keys, ['id', 'name', 'polygon']);
    expect(place['id'], hasLength(36));
    expect(place['name'], 'Mercado');
    expect(place['polygon'], [for (final p in drawn) [p.latitude, p.longitude]]);
    expect(sent['slots'], [
      {
        'start': 420,
        'end': 540,
        'zones': [
          {'place_id': place['id'], 'amount': 3},
        ],
      },
    ]);
    expect(find.text('Tienes cambios sin guardar.'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('lados que se cruzan: no se cierra ni se guarda', (tester) async {
    final api = _Api()..places = [];
    await _show(tester, api);
    await _startBarrio(tester, 'Lazo');
    for (final (x, y) in [(-100, -100), (100, 100), (100, -100), (-100, 100)]) {
      await _tapMap(tester, x.toDouble(), y.toDouble());
    }
    await _press(tester, 'Listo');
    expect(find.text('El barrio «Lazo» tiene lados que se cruzan'), findsOneWidget);
    expect(find.text('Listo'), findsOneWidget);
    await _press(tester, 'Cancelar');
    expect(find.text('Tienes cambios sin guardar.'), findsNothing);
  });

  testWidgets('un punto nuevo se pega al punto y al borde del barrio vecino', (tester) async {
    final api = _Api();
    await _show(tester, api);
    final vertex = LatLng(api.places[1]['polygon'][0][0], api.places[1]['polygon'][0][1]);
    await _startBarrio(tester, 'Vecino');
    await _tapAt(tester, _screen(tester, vertex) + const Offset(-8, 4));
    expect(_draft(tester).points.single, vertex);
    // El borde de abajo del mismo barrio.
    await _tapAt(tester, _screen(tester, LatLng(vertex.latitude, vertex.longitude + .002)) + const Offset(0, 6));
    expect(_draft(tester).points[1].latitude, closeTo(vertex.latitude, 2e-6));
  });

  testWidgets('corregir un contorno: mover, añadir, quitar punto y deshacer', (tester) async {
    final api = _Api();
    await _show(tester, api);
    await _menu(tester, 'Centro', 'Editar contorno');
    final start = [..._draft(tester).points];
    // Arrastrar mueve ese punto y no el mapa.
    final camera = _camera(tester).center;
    final finger = await tester.startGesture(tester.getCenter(find.byKey(const ValueKey('extras-point-0'))));
    await tester.pump(const Duration(milliseconds: 50));
    for (var i = 0; i < 8; i++) {
      await finger.moveBy(const Offset(-5, 4));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await finger.up();
    await tester.pumpAndSettle();
    expect(_camera(tester).center, camera);
    expect(_draft(tester).points[0], isNot(start[0]));
    expect(_draft(tester).points.sublist(1), start.sublist(1));
    await _press(tester, 'Deshacer');
    expect(_draft(tester).points, start);
    // Punto chico: añade uno en medio del lado.
    await _tapAt(tester, tester.getCenter(find.byKey(const ValueKey('extras-mid-0'))));
    expect(_draft(tester).points, hasLength(5));
    await _press(tester, 'Quitar punto');
    expect(_draft(tester).points, start);
    // Tocar un punto y luego el destino.
    await _tapAt(tester, tester.getCenter(find.byKey(const ValueKey('extras-point-0'))));
    await _tapAt(tester, _screen(tester, start[0]) + const Offset(-30, 20));
    expect(_draft(tester).points[0], isNot(start[0]));
    await _press(tester, 'Listo');
    await _press(tester, 'Guardar');
    expect((api.saved.single['places'] as List).first['id'], _a);
    expect((api.saved.single['places'] as List).first['polygon'], isNot(_square(-14.833, -64.9)));
  });

  testWidgets('renombrar y borrar un barrio avisa si está en un horario', (tester) async {
    final api = _Api();
    await _show(tester, api);
    await _menu(tester, 'Norte', 'Cambiar nombre');
    await tester.enterText(find.byKey(const ValueKey('extras-text')), 'Mercado');
    await _press(tester, 'Aceptar');
    await _menu(tester, 'Centro', 'Borrar barrio');
    expect(find.textContaining('Tiene monto en: 12:00 a 14:00'), findsOneWidget);
    await _press(tester, 'Borrar');
    await _press(tester, 'Guardar');
    final sent = api.saved.single;
    expect([for (final p in sent['places'] as List) p['name']], ['Mercado']);
    expect((sent['slots'] as List)[1]['zones'], isEmpty);
  });

  testWidgets('tocar un barrio en el mapa asigna, cambia y quita el monto; copiar horario', (tester) async {
    final api = _Api();
    await _show(tester, api);
    await _tapAt(tester, _screen(tester, const LatLng(-14.833, -64.89)));
    expect(find.text('No paga adicional a esta hora. Elige cuánto.'), findsOneWidget);
    await _press(tester, 'Otro monto');
    await tester.enterText(find.byKey(const ValueKey('extras-text')), '25');
    await _press(tester, 'Aceptar');
    expect(find.textContaining('El monto va de más de 0 hasta'), findsOneWidget);
    await _press(tester, '+ Bs 1');
    expect(find.text('Paga + Bs 1 por viaje.'), findsOneWidget);
    await _press(tester, 'Quitar monto');
    expect(find.text('No paga adicional a esta hora. Elige cuánto.'), findsOneWidget);
    await _press(tester, '12:00 a 14:00');
    expect(find.text('1 barrio con adicional de 12:00 a 14:00'), findsOneWidget);
    await _press(tester, '7:00 a 9:00');
    await _press(tester, 'Copiar del horario anterior');
    expect(find.text('1 barrio con adicional de 7:00 a 9:00'), findsOneWidget);
    await _press(tester, 'Copiar del horario anterior');
    expect(find.text('Reemplazar'), findsOneWidget);
  });

  testWidgets('editar, borrar y agregar horario; el que se cruza no entra', (tester) async {
    final api = _Api();
    await _show(tester, api);
    await _press(tester, 'Agregar horario');
    await _press(tester, 'Agregar');
    expect(find.text('Se cruza con otro horario.'), findsOneWidget);
    await _press(tester, 'Cancelar');
    await tester.tap(find.byTooltip('Editar o borrar el horario'));
    await tester.pumpAndSettle();
    await _press(tester, 'Borrar horario');
    await _press(tester, 'Borrar');
    expect(find.text('7:00 a 9:00'), findsNothing);
    expect(find.text('1 barrio con adicional de 12:00 a 14:00'), findsOneWidget);
  });

  testWidgets('apagar un barrio va al momento, sin guardar ni perder lo pendiente', (tester) async {
    final api = _Api();
    await _show(tester, api);
    await _press(tester, '12:00 a 14:00');
    await _tapAt(tester, _screen(tester, const LatLng(-14.833, -64.89)));
    await _press(tester, '+ Bs 3');
    expect(_painted(tester), {_a: 2, _b: 3});
    final handle = tester.ensureSemantics();
    expect(find.bySemanticsLabel('Adicional de Centro'), findsOneWidget);
    handle.dispose();
    await _flip(tester, _rowSwitch(_a));
    expect(api.placeSet, [(_a, false)]);
    expect(api.reads, 1);
    expect(api.saved, isEmpty);
    expect(find.text('Apagado · + Bs 2'), findsOneWidget);
    expect(_painted(tester), {_b: 3});
    expect(find.text('Paga + Bs 3 por viaje.'), findsOneWidget);
    expect(find.text('Tienes cambios sin guardar.'), findsOneWidget);
    // El interruptor junto al título del barrio elegido.
    final title = _switchOf('Norte').first;
    await _flip(tester, title);
    expect(find.text('Apagado. Guarda + Bs 3 para cuando lo enciendas.'), findsOneWidget);
    await _press(tester, 'Quitar monto');
    expect(find.text('Apagado. No paga nada.'), findsOneWidget);
    await _press(tester, '+ Bs 1');
    await _press(tester, 'Guardar');
    final sent = api.saved.single;
    expect((sent['places'] as List).map((p) => (p as Map).keys), everyElement(['id', 'name', 'polygon']));
    expect((sent['slots'] as List)[1]['zones'], [
      {'place_id': _a, 'amount': 2},
      {'place_id': _b, 'amount': 1},
    ]);
    expect(_painted(tester), isEmpty);
    expect(find.text('0 barrios con adicional de 12:00 a 14:00'), findsOneWidget);
    await _flip(tester, _rowSwitch(_a));
    expect(api.placeSet.last, (_a, true));
    expect(_painted(tester), {_a: 2});
    expect(find.text('Tienes cambios sin guardar.'), findsNothing);
  });

  testWidgets('si apagar un barrio falla, queda encendido', (tester) async {
    final api = _Api()..placeError = Exception('network');
    await _show(tester, api);
    await _press(tester, '12:00 a 14:00');
    await _flip(tester, _rowSwitch(_a));
    expect(find.textContaining('No se pudo guardar:'), findsOneWidget);
    expect(tester.widget<AdminSwitch>(_rowSwitch(_a)).value, isTrue);
    expect(tester.widget<AdminSwitch>(_rowSwitch(_a)).onChanged, isNotNull);
    expect(_painted(tester), {_a: 2});
  });

  testWidgets('un barrio sin guardar no se enciende ni apaga; renombrar conserva apagado', (tester) async {
    final api = _Api();
    api.places[1] = {...api.places[1], 'active': false};
    await _show(tester, api);
    expect(tester.widget<AdminSwitch>(_rowSwitch(_b)).value, isFalse);
    await _menu(tester, 'Norte', 'Cambiar nombre');
    await tester.enterText(find.byKey(const ValueKey('extras-text')), 'Mercado');
    await _press(tester, 'Aceptar');
    expect(tester.widget<AdminSwitch>(_rowSwitch(_b)).value, isFalse);
    await _menu(tester, 'Mercado', 'Editar contorno');
    await _press(tester, 'Listo');
    expect(tester.widget<AdminSwitch>(_rowSwitch(_b)).value, isFalse);

    await _startBarrio(tester, 'Nuevo');
    for (final (x, y) in [(-100, -100), (100, -100), (100, 100)]) {
      await _tapMap(tester, x.toDouble(), y.toDouble());
    }
    await _press(tester, 'Listo');
    // Junto al título (sin horario elegido no sale) y en la lista.
    List<bool> ready() =>
        [for (final w in tester.widgetList<AdminSwitch>(_switchOf('Nuevo'))) w.onChanged != null];
    expect(ready(), [false, false]);
    await _press(tester, 'Guardar');
    expect(ready(), [true]);
    expect(api.placeSet, isEmpty);
  });

  testWidgets('interruptor: Producción confirma, Prueba no; apagado se dice claro', (tester) async {
    final api = _Api()..enabled = false;
    await _show(tester, api);
    expect(find.textContaining('El interruptor está apagado en Trinidad · Producción'), findsOneWidget);
    expect(find.text('Dibujar barrio'), findsOneWidget);
    final sw = find.byType(AdminSwitch).first;
    await tester.tap(sw);
    await tester.pumpAndSettle();
    expect(find.textContaining('Es dinero real'), findsOneWidget);
    await _press(tester, 'Cancelar');
    expect(api.switched, isEmpty);
    await tester.tap(sw);
    await tester.pumpAndSettle();
    await _press(tester, 'Encender');
    expect(api.switched, [('tr', 'production', true)]);
    expect(find.textContaining('se paga solo el mayor'), findsOneWidget);
    await tester.tap(sw);
    await tester.pumpAndSettle();
    expect(api.switched.last, ('tr', 'production', false));
    await _close(tester);
    final preview = _Api()..enabled = false;
    await _show(tester, preview, channel: 'preview');
    await tester.tap(find.byType(AdminSwitch).first);
    await tester.pumpAndSettle();
    expect(preview.switched, [('tr', 'preview', true)]);
  });

  testWidgets('sin permiso de cambiar no hay botones de edición', (tester) async {
    final api = _Api()..active = [_active()];
    await _show(tester, api, canEdit: false);
    expect(find.text('Guardar'), findsNothing);
    expect(find.text('Dibujar barrio'), findsNothing);
    expect(find.byTooltip('Opciones de Centro'), findsNothing);
    expect(tester.widget<AdminSwitch>(_rowSwitch(_a)).onChanged, isNull);
    await _press(tester, 'Por demanda');
    expect(find.text('Apagar'), findsNothing);
    await _close(tester);
  });

  testWidgets('versión vieja: muestra el mensaje y deja recargar', (tester) async {
    const message = 'Alguien más cambió los adicionales. Vuelve a cargar.';
    final api = _Api(saveError: const PostgrestException(message: message, code: 'P0001'));
    await _show(tester, api);
    await _press(tester, 'Guardar');
    expect(find.text(message), findsOneWidget);
    await _press(tester, 'Recargar (se pierde lo no guardado)');
    expect(find.text(message), findsNothing);
    expect(api.reads, 2);
  });

  testWidgets('respuesta vieja o incompleta: un mensaje, nunca una pantalla rota', (tester) async {
    final old = _Api()
      ..raw = {
        'enabled': true,
        'currency': 'BOB',
        'version': 1,
        'grid': {'lat': -14.8, 'lng': -64.9, 'radius': 50},
        'settings': {'daily_cap': 60, 'driver_daily_max': 10, 'days': [1]},
        'slots': [],
        'today': {},
      };
    await _show(tester, old);
    expect(find.text('Actualizando el sistema, vuelve en unos minutos.'), findsOneWidget);
    old.raw = null;
    await _press(tester, 'Reintentar');
    expect(find.text('Guardar'), findsOneWidget);
    old.liveRaw = {'now': '13:20'};
    await _press(tester, 'Por demanda');
    expect(find.text('Actualizando el sistema, vuelve en unos minutos.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _close(tester);
  });

  testWidgets('demanda: encender, ajustar y guardar', (tester) async {
    final api = _Api();
    await _show(tester, api);
    await _press(tester, 'Por demanda');
    expect(find.text('Apagado: no se enciende ningún barrio'), findsOneWidget);
    await tester.tap(find.byType(AdminSwitch).at(1));
    await tester.pumpAndSettle();
    expect(find.textContaining('Es dinero real'), findsOneWidget);
    await _press(tester, 'Encender');
    for (final key in ['more-min_passengers', 'less-window_minutes', 'more-radius_m', 'more-max_amount',
        'more-hold_minutes', 'less-daily_cap', 'more-driver_max']) {
      await tester.ensureVisible(find.byKey(ValueKey('extras-$key')));
      await tester.tap(find.byKey(ValueKey('extras-$key')));
      await tester.pumpAndSettle();
    }
    await _press(tester, 'Guardar');
    final sent = api.saved.single;
    expect(sent['demand'], {
      'on': true,
      'min_passengers': 3,
      'window_minutes': 10,
      'radius_m': 1600,
      'min_amount': 1,
      'max_amount': 3.5,
      'hold_minutes': 20,
      'daily_cap': 50,
      'start_minute': 0,
      'end_minute': 1440,
    });
    expect((sent['settings'] as Map)['driver_daily_max'], 11);
    expect(find.text('Todo tranquilo'), findsOneWidget);
    expect(find.text('Tranquilos (1): Norte.'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('demanda encendida: cifras, por qué, apagar e historial', (tester) async {
    final api = _Api()
      ..demandOn = true
      ..active = [_active()];
    await _show(tester, api);
    expect(api.liveReads, 0);
    await _press(tester, 'Por demanda');
    expect(find.text('1 encendida'), findsOneWidget);
    expect(find.text('Bs 34 de Bs 60'), findsOneWidget);
    expect(find.text('3 pasajeros pidiendo · 1 conductor libre'), findsOneWidget);
    expect(find.textContaining('Encendida hace 8 min'), findsOneWidget);
    expect(find.text('Se apagó porque llegaron conductores.'), findsOneWidget);
    expect(find.textContaining('9 pasajeros pidiendo · 7 viajes tomados'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('extras-why-ev1')));
    await tester.pumpAndSettle();
    expect(find.text('¿Por qué se encendió?'), findsOneWidget);
    expect(find.textContaining('En los últimos 15 min piden 3 pasajeros y hay 1 conductor libre'), findsOneWidget);
    await _press(tester, 'Cerrar');
    await tester.tap(find.byKey(const ValueKey('extras-stop-ev1')));
    await tester.pumpAndSettle();
    await _press(tester, 'Cancelar');
    expect(api.stopped, isEmpty);
    await tester.tap(find.byKey(const ValueKey('extras-stop-ev1')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Apagar'));
    await tester.pumpAndSettle();
    expect(api.stopped, ['ev1']);
    expect(find.text('Todo tranquilo'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('refresco cada 30 s solo con la subpestaña visible y activa; un fallo conserva lo último',
      (tester) async {
    final api = _Api()
      ..demandOn = true
      ..active = [_active()];
    await _show(tester, api);
    await tester.pump(const Duration(seconds: 90));
    expect(api.liveReads, 0);
    await _press(tester, 'Por demanda');
    expect(api.liveReads, 1);
    await tester.pump(const Duration(seconds: 30));
    expect(api.liveReads, 2);
    api.demandError = Exception('network');
    await tester.pump(const Duration(seconds: 30));
    await tester.pump();
    expect(find.textContaining('No hay conexión con el servidor.'), findsOneWidget);
    expect(find.textContaining('Se muestra lo de las 13:20.'), findsOneWidget);
    expect(find.text('3 pasajeros pidiendo · 1 conductor libre'), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    final before = api.liveReads;
    await tester.pump(const Duration(seconds: 90));
    expect(api.liveReads, before);
    api.demandError = null;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(api.liveReads, before + 1);
    expect(find.textContaining('No hay conexión'), findsNothing);
    await _press(tester, 'Por horario');
    await tester.pump(const Duration(seconds: 90));
    expect(api.liveReads, before + 1);
  });

  testWidgets('sin horarios se dice claro y se puede agregar uno', (tester) async {
    final api = _Api()..slots = [];
    await _show(tester, api);
    expect(find.textContaining('Todavía no hay horarios'), findsOneWidget);
    await _press(tester, 'Agregar horario');
    await _press(tester, 'Agregar');
    await _press(tester, 'Guardar');
    expect((api.saved.single['slots'] as List).single, {'start': 420, 'end': 540, 'zones': []});
  });

  testWidgets('teléfono de 360 px sin desbordes', (tester) async {
    final api = _Api()
      ..demandOn = true
      ..active = [_active()];
    api.places[0] = {...api.places[0], 'name': 'Barrio con un nombre muy largo de sesenta letras para probar', 'active': false};
    await _show(tester, api, width: 360, height: 800);
    ScrollPosition position() => tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    Future<void> scroll() async {
      for (var y = 0.0; y <= position().maxScrollExtent; y += 500) {
        position().jumpTo(y);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      position().jumpTo(0);
      await tester.pumpAndSettle();
    }

    await scroll();
    await _press(tester, 'Por demanda');
    await scroll();
    expect(tester.takeException(), isNull);
    await _close(tester);
  });

  test('el interruptor vive solo en la pestaña, que confirma en Producción', () {
    final others = [
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
        if (f.readAsStringSync().contains("'driver_zone_extras_enabled'")) f.uri.pathSegments.last,
    ]..sort();
    expect(others, ['admin_pricing_extras.dart', 'admin_rules.dart']);
  });

  test('la pestaña va entre Demanda y Cobros; el operador la ve solo con «Precios»', () {
    List<String> tabs(String role) => pricingTabs(role: role, allowed: (_) => true).keys.toList();
    expect(tabs('super_admin'), ['services', 'places', 'demand', 'extras', 'modes', 'charges', 'rules']);
    // El operador la abre con «Precios»: sin esa sección no sale.
    expect(tabs('operator'), contains('extras'));
    expect(pricingTabs(role: 'operator', allowed: (s) => s == 16).keys, ['services']);
    expect(tabs('zone_monitor'), isNot(contains('extras')));
    expect(AdminPricingPage.labels['extras'], 'Adicionales');
    expect(adminRuleTitle('driver_zone_extras_enabled'), 'Adicionales por zona y hora');
  });
}
