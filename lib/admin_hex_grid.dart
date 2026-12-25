import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

/// Rejilla de cuadritos («panal») de los adicionales por zona. Es la misma cuenta que hacen la base
/// de datos y la app del conductor: hexágonos de punta arriba, coordenadas axiales (q,r) y clave "q,r".
class HexGrid {
  const HexGrid(this.lat0, this.lng0, {this.radius = 50});

  final double lat0, lng0, radius;

  static final double _sqrt3 = math.sqrt(3);
  double get _mxPerDegree => math.cos(lat0 * math.pi / 180) * 111320;
  static const double _myPerDegree = 110540;

  (double, double) _meters(LatLng p) => ((p.longitude - lng0) * _mxPerDegree, (p.latitude - lat0) * _myPerDegree);
  /// Punto a [mx] metros al este y [my] al norte del origen.
  LatLng point(double mx, double my) => LatLng(lat0 + my / _myPerDegree, lng0 + mx / _mxPerDegree);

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
    return point(mx, my);
  }

  List<LatLng> vertices(String key) {
    final (q, r) = parse(key);
    final (mx, my) = _centerMeters(q, r);
    return [
      for (var i = 0; i < 6; i++)
        point(mx + radius * math.cos((60 * i - 90) * math.pi / 180),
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

  /// Cuadritos con el centro dentro del polígono que pasa exactamente por
  /// [points]. `null` si el polígono es demasiado grande.
  Set<String>? fill(List<LatLng> points, {int limit = 40000}) {
    final found = <String>{};
    if (points.length < 3) return found;
    final poly = [for (final p in points) _meters(p)];
    final lats = points.map((p) => p.latitude), lngs = points.map((p) => p.longitude);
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

  // Vértices en una malla entera (x en √3·R/2, y en R/2), en el orden 60·i − 90 grados: así dos
  // cuadritos vecinos comparten lados exactos.
  static const _corners = [(0, -2), (1, -1), (1, 1), (0, 2), (-1, 1), (-1, -1)];
  static const _neighbors = [(1, -1), (1, 0), (0, 1), (-1, 1), (-1, 0), (0, -1)];

  /// La zona como polígonos rellenos, con sus huecos. Con [smooth] en 1 los dientes del panal
  /// quedan rectos; las zonas vecinas siguen compartiendo el borde.
  List<HexArea> areas(Set<String> cells, {double smooth = 0}) {
    // Solo los lados que no comparten dos cuadritos.
    final edges = <((int, int), (int, int))>{};
    for (final k in cells) {
      final (q, r) = parse(k);
      (int, int) v(int i) => (2 * q + r + _corners[i % 6].$1, 3 * r + _corners[i % 6].$2);
      for (var i = 0; i < 6; i++) {
        if (!edges.remove((v(i + 1), v(i)))) edges.add((v(i), v(i + 1)));
      }
    }
    final next = {for (final (a, b) in edges) a: b};
    final outers = <(List<(int, int)>, int, List<List<(int, int)>>)>[];
    final holes = <List<(int, int)>>[];
    while (next.isNotEmpty) {
      final start = next.keys.first;
      final loop = [start];
      var at = next.remove(start);
      while (at != null && at != start) {
        loop.add(at);
        at = next.remove(at);
      }
      var area = 0;
      for (var i = 0; i < loop.length; i++) {
        final a = loop[i], b = loop[(i + 1) % loop.length];
        area += a.$1 * b.$2 - b.$1 * a.$2;
      }
      area > 0 ? outers.add((loop, area, [])) : holes.add(loop);
    }
    outers.sort((a, b) => a.$2.compareTo(b.$2));
    for (final hole in holes) {
      // La vuelta exterior más chica que lo contiene.
      for (final outer in outers) {
        if (_inside(hole.first, outer.$1)) {
          outer.$3.add(hole);
          break;
        }
      }
    }
    List<LatLng> ring(List<(int, int)> loop) {
      final n = loop.length;
      return [
        for (var i = 0; i < n; i++)
          () {
            final v = loop[i], a = loop[(i + n - 1) % n], b = loop[(i + 1) % n];
            final x = v.$1 + smooth * ((a.$1 + b.$1) / 2 - v.$1) / 2;
            final y = v.$2 + smooth * ((a.$2 + b.$2) / 2 - v.$2) / 2;
            return point(x * radius * _sqrt3 / 2, y * radius / 2);
          }(),
      ];
    }

    return [
      for (final (outer, _, inner) in outers) (outer: ring(outer), holes: [for (final h in inner) ring(h)]),
    ];
  }

  static bool _inside((int, int) p, List<(int, int)> loop) {
    var inside = false;
    for (var i = 0, j = loop.length - 1; i < loop.length; j = i++) {
      final a = loop[i], b = loop[j];
      if ((a.$2 > p.$2) != (b.$2 > p.$2) && p.$1 < (b.$1 - a.$1) * (p.$2 - a.$2) / (b.$2 - a.$2) + a.$1) {
        inside = !inside;
      }
    }
    return inside;
  }

  /// Sitios para la etiqueta, el mejor primero: los cuadritos más lejos del borde (y entre ellos,
  /// los más cercanos al medio). Siempre son de la zona.
  List<String> interior(Set<String> cells) {
    if (cells.isEmpty) return const [];
    Iterable<String> around(String k) {
      final (q, r) = parse(k);
      return _neighbors.map((n) => keyOf(q + n.$1, r + n.$2));
    }

    final depth = <String, int>{
      for (final k in cells)
        if (!around(k).every(cells.contains)) k: 0,
    };
    var edge = depth.keys.toList();
    while (edge.isNotEmpty) {
      final next = <String>[];
      for (final k in edge) {
        for (final n in around(k)) {
          if (cells.contains(n) && !depth.containsKey(n)) {
            depth[n] = depth[k]! + 1;
            next.add(n);
          }
        }
      }
      edge = next;
    }
    var mq = 0.0, mr = 0.0;
    for (final k in cells) {
      final (q, r) = parse(k);
      mq += q / cells.length;
      mr += r / cells.length;
    }
    double far(String k) {
      final (q, r) = parse(k);
      final dq = q - mq, dr = r - mr;
      return dq * dq + dq * dr + dr * dr;
    }

    return cells.toList()
      ..sort((a, b) {
        final d = depth[b]!.compareTo(depth[a]!);
        return d != 0 ? d : far(a).compareTo(far(b));
      });
  }

  /// Lado mayor del grupo, en metros.
  double extent(Set<String> cells) {
    var minX = double.infinity, minY = double.infinity, maxX = -double.infinity, maxY = -double.infinity;
    for (final k in cells) {
      final (q, r) = parse(k);
      final (x, y) = _centerMeters(q, r);
      minX = math.min(minX, x);
      maxX = math.max(maxX, x);
      minY = math.min(minY, y);
      maxY = math.max(maxY, y);
    }
    return cells.isEmpty ? 0 : math.max(maxX - minX + _sqrt3 * radius, maxY - minY + 2 * radius);
  }
}

/// Polígono de una zona: borde exterior y huecos.
typedef HexArea = ({List<LatLng> outer, List<List<LatLng>> holes});
