import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

/// Rejilla de cuadritos («panal») de los adicionales por zona. Es la misma cuenta que hacen la base
/// de datos y la app del conductor: hexágonos de punta arriba, coordenadas axiales (q,r) y clave "q,r".
class HexGrid {
  const HexGrid(this.lat0, this.lng0, {this.radius = 150});

  final double lat0, lng0, radius;

  static final double _sqrt3 = math.sqrt(3);
  double get _mxPerDegree => math.cos(lat0 * math.pi / 180) * 111320;
  static const double _myPerDegree = 110540;

  (double, double) _meters(LatLng p) => ((p.longitude - lng0) * _mxPerDegree, (p.latitude - lat0) * _myPerDegree);
  LatLng _point(double mx, double my) => LatLng(lat0 + my / _myPerDegree, lng0 + mx / _mxPerDegree);

  static String keyOf(int q, int r) => '$q,$r';

  static (int, int) parse(String key) {
    final parts = key.split(',');
    return (int.parse(parts[0]), int.parse(parts[1]));
  }

  String cellAt(LatLng p) {
    final (mx, my) = _meters(p);
    final x = (_sqrt3 / 3 * mx - my / 3) / radius;
    final z = (2 / 3 * my) / radius;
    final y = -x - z;
    var rx = (x + .5).floor(), ry = (y + .5).floor(), rz = (z + .5).floor();
    final dx = (rx - x).abs(), dy = (ry - y).abs(), dz = (rz - z).abs();
    if (dx > dy && dx > dz) {
      rx = -ry - rz;
    } else if (dy <= dz) {
      rz = -rx - ry;
    }
    return keyOf(rx, rz);
  }

  (double, double) _centerMeters(int q, int r) => (radius * _sqrt3 * (q + r / 2), radius * 1.5 * r);

  LatLng center(String key) {
    final (q, r) = parse(key);
    final (mx, my) = _centerMeters(q, r);
    return _point(mx, my);
  }

  List<LatLng> vertices(String key) {
    final (q, r) = parse(key);
    final (mx, my) = _centerMeters(q, r);
    return [
      for (var i = 0; i < 6; i++)
        _point(mx + radius * math.cos((60 * i - 90) * math.pi / 180),
            my + radius * math.sin((60 * i - 90) * math.pi / 180)),
    ];
  }

  /// Cuadritos cuyo centro cae entre esas coordenadas; `null` si son más de [limit].
  List<String>? cellsWithin(double south, double west, double north, double east, {required int limit}) {
    final (minX, minY) = _meters(LatLng(south, west));
    final (maxX, maxY) = _meters(LatLng(north, east));
    final rFrom = (minY / (1.5 * radius)).floor(), rTo = (maxY / (1.5 * radius)).ceil();
    final width = (maxX - minX) / (_sqrt3 * radius) + 2;
    if ((rTo - rFrom + 1) * width > limit) return null;
    return [
      for (var r = rFrom; r <= rTo; r++)
        for (var q = (minX / (_sqrt3 * radius) - r / 2).floor(); q <= (maxX / (_sqrt3 * radius) - r / 2).ceil(); q++)
          keyOf(q, r),
    ];
  }

  /// Cuadritos con el centro dentro del polígono que forman los [points] (claves marcadas con toques),
  /// más los propios puntos. `null` si el polígono es demasiado grande.
  Set<String>? fill(List<String> points, {int limit = 20000}) {
    final found = <String>{...points};
    if (points.length < 3) return found;
    final poly = [
      for (final k in points) _centerMeters(parse(k).$1, parse(k).$2),
    ];
    final corners = [for (final k in points) center(k)];
    final lats = corners.map((c) => c.latitude), lngs = corners.map((c) => c.longitude);
    final box = cellsWithin(lats.reduce(math.min), lngs.reduce(math.min), lats.reduce(math.max),
        lngs.reduce(math.max),
        limit: limit);
    if (box == null) return null;
    for (final k in box) {
      final (q, r) = parse(k);
      final (x, y) = _centerMeters(q, r);
      var inside = false;
      for (var i = 0, j = poly.length - 1; i < poly.length; j = i++) {
        final (ax, ay) = poly[i];
        final (bx, by) = poly[j];
        if ((ay > y) != (by > y) && x < (bx - ax) * (y - ay) / (by - ay) + ax) inside = !inside;
      }
      if (inside) found.add(k);
    }
    return found;
  }

  // Vecino al otro lado de cada lado del hexágono (lado i: del vértice i al i + 1).
  static const _neighbors = [(1, -1), (1, 0), (0, 1), (-1, 1), (-1, 0), (0, -1)];

  /// Lados del borde de un grupo de cuadritos.
  List<List<LatLng>> outline(Set<String> cells) {
    final edges = <List<LatLng>>[];
    for (final k in cells) {
      final (q, r) = parse(k);
      List<LatLng>? v;
      for (var i = 0; i < 6; i++) {
        final (dq, dr) = _neighbors[i];
        if (cells.contains(keyOf(q + dq, r + dr))) continue;
        v ??= vertices(k);
        edges.add([v[i], v[(i + 1) % 6]]);
      }
    }
    return edges;
  }

  /// Punto medio del grupo, para su etiqueta.
  LatLng middle(Set<String> cells) {
    var lat = 0.0, lng = 0.0;
    for (final k in cells) {
      final c = center(k);
      lat += c.latitude;
      lng += c.longitude;
    }
    return LatLng(lat / cells.length, lng / cells.length);
  }
}
