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
        'grid': {'lat': -14.8333, 'lng': -64.9, 'radius': 150},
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

/// Toca el mapa en el centro de un cuadrito.
Future<void> _tap(WidgetTester tester, String key) async {
  final camera = MapCamera.of(tester.element(find.byType(PolylineLayer)));
  final at = tester.getTopLeft(find.byType(FlutterMap)) + camera.latLngToScreenOffset(_grid.center(key));
  await tester.tapAt(at);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
}

void main() {
  test('rejilla: el centro de cada cuadrito vuelve a su clave', () {
    expect(_grid.cellAt(const LatLng(-14.8333, -64.9)), '0,0');
    for (var q = -20; q <= 20; q++) {
      for (var r = -20; r <= 20; r++) {
        expect(_grid.cellAt(_grid.center('$q,$r')), '$q,$r');
      }
    }
    // Vértices a 150 m: el hexágono mide 300 m de punta a punta, de arriba abajo.
    final v = _grid.vertices('0,0');
    expect((v[3].latitude - v[0].latitude) * 110540, closeTo(300, .001));
  });

  test('rejilla: el polígono se rellena con los cuadritos de dentro y los marcados', () {
    expect(_grid.fill(['0,0', '4,0']), {'0,0', '4,0'});
    final cells = _grid.fill(['0,0', '4,0', '0,4'])!;
    expect(cells, containsAll(['0,0', '4,0', '0,4', '1,1', '2,1', '1,2']));
    expect(cells, isNot(contains('4,4')));
    expect(cells, isNot(contains('-1,0')));
    expect(_grid.fill(['0,0', '4000,0', '0,4000']), isNull);
    // Un cuadrito solo tiene seis lados de borde; dos pegados, diez.
    expect(_grid.outline({'0,0'}), hasLength(6));
    expect(_grid.outline({'0,0', '1,0'}), hasLength(10));
  });

  testWidgets('dibujar, listo, monto y guardar manda el JSON del contrato', (tester) async {
    final api = _Api();
    await _show(tester, api);
    expect(find.text('0 zonas de 7:00 a 9:00'), findsOneWidget);
    await tester.tap(find.text('Dibujar zona'));
    await tester.pumpAndSettle();
    expect(find.text('Toca el mapa para marcar los bordes'), findsOneWidget);
    expect(find.text('Guardar'), findsNothing);
    await _tap(tester, '0,0');
    await _tap(tester, '3,0');
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Listo')).onPressed, isNull);
    await _tap(tester, '0,3');
    await tester.tap(find.text('Listo'));
    await tester.pumpAndSettle();
    final cells = _grid.fill(['0,0', '3,0', '0,3'])!;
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
    for (final k in ['0,0', '3,0', '0,3']) {
      await _tap(tester, k);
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
