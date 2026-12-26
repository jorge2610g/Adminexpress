import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

double? _number(Object? value) => value is num ? value.toDouble() : double.tryParse(value?.toString() ?? '');

/// Puntos de un polígono guardado como `[{lat, lng}]`; los que no se entienden se omiten.
List<LatLng> adminCoveragePoints(Object? raw) => [
      if (raw is List)
        for (final p in raw.whereType<Map>())
          if (_number(p['lat']) != null && _number(p['lng']) != null) LatLng(_number(p['lat'])!, _number(p['lng'])!),
    ];

/// Cobertura de una ciudad sobre el mapa: su polígono o su radio, nunca los dos.
/// Con cobertura por polígono `radius_km` es un dato viejo y no se dibuja.
class AdminZoneCoverageLayer extends StatelessWidget {
  const AdminZoneCoverageLayer({super.key, required this.zone, required this.color});

  final Map<String, dynamic>? zone;
  final Color color;

  static const _fill = Color(0x1F0B57D0);

  @override
  Widget build(BuildContext context) {
    if (zone?['coverage_mode'] == 'polygon') {
      final points = adminCoveragePoints(zone?['polygon']);
      if (points.length < 3) return const SizedBox.shrink();
      return PolygonLayer(polygons: [
        Polygon(points: points, color: _fill, borderColor: color, borderStrokeWidth: 2),
      ]);
    }
    if (zone?['coverage_mode'] != 'radius') return const SizedBox.shrink();
    final lat = _number(zone?['center_latitude']);
    final lng = _number(zone?['center_longitude']);
    final radiusKm = _number(zone?['radius_km']);
    if (lat == null || lng == null || radiusKm == null) return const SizedBox.shrink();
    return CircleLayer(circles: [
      CircleMarker(
        point: LatLng(lat, lng),
        radius: radiusKm * 1000,
        useRadiusInMeter: true,
        color: _fill,
        borderColor: color,
        borderStrokeWidth: 2,
      ),
    ]);
  }
}
