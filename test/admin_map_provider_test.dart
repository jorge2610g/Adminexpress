import 'dart:io';

import 'package:adminexpress/core/admin_map_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  test('el panel no usa servidores de OpenStreetMap, Nominatim ni OSRM', () {
    final banned = RegExp(
        r'tile\.openstreetmap|nominatim|project-osrm|photon\.komoot|overpass-api',
        caseSensitive: false);
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));
    final offenders = [
      for (final f in files)
        if (banned.hasMatch(f.readAsStringSync())) f.path,
    ];
    expect(offenders, isEmpty);
  });

  test('todos los mapas llevan fondo de Mapbox y sus créditos', () {
    var maps = 0;
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart') || f.path.endsWith('admin_map_provider.dart')) {
        continue;
      }
      final source = f.readAsStringSync();
      final count = RegExp(r'\bFlutterMap\(').allMatches(source).length;
      maps += count;
      expect('AdminMapTiles('.allMatches(source).length, count, reason: f.path);
      expect('AdminMapAttribution('.allMatches(source).length, count,
          reason: f.path);
    }
    expect(maps, 6);
  });

  test('lee resultados de Search Box y del geocodificador', () {
    final box = AdminMapProvider.parsePlaces({
      'features': [
        {
          'geometry': {
            'coordinates': [-70.1357, -20.2307]
          },
          'properties': {
            'name': 'Plaza Prat',
            'full_address': 'Baquedano, Iquique, Chile',
          },
        },
        {'properties': {'name': 'Sin punto'}},
      ],
    });
    expect(box.single.label, 'Plaza Prat, Baquedano, Iquique, Chile');
    expect(box.single.lat, -20.2307);
    expect(box.single.lng, -70.1357);

    final classic = AdminMapProvider.parsePlaces({
      'features': [
        {
          'center': [-64.9, -14.8],
          'place_name': 'Trinidad, Beni, Bolivia',
        },
      ],
    });
    expect(classic.single.lat, -14.8);
    expect(AdminMapProvider.parsePlaces('error'), isEmpty);
  });

  test('la búsqueda se limita al país y a los alrededores de la zona', () {
    final uris = AdminMapProvider.searchUris(
      query: 'Calle 1',
      token: 'pk.x',
      countryCode: 'BO',
      near: const LatLng(-14.8, -64.9),
    );
    for (final uri in uris) {
      expect(uri.host, 'api.mapbox.com');
      expect(uri.queryParameters['country'], 'bo');
      expect(uri.queryParameters['proximity'], '-64.9,-14.8');
    }
  });

  test('la ruta convierte longitud y latitud y descarta puntos rotos', () {
    final points = AdminMapProvider.parseRoute({
      'routes': [
        {
          'geometry': {
            'coordinates': [
              [-70.1, -20.2],
              [500, 1],
              [-70.2, -20.3],
            ]
          }
        }
      ]
    });
    expect(points, const [LatLng(-20.2, -70.1), LatLng(-20.3, -70.2)]);
    expect(AdminMapProvider.parseRoute({'routes': []}), isEmpty);
  });

  testWidgets('sin token el mapa avisa y no llama a ningún servidor',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: FlutterMap(
        options: const MapOptions(initialCenter: LatLng(-20.2, -70.1)),
        children: const [AdminMapTiles()],
      ),
    ));
    expect(find.textContaining('falta configurar Mapbox'), findsOneWidget);
  });
}
