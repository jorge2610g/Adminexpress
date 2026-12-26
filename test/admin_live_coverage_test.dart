import 'dart:io';

import 'package:adminexpress/core/admin_zone_coverage_layer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

const _points = [
  {'lat': -20.20, 'lng': -70.15},
  {'lat': -20.25, 'lng': -70.12},
  {'lat': -20.28, 'lng': -70.14},
];

Future<void> _pump(WidgetTester tester, Map<String, dynamic> zone) => tester.pumpWidget(MaterialApp(
      home: FlutterMap(
        options: const MapOptions(initialCenter: LatLng(-20.23, -70.14), initialZoom: 12),
        children: [AdminZoneCoverageLayer(zone: zone, color: Colors.blue)],
      ),
    ));

Map<String, dynamic> _zone(String mode, [Object? polygon]) => {
      'coverage_mode': mode,
      'center_latitude': -20.23,
      'center_longitude': -70.14,
      'radius_km': 25,
      'polygon': polygon,
    };

final _polygons = find.byWidgetPredicate((w) => w is PolygonLayer);
final _circles = find.byWidgetPredicate((w) => w is CircleLayer);

void main() {
  testWidgets('cobertura por polígono: dibuja sus puntos y no el círculo', (tester) async {
    await _pump(tester, _zone('polygon', _points));
    final layer = tester.widget(_polygons) as PolygonLayer;
    expect(layer.polygons.single.points, [for (final p in _points) LatLng(p['lat']!, p['lng']!)]);
    expect(_circles, findsNothing);
  });

  testWidgets('cobertura por radio: dibuja el círculo', (tester) async {
    await _pump(tester, _zone('radius', _points));
    final layer = tester.widget(_circles) as CircleLayer;
    expect(layer.circles.single.radius, 25000);
    expect(_polygons, findsNothing);
  });

  testWidgets('polígono sin puntos cargados: no dibuja nada', (tester) async {
    await _pump(tester, _zone('polygon'));
    expect(_polygons, findsNothing);
    expect(_circles, findsNothing);
  });

  test('la cobertura de «En vivo» se cachea y no se pide en cada tick', () {
    final panel = File('lib/admin_panel.dart').readAsStringSync();
    expect(panel, contains('await _liveCoverageCached(liveZoneId)'));
    final cached = panel.substring(
      panel.indexOf('  Future<({String zoneId, Map<String, dynamic> fields})?> _liveCoverageCached('),
      panel.indexOf('  // Rutas de fotos de conductores'),
    );
    expect(cached, contains("final key = '\$channel|\$zoneId';"));
    expect(cached, contains('Duration(minutes: 10)'));
    expect(cached, contains('return _liveCoverageCache;'));
    expect(cached, contains("'admin_zone_coverage_get'"));
    expect(cached, contains("previewList('service_zones')"));
  });
}
