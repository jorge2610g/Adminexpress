import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

/// Mapa para dibujar un perímetro tocando punto por punto.
class AdminPolygonEditor extends StatelessWidget {
  final List<LatLng> points;
  final Color tone;
  final String title;
  final LatLng? initialCenter;
  final ValueChanged<LatLng> onAdd;
  final VoidCallback onUndo;
  final VoidCallback onClear;

  const AdminPolygonEditor({
    super.key,
    required this.points,
    required this.tone,
    required this.title,
    this.initialCenter,
    required this.onAdd,
    required this.onUndo,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final center = points.isNotEmpty
        ? points.first
        : initialCenter ?? const LatLng(-14.8333, -64.9000);
    return Container(
      height: 430,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFDDE3EC)),
      ),
      child: Stack(
        children: [
          FlutterMap(
            options: MapOptions(
              initialCenter: center,
              initialZoom: 13,
              onTap: (_, point) => onAdd(point),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.express.delivery.admin',
              ),
              if (points.length >= 3)
                PolygonLayer(
                  polygons: [
                    Polygon(
                      points: points,
                      color: tone.withOpacity(.16),
                      borderColor: tone,
                      borderStrokeWidth: 3,
                    ),
                  ],
                )
              else if (points.length >= 2)
                PolylineLayer(
                  polylines: [
                    Polyline(points: points, color: tone, strokeWidth: 3),
                  ],
                ),
              if (points.isNotEmpty)
                MarkerLayer(
                  markers: [
                    for (var i = 0; i < points.length; i++)
                      Marker(
                        point: points[i],
                        width: 24,
                        height: 24,
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: tone,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: Text(
                            (i + 1).toString(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 8,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              const RichAttributionWidget(
                attributions: [TextSourceAttribution('OpenStreetMap contributors')],
              ),
            ],
          ),
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(.95),
                borderRadius: BorderRadius.circular(11),
                boxShadow: const [
                  BoxShadow(color: Color(0x1A101828), blurRadius: 12, offset: Offset(0, 4)),
                ],
              ),
              child: Row(
                children: [
                  Icon(Icons.touch_app_rounded, color: tone, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title + ' · ' + points.length.toString() + ' puntos',
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: points.isEmpty ? null : onUndo,
                    icon: const Icon(Icons.undo_rounded, size: 16),
                    label: const Text('Deshacer'),
                  ),
                  TextButton.icon(
                    onPressed: points.isEmpty ? null : onClear,
                    icon: const Icon(Icons.delete_sweep_outlined, size: 16),
                    label: const Text('Limpiar'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
