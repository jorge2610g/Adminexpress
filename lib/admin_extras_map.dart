import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'admin_extras_geometry.dart';
import 'admin_extras_model.dart';
import 'core/admin_map_tiles.dart';
import 'core/admin_controls.dart';
import 'core/admin_ui.dart';

/// El barrio que se está dibujando o corrigiendo.
class ExtrasDraft {
  ExtrasDraft.create(this.id, this.name)
      : points = [],
        editing = false;
  ExtrasDraft.edit(ExtrasPlace place)
      : id = place.id,
        name = place.name,
        points = place.points,
        editing = true;

  final String id;
  final String name;

  /// Falso al dibujar uno nuevo (los toques agregan al final).
  final bool editing;
  List<LatLng> points;
  int? picked;
  final _history = <List<LatLng>>[];

  bool get canUndo => _history.isNotEmpty;

  void remember() {
    _history.add(points);
    if (_history.length > 60) _history.removeAt(0);
  }

  void undo() {
    points = _history.removeLast();
    picked = null;
  }

  /// Pone [p] en la posición [at]; no entra si repite al vecino.
  void insert(int at, LatLng p) {
    if (points.isNotEmpty && (points[(at - 1) % points.length] == p || points[at % points.length] == p)) return;
    remember();
    points = [...points]..insert(at, p);
  }

  void set(int i, LatLng p) => points = [...points]..[i] = p;

  void move(int i, LatLng p) {
    remember();
    set(i, p);
    picked = null;
  }

  void removePicked() {
    final i = picked;
    if (i == null) return;
    remember();
    points = [...points]..removeAt(i);
    picked = null;
  }
}

// El panel solo tiene tema claro: mosaicos de siempre, barrios en azul con halo blanco.
const extrasBlue = adminUiBlue;
const _ink = Color(0xFF0B2A5B);

/// Relleno por nivel: a más adicional, azul más intenso.
const _fills = [Color(0x0A2563EB), Color(0x262563EB), Color(0x3D2563EB), Color(0x542563EB)];

