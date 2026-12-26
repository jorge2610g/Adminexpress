import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:latlong2/latlong.dart';

import 'admin_extras_model.dart';

/// Coordenada de un punto nuevo: unos 10 cm de precisión.
LatLng extrasRound(LatLng p) => LatLng(double.parse(p.latitude.toStringAsFixed(6)), double.parse(p.longitude.toStringAsFixed(6)));

double _cross(LatLng a, LatLng b, LatLng c) =>
    (b.longitude - a.longitude) * (c.latitude - a.latitude) - (b.latitude - a.latitude) * (c.longitude - a.longitude);

/// ¿Se cruzan dos lados que no se tocan? La misma cuenta que hace el servidor.
bool extrasHasCrossing(List<LatLng> p) {
  final n = p.length;
  for (var i = 0; i < n; i++) {
    for (var j = i + 2; j < n; j++) {
      if (i == 0 && j == n - 1) continue;
      final a = p[i], b = p[(i + 1) % n], c = p[j], d = p[(j + 1) % n];
      if (_cross(a, b, c).sign * _cross(a, b, d).sign < 0 && _cross(c, d, a).sign * _cross(c, d, b).sign < 0) {
        return true;
      }
    }
  }
  return false;
}

/// Lo que rechazaría el servidor en un contorno, con sus mismas palabras; `null` si sirve.
String? extrasPolygonError(String name, List<LatLng> points, {LatLng? city}) {
  if (points.length < extrasMinPoints || points.length > extrasMaxPoints) {
    return 'El barrio «$name» debe tener entre 3 y 400 puntos';
  }
  for (var i = 0; i < points.length; i++) {
    final p = points[i];
    if (p.latitude.abs() > 85 || p.longitude.abs() > 180) return 'El barrio «$name» tiene un punto inválido';
    if (city != null && const Distance().as(LengthUnit.Meter, city, p) > 60000) {
      return 'El barrio «$name» queda a más de 60 km del centro de la ciudad';
    }
    if (p == points[(i + 1) % points.length]) {
      return 'El barrio «$name» tiene puntos repetidos seguidos (el primero no se repite al final)';
    }
  }
  if (extrasHasCrossing(points)) return 'El barrio «$name» tiene lados que se cruzan';
  return null;
}

bool extrasContains(List<LatLng> ring, LatLng p) {
  var inside = false;
  for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
    final a = ring[i], b = ring[j];
    if ((a.latitude > p.latitude) != (b.latitude > p.latitude) &&
        p.longitude <
            (b.longitude - a.longitude) * (p.latitude - a.latitude) / (b.latitude - a.latitude) + a.longitude) {
      inside = !inside;
    }
  }
  return inside;
}

/// El punto de [a]-[b] más cercano a [p], en pantalla.
Offset extrasOnSegment(Offset p, Offset a, Offset b) {
  final d = b - a;
  if (d.distanceSquared == 0) return a;
  final t = (((p - a).dx * d.dx + (p - a).dy * d.dy) / d.distanceSquared).clamp(0.0, 1.0);
  return a + d * t;
}

final _spots = Expando<LatLng>();

/// Punto más interior del barrio, para escribir su monto. Se calcula una vez por contorno.
LatLng extrasLabelSpot(List<LatLng> ring) => _spots[ring] ??= () {
      final lats = ring.map((p) => p.latitude), lngs = ring.map((p) => p.longitude);
      final south = lats.reduce(math.min), north = lats.reduce(math.max);
      final west = lngs.reduce(math.min), east = lngs.reduce(math.max);
      final k = math.cos(south * math.pi / 180);
      final poly = [for (final p in ring) Offset((p.longitude - west) * k, p.latitude - south)];
      var best = ring.first;
      var depth = -1.0;
      const n = 20;
      for (var i = 0; i < n; i++) {
        for (var j = 0; j < n; j++) {
          final at = LatLng(south + (north - south) * (i + .5) / n, west + (east - west) * (j + .5) / n);
          if (!extrasContains(ring, at)) continue;
          final o = Offset((at.longitude - west) * k, at.latitude - south);
          var near = double.infinity;
          for (var a = 0; a < poly.length; a++) {
            near = math.min(near, (extrasOnSegment(o, poly[a], poly[(a + 1) % poly.length]) - o).distance);
          }
          if (near > depth) {
            depth = near;
            best = at;
          }
        }
      }
      return best;
    }();
