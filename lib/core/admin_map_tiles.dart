import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

const _buildToken = String.fromEnvironment('MAPBOX_PUBLIC_TOKEN');

/// Solo para pruebas: simula la compilación con o sin token.
@visibleForTesting
String? adminMapTokenOverride;

String get _token => (adminMapTokenOverride ?? _buildToken).trim();

/// Con un token público (pk.) el panel usa Mapbox; sin él, OpenStreetMap.
bool get adminMapUsesMapbox => _token.startsWith('pk.');

/// Fondo de todos los mapas del panel: el mismo estilo de Mapbox que la app.
class AdminMapTiles extends StatelessWidget {
  const AdminMapTiles({super.key});

  @override
  Widget build(BuildContext context) {
    final mapbox = adminMapUsesMapbox;
    return TileLayer(
      urlTemplate: mapbox
          ? 'https://api.mapbox.com/styles/v1/mapbox/streets-v12/tiles/512/{z}/{x}/{y}{r}'
              '?access_token=${Uri.encodeQueryComponent(_token)}'
          : 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      tileDimension: mapbox ? 512 : 256,
      zoomOffset: mapbox ? -1 : 0,
      retinaMode: mapbox && MediaQuery.devicePixelRatioOf(context) >= 1.5,
      maxNativeZoom: mapbox ? 22 : 19,
      userAgentPackageName: 'com.express.delivery.admin',
    );
  }
}
