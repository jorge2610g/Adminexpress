import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import 'supabase_client.dart';

typedef AdminMapPlace = ({String label, double lat, double lng});

/// Único punto del panel que habla con el proveedor de mapas (Mapbox).
///
/// El token público (pk.) llega al compilar con `--dart-define`; nunca se
/// guarda en Git.
class AdminMapProvider {
  AdminMapProvider._();

  static const String _token = String.fromEnvironment('MAPBOX_PUBLIC_TOKEN');

  static bool get configured => _token.trim().startsWith('pk.');

  static String get tileUrl =>
      'https://api.mapbox.com/styles/v1/mapbox/streets-v12/tiles/512/{z}/{x}/{y}{r}'
      '?access_token=${Uri.encodeQueryComponent(configured ? _token.trim() : '')}';

  // ── Dirección ──

  /// Busca una dirección o lugar cerca de [near]. Lanza una excepción si
  /// Mapbox no responde; devuelve una lista vacía si no hay resultados.
  static Future<List<AdminMapPlace>> searchPlaces({
    required String query,
    String countryCode = '',
    LatLng? near,
    http.Client? client,
  }) async {
    if (!configured) throw StateError('Mapbox sin configurar');
    // Search Box conoce los lugares reales de cada ciudad; el geocodificador
    // clásico queda como segunda opción, igual que en la app.
    Object? failure;
    for (final uri in searchUris(
      query: query,
      token: _token.trim(),
      countryCode: countryCode,
      near: near,
    )) {
      try {
        final request = client == null ? http.get(uri) : client.get(uri);
        final response = await request.timeout(const Duration(seconds: 6));
        if (response.statusCode != 200) {
          failure = StateError('Mapbox respondió ${response.statusCode}');
          continue;
        }
        final places = parsePlaces(jsonDecode(response.body));
        if (places.isNotEmpty) return places;
      } catch (error) {
        failure = error;
      }
    }
    if (failure != null) throw failure;
    return const [];
  }

  static List<Uri> searchUris({
    required String query,
    required String token,
    String countryCode = '',
    LatLng? near,
  }) {
    final common = <String, String>{
      'access_token': token,
      'language': 'es',
      'limit': '5',
      if (countryCode.trim().length == 2)
        'country': countryCode.trim().toLowerCase(),
      if (near != null) 'proximity': '${near.longitude},${near.latitude}',
    };
    const area = 0.4;
    return [
      Uri.https('api.mapbox.com', '/search/searchbox/v1/forward', {
        ...common,
        'q': query,
        'types': 'poi,address,place,locality,neighborhood',
        if (near != null)
          'bbox': [
            near.longitude - area,
            near.latitude - area,
            near.longitude + area,
            near.latitude + area,
          ].join(','),
      }),
      Uri.parse('https://api.mapbox.com/geocoding/v5/mapbox.places/'
              '${Uri.encodeComponent(query.replaceAll(';', ' '))}.json')
          .replace(queryParameters: {
        ...common,
        'autocomplete': 'true',
        'types': 'address,poi,place,locality,neighborhood',
      }),
    ];
  }

  /// Lee las respuestas de Search Box y del geocodificador clásico.
  static List<AdminMapPlace> parsePlaces(Object? decoded) {
    final features = decoded is Map ? decoded['features'] : null;
    if (features is! List) return const [];
    final places = <AdminMapPlace>[];
    final seen = <String>{};
    for (final feature in features.whereType<Map>()) {
      final geometry = feature['geometry'];
      final point = _latLng(feature['center'] ??
          (geometry is Map ? geometry['coordinates'] : null));
      if (point == null) continue;
      var label = feature['place_name']?.toString().trim() ?? '';
      final properties = feature['properties'];
      if (label.isEmpty && properties is Map) {
        final name = properties['name']?.toString().trim() ?? '';
        final rest =
            (properties['full_address'] ?? properties['place_formatted'])
                    ?.toString()
                    .trim() ??
                '';
        label = rest.isEmpty
            ? name
            : (name.isEmpty || rest.startsWith(name) ? rest : '$name, $rest');
      }
      if (label.isEmpty || !seen.add(label)) continue;
      places.add((label: label, lat: point.latitude, lng: point.longitude));
    }
    return places;
  }

  // ── Ruta ──

  /// Ruta por calles entre dos puntos. Si Mapbox no responde, devuelve la línea
  /// recta para que el mapa siga siendo útil.
  static Future<List<LatLng>> route(LatLng from, LatLng to) async {
    final fallback = <LatLng>[from, to];
    if (!configured) return fallback;
    try {
      final uri = Uri.parse(
        'https://api.mapbox.com/directions/v5/mapbox/driving-traffic/'
        '${from.longitude},${from.latitude};${to.longitude},${to.latitude}',
      ).replace(queryParameters: {
        'overview': 'full',
        'geometries': 'geojson',
        'steps': 'false',
        'access_token': _token.trim(),
      });
      AdminMapUsage.addDirections();
      final response = await http.get(uri).timeout(const Duration(seconds: 5));
      if (response.statusCode != 200) return fallback;
      final points = parseRoute(jsonDecode(response.body));
      return points.length >= 2 ? points : fallback;
    } catch (_) {
      return fallback;
    }
  }