const _still = [(0, 0)];
const _nudges = [(0, 0), (0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (-1, -1)];

/// Halo blanco alrededor de las letras del mapa.
final _halo = [
  for (final o in [Offset(-1.6, 0), Offset(1.6, 0), Offset(0, -1.6), Offset(0, 1.6),
    Offset(-1.1, -1.1), Offset(1.1, -1.1), Offset(-1.1, 1.1), Offset(1.1, 1.1)])
    Shadow(color: Colors.white, offset: o, blurRadius: .6),
];

/// 0 sin adicional; 1 a 3 según cuánto paga.
int extrasLevel(num? amount, String currency) {
  if (amount == null) return 0;
  final (low, mid) = currency == 'CLP' ? (300, 500) : (1, 2);
  return amount <= low
      ? 1
      : amount <= mid
          ? 2
          : 3;
}

/// Mapa con los barrios. Con [draft] dibuja o corrige un contorno.
class ExtrasMap extends StatefulWidget {
  const ExtrasMap({
    super.key,
    required this.places,
    required this.currency,
    required this.center,
    required this.controller,
    required this.height,
    required this.onPlace,
    this.amounts = const {},
    this.labels = const {},
    this.selected,
    this.draft,
    this.onDraft,
    this.onClose,
    this.tiles,
  });

  final List<ExtrasPlace> places;
  final String currency;
  final LatLng center;
  final MapController controller;
  final double height;

  /// Barrio tocado, o `null` si se tocó fuera.
  final ValueChanged<String?> onPlace;
  final Map<String, num> amounts;

  /// Texto del monto de cada barrio.
  final Map<String, String> labels;
  final String? selected;
  final ExtrasDraft? draft;

  /// El contorno cambió.
  final VoidCallback? onDraft;

  /// Se tocó el primer punto de un dibujo nuevo.
  final VoidCallback? onClose;
  final Widget? tiles;

  @override
  State<ExtrasMap> createState() => _ExtrasMapState();
}

class _ExtrasMapState extends State<ExtrasMap> {
  /// Dedo puesto sobre un punto: dónde empezó, dónde está el punto y si ya se arrastra.
  Offset? _from, _at;
  bool _moving = false;

  void _down(PointerDownEvent e, int i) {
    _from = e.position;
    _at = widget.controller.camera.latLngToScreenOffset(widget.draft!.points[i]);
    _moving = false;
  }

  void _move(PointerMoveEvent e, int i) {
    final draft = widget.draft, from = _from;
    if (draft == null || from == null || i >= draft.points.length) return;
    if (!_moving) {
      if ((e.position - from).distance < 6) return;
      _moving = true;
      draft.remember();
      draft.picked = i;
    }
    draft.set(i, _snap(widget.controller.camera, _at! + (e.position - from)));
    widget.onDraft!();
  }

  void _up(int i) {
    final draft = widget.draft;
    if (draft == null || _from == null) return;
    _from = null;
    if (_moving) {
      draft.picked = null;
    } else if (!draft.editing && i == 0 && draft.points.length >= extrasMinPoints && draft.picked == null) {
      widget.onClose?.call();
      return;
    } else {
      draft.picked = draft.picked == i ? null : i;
    }
    widget.onDraft!();
  }

  /// Se pega a un punto o a un borde de los barrios vecinos, para que compartan borde.
  LatLng _snap(MapCamera camera, Offset at) {
    final others = [for (final p in widget.places) if (p.id != widget.draft!.id) p.points];
    Offset screen(LatLng p) => camera.latLngToScreenOffset(p);
    LatLng? vertex;
    var best = 14.0;
    for (final ring in others) {
      for (final p in ring) {
        final d = (screen(p) - at).distance;
        if (d < best) {
          best = d;
          vertex = p;
        }
      }
    }
    if (vertex != null) return vertex;
    Offset? edge;
    best = 10;
    for (final ring in others) {
      for (var i = 0; i < ring.length; i++) {
        final on = extrasOnSegment(at, screen(ring[i]), screen(ring[(i + 1) % ring.length]));
        if ((on - at).distance < best) {
          best = (on - at).distance;
          edge = on;
        }
      }
    }
    return extrasRound(camera.screenOffsetToLatLng(edge ?? at));
  }

  void _tap(LatLng point) {
    final draft = widget.draft;
    if (draft == null) {
      for (final p in widget.places) {
        if (extrasContains(p.points, point)) return widget.onPlace(p.id);
      }
      return widget.onPlace(null);
    }
    if (widget.onDraft == null) return;
    final camera = widget.controller.camera;
    final at = camera.latLngToScreenOffset(point);
    final snapped = _snap(camera, at);
    final n = draft.points.length;
    if (draft.picked != null) {
      draft.move(draft.picked!, snapped);
    } else if (!draft.editing || n < 2) {
      if (n >= extrasMaxPoints) return;
      draft.insert(n, snapped);
    } else {
      // Al corregir, el punto entra en el lado más cercano al toque.
      var side = 0;
      var best = double.infinity;
      for (var i = 0; i < n; i++) {
        final d = (extrasOnSegment(at, camera.latLngToScreenOffset(draft.points[i]),
                    camera.latLngToScreenOffset(draft.points[(i + 1) % n])) -
                at)
            .distance;
        if (d < best) {
          best = d;
          side = i;
        }
      }
      if (n >= extrasMaxPoints) return;
      draft.insert(side + 1, snapped);
    }
    widget.onDraft!();
  }

  @override
  Widget build(BuildContext context) {
    final all = [for (final p in widget.places) ...p.points];
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: widget.height,
        child: FlutterMap(
          mapController: widget.controller,
          options: MapOptions(
            initialCenter: widget.center,
            initialZoom: 13.5,
            initialCameraFit: all.length < 3
                ? null
                : CameraFit.coordinates(coordinates: all, padding: const EdgeInsets.all(28), maxZoom: 16),
            // Sin doble toque: cada toque marca al instante.
            interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate & ~InteractiveFlag.doubleTapZoom),
            onTap: (_, point) => _tap(point),
          ),
          children: [
            widget.tiles ?? const AdminMapTiles(),
            Builder(builder: _layers),
            Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  _zoom(Icons.add_rounded, 'Acercar el mapa', 1),
                  const SizedBox(height: 6),
                  _zoom(Icons.remove_rounded, 'Alejar el mapa', -1),
                ]),
              ),
            ),
            const AdminMapAttribution(),
          ],
        ),
      ),
    );
  }

  Widget _zoom(IconData icon, String tooltip, int way) => IconButton.filled(
        tooltip: tooltip,
        style: IconButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFF0F172A)),
        visualDensity: VisualDensity.compact,
        onPressed: () {
          final camera = widget.controller.camera;
          widget.controller.move(camera.center, camera.zoom + way);
        },
        icon: Icon(icon, size: 20),
      );

  Widget _layers(BuildContext context) {
    final camera = MapCamera.of(context);
    final draft = widget.draft;
    final shown = [for (final p in widget.places) if (p.id != draft?.id && p.points.length > 2) p];
    final points = draft?.points ?? const <LatLng>[];
    return Stack(children: [
      PolygonLayer(key: const ValueKey('extras-places'), simplificationTolerance: 0, polygons: [
        for (final p in shown)
          Polygon(points: p.points, color: _fills[draft != null ? 0 : extrasLevel(widget.amounts[p.id], widget.currency)]),
      ]),
      // Primero todos los halos y encima todos los bordes: un borde compartido no se tapa.
      for (final halo in [true, false])
        PolylineLayer(simplificationTolerance: 0, polylines: [
          for (final p in shown)
            Polyline(
              points: [...p.points, p.points.first],
              color: halo ? Colors.white : extrasBlue,
              strokeWidth: (p.id == widget.selected ? 4 : 1.8) + (halo ? 3 : 0),
              strokeJoin: StrokeJoin.round,
            ),
        ]),
      if (points.length > 2)
        PolygonLayer(key: const ValueKey('extras-draft'), simplificationTolerance: 0, polygons: [
          Polygon(points: points, color: const Color(0x59F59E0B)),
        ]),
      if (points.length > 1)
        PolylineLayer(simplificationTolerance: 0, polylines: [
          Polyline(
              points: draft!.editing ? [...points, points.first] : points,
              color: adminUiInk,
              strokeWidth: 2.5,
              borderColor: Colors.white,
              borderStrokeWidth: 1.5),
          // El lado que falta para cerrar.
          if (!draft.editing && points.length > 2)
            Polyline(
                points: [points.last, points.first],
                color: adminUiInk,
                strokeWidth: 2.5,
                pattern: StrokePattern.dashed(segments: const [6, 5])),
        ]),
      if (draft == null) MarkerLayer(markers: _labels(camera, shown)),
      if (draft != null && widget.onDraft != null) MarkerLayer(markers: _handles(camera, draft)),
    ]);
  }

  List<Marker> _handles(MapCamera camera, ExtrasDraft draft) {
    final points = draft.points;
    // Con muchos puntos juntos solo salen los separados; al acercar aparecen todos.
    final shown = <int>[];
    Offset? last;
    for (var i = 0; i < points.length; i++) {
      final at = camera.latLngToScreenOffset(points[i]);
      if (i == draft.picked || last == null || (at - last).distance >= 22) {
        shown.add(i);
        last = at;
      }
    }
    return [
      if (draft.editing)
        for (var i = 0; i < points.length; i++)
          if ((camera.latLngToScreenOffset(points[i]) -
                      camera.latLngToScreenOffset(points[(i + 1) % points.length]))
                  .distance >
              44)
            Marker(
              point: LatLng((points[i].latitude + points[(i + 1) % points.length].latitude) / 2,
                  (points[i].longitude + points[(i + 1) % points.length].longitude) / 2),
              width: 22,
              height: 22,
              child: GestureDetector(
                key: ValueKey('extras-mid-$i'),
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  final a = points[i], b = points[(i + 1) % points.length];
                  draft.insert(
                      i + 1, extrasRound(LatLng((a.latitude + b.latitude) / 2, (a.longitude + b.longitude) / 2)));
                  draft.picked = i + 1;
                  widget.onDraft!();
                },
                child: const Center(child: _Dot(size: 9, color: Colors.white, border: Color(0xFF0B1F4D))),
              ),
            ),
      for (final i in shown)
        Marker(
          point: points[i],
          width: 32,
          height: 32,
          child: Semantics(
            button: true,
            label: 'Punto ${i + 1}',
            onTap: () {
              draft.picked = draft.picked == i ? null : i;
              widget.onDraft!();
            },
            // El punto se queda con el gesto: ni el mapa ni la página se mueven al arrastrarlo.
            child: RawGestureDetector(
              key: ValueKey('extras-point-$i'),
              behavior: HitTestBehavior.opaque,
              gestures: {
                EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                    EagerGestureRecognizer.new, (_) {}),
              },
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (e) => _down(e, i),
                onPointerMove: (e) => _move(e, i),
                onPointerUp: (_) => _up(i),
                onPointerCancel: (_) => _from = null,
                child: Center(
                  child: _Dot(
                      size: draft.picked == i ? 19 : 14,
                      color: draft.picked == i ? const Color(0xFFF59E0B) : const Color(0xFF0B1F4D),
                      border: Colors.white),
                ),
              ),
            ),
          ),
        ),
    ];
  }

  /// Monto en blanco dentro de su barrio y el nombre debajo, sin pisarse.
  List<Marker> _labels(MapCamera camera, List<ExtrasPlace> shown) {
    double size(ExtrasPlace p) {
      final box = LatLngBounds.fromPoints(p.points);
      final d = camera.latLngToScreenOffset(box.northEast) - camera.latLngToScreenOffset(box.southWest);
      return math.max(d.dx.abs(), d.dy.abs());
    }

    final order = [...shown]
      ..sort((a, b) => (widget.amounts[b.id] ?? 0).compareTo(widget.amounts[a.id] ?? 0));
    final taken = <Rect>[];
    final markers = <Marker>[];
    for (final p in order) {
      final amount = widget.labels[p.id];
      if (size(p) < (amount == null ? 56 : 24)) continue;
      final spot = extrasLabelSpot(p.points);
      final width = amount == null ? 76.0 : 86.0, height = amount == null ? 16.0 : 36.0;
      // Si choca con otro, un rótulo con monto se corre un poco antes de omitirse.
      final center = camera.latLngToScreenOffset(spot);
      Rect? free;
      for (final (dx, dy) in amount == null ? _still : _nudges) {
        final rect = Rect.fromCenter(
            center: center + Offset(dx * width * .6, dy * height * .8), width: width - 10, height: height - 4);
        if (!taken.any(rect.overlaps)) {
          free = rect;
          break;
        }
      }
      if (free == null) continue;
      taken.add(free);
      markers.add(Marker(
        point: camera.screenOffsetToLatLng(free.center),
        width: width,
        height: 44,
        child: GestureDetector(
          key: ValueKey('extras-label-${p.id}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.onPlace(p.id),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (amount != null)
              SizedBox(
                height: 21,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: ShapeDecoration(
                        color: adminUiBlue, shape: StadiumBorder(side: BorderSide(color: Colors.white, width: 1.5))),
                    child: Text(amount,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white)),
                  ),
                ),
              ),
            Text(p.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: _ink, shadows: _halo)),
          ]),
        ),
      ));
    }
    return markers;
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.size, required this.color, required this.border});

  final double size;
  final Color color, border;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: border, width: 2.2)),
      );
}
