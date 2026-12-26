import 'dart:io';

import 'package:adminexpress/core/admin_controls.dart';
import 'package:adminexpress/core/admin_map_tiles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

Future<TileLayer> pumpMap(WidgetTester tester, String token, {double ratio = 1}) async {
  adminMapTokenOverride = token;
  addTearDown(() => adminMapTokenOverride = null);
  await tester.pumpWidget(MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(devicePixelRatio: ratio),
      child: const FlutterMap(
        options: MapOptions(initialCenter: LatLng(-20.23, -70.14), initialZoom: 13),
        children: [AdminMapTiles(), AdminMapAttribution()],
      ),
    ),
  ));
  await tester.pump();
  return tester.widget<TileLayer>(find.byType(TileLayer));
}

void main() {
  testWidgets('con token público usa Mapbox streets-v12 con los dos créditos y el logo', (tester) async {
    final layer = await pumpMap(tester, 'pk.prueba', ratio: 2);
    expect(layer.urlTemplate,
        'https://api.mapbox.com/styles/v1/mapbox/streets-v12/tiles/512/{z}/{x}/{y}{r}?access_token=pk.prueba');
    expect(layer.tileDimension, 512);
    expect(layer.zoomOffset, -1);
    expect(find.text('© Mapbox © OpenStreetMap'), findsOneWidget);
    expect(tester.widget<Image>(find.byType(Image).last).semanticLabel, 'Mapbox');
  });

  testWidgets('sin token, o con uno que no es público, queda el mapa de siempre', (tester) async {
    for (final token in ['', 'sk.secreto']) {
      final layer = await pumpMap(tester, token);
      expect(layer.urlTemplate, 'https://tile.openstreetmap.org/{z}/{x}/{y}.png');
      expect(layer.tileDimension, 256);
      expect(layer.zoomOffset, 0);
      expect(find.text('OpenStreetMap contributors'), findsOneWidget);
      expect(find.textContaining('Mapbox'), findsNothing);
    }
  });

  test('todos los mapas usan el fondo común y muestran el crédito', () {
    final files = Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));
    var maps = 0;
    for (final file in files) {
      if (file.path.endsWith('admin_map_tiles.dart')) continue;
      final source = file.readAsStringSync();
      expect(source, isNot(contains('tile.openstreetmap.org')), reason: file.path);
      expect(source, isNot(contains('TileLayer(')), reason: file.path);
      final uses = 'AdminMapTiles()'.allMatches(source).length;
      maps += uses;
      expect('AdminMapAttribution()'.allMatches(source).length,
          greaterThanOrEqualTo(uses), reason: file.path);
    }
    expect(maps, 11);
  });
}