  static List<LatLng> parseRoute(Object? decoded) {
    final routes = decoded is Map ? decoded['routes'] : null;
    if (routes is! List || routes.isEmpty || routes.first is! Map) {
      return const [];
    }
    final geometry = (routes.first as Map)['geometry'];
    final coordinates = geometry is Map ? geometry['coordinates'] : null;
    if (coordinates is! List) return const [];
    return coordinates.map(_latLng).whereType<LatLng>().toList();
  }

  /// Mapbox entrega siempre `[longitud, latitud]`.
  static LatLng? _latLng(Object? raw) {
    if (raw is! List || raw.length < 2) return null;
    final lng = double.tryParse(raw[0].toString());
    final lat = double.tryParse(raw[1].toString());
    if (lat == null || lng == null || !lat.isFinite || !lng.isFinite) {
      return null;
    }
    if (lat < -90 || lat > 90 || lng < -180 || lng > 180) return null;
    return LatLng(lat, lng);
  }
}

/// Suma el consumo del panel al mismo contador mensual de Mapbox que usa la
/// app, en lotes para no hacer una llamada por tesela.
class AdminMapUsage {
  AdminMapUsage._();

  static int _directions = 0;
  static int _tiles = 0;
  static Timer? _timer;

  static void addDirections() {
    _directions++;
    _schedule();
  }

  static void addTile() {
    _tiles++;
    _schedule();
  }

  static void _schedule() =>
      _timer ??= Timer(const Duration(seconds: 15), _flush);

  static Future<void> _flush() async {
    _timer = null;
    // El servidor acepta como máximo 20 rutas y 250 teselas por llamada.
    final directions = _directions.clamp(0, 20);
    final tiles = _tiles.clamp(0, 250);
    _directions -= directions;
    _tiles -= tiles;
    try {
      await supabase.rpc('record_mapbox_usage', params: {
        'p_directions_units': directions,
        'p_static_tiles_units': tiles,
      });
    } catch (_) {
      // Es solo un contador: un fallo no debe afectar al mapa.
    }
    if (_directions > 0 || _tiles > 0) _schedule();
  }
}

class _CountingTileProvider extends NetworkTileProvider {
  @override
  ImageProvider getImageWithCancelLoadingSupport(
    TileCoordinates coordinates,
    TileLayer options,
    Future<void> cancelLoading,
  ) {
    AdminMapUsage.addTile();
    return super
        .getImageWithCancelLoadingSupport(coordinates, options, cancelLoading);
  }
}

/// Fondo de mapa del panel. Va primero en `FlutterMap.children`.
class AdminMapTiles extends StatefulWidget {
  const AdminMapTiles({super.key});

  @override
  State<AdminMapTiles> createState() => _AdminMapTilesState();
}

class _AdminMapTilesState extends State<AdminMapTiles> {
  // TileLayer cierra el proveedor al desmontarse.
  final _provider = _CountingTileProvider();

  @override
  Widget build(BuildContext context) {
    if (!AdminMapProvider.configured) {
      return const ColoredBox(
        color: Color(0xFFF1F3F6),
        child: Center(child: Text('Mapa no disponible: falta configurar Mapbox.')),
      );
    }
    return TileLayer(
      urlTemplate: AdminMapProvider.tileUrl,
      tileProvider: _provider,
      tileDimension: 512,
      zoomOffset: -1,
      maxNativeZoom: 22,
      retinaMode: MediaQuery.devicePixelRatioOf(context) >= 1.5,
      userAgentPackageName: 'com.express.delivery.admin',
    );
  }
}

/// Créditos que exige Mapbox. Va último en `FlutterMap.children`.
class AdminMapAttribution extends StatelessWidget {
  const AdminMapAttribution({super.key});

  static void _open(String url) =>
      unawaited(launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication));

  static void _openMapbox() => _open('https://www.mapbox.com/about/maps');

  @override
  Widget build(BuildContext context) {
    return RichAttributionWidget(
      permanentHeight: 34,
      attributions: [
        LogoSourceAttribution(
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            child: Image.network(
              'https://cdn.prod.website-files.com/'
              '6050a76fa6a633d5d54ae714/'
              '657a891ba7274ba4f8b3a168_img-main-logo.png',
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Text('Mapbox'),
            ),
          ),
          height: 30,
          tooltip: 'Mapbox',
          onTap: _openMapbox,
        ),
        const TextSourceAttribution('Mapbox', onTap: _openMapbox),
        // Mapbox usa datos de OpenStreetMap y obliga a citarlo.
        TextSourceAttribution(
          'OpenStreetMap',
          onTap: () => _open('https://www.openstreetmap.org/copyright'),
        ),
        TextSourceAttribution(
          'Mejorar este mapa',
          prependCopyright: false,
          onTap: () => _open('https://apps.mapbox.com/feedback/'),
        ),
      ],
    );
  }
}
