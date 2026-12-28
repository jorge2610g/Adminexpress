import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import 'admin_services_model.dart';
import 'core/admin_controls.dart';
import 'core/admin_map_tiles.dart';
import 'core/supabase_client.dart';

// «Mapa del viaje» de la ficha, en viajes, envíos y pedidos terminados o cancelados.

LatLng? servicePoint(Object? lat, Object? lng) {
  final a = lat is num ? lat.toDouble() : double.tryParse(svText(lat)), b = lng is num ? lng.toDouble() : double.tryParse(svText(lng));
  if (a == null || b == null || a.abs() > 90 || b.abs() > 180 || (a == 0 && b == 0)) return null;
  return LatLng(a, b);
}

const _way = Color(0xFFF59E0B), _plan = Color(0xFF94A3B8);

String serviceMeters(double meters) => meters < 950
    ? '${(meters / 10).round() * 10} m'
    : '${(meters / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';

double _between(LatLng a, LatLng b) => const Distance(roundResult: false).as(LengthUnit.Meter, a, b);

/// Largo de un recorrido sin sumar el temblor del GPS cuando la moto está quieta.
double serviceTrackLength(List<LatLng> points) {
  if (points.isEmpty) return 0;
  var total = 0.0, last = points.first;
  for (final p in points.skip(1)) {
    final step = _between(last, p);
    if (step < 12) continue;
    total += step;
    last = p;
  }
  return total;
}

/// Lo que responde `admin_service_track_v1`, junto con los puntos de la ficha.
class ServiceTrack {
  final ServiceRow row;
  final LatLng? pickup, drop, device;
  final List<LatLng> toPickup, ride;
  final DateTime? lastAt, acceptedAt, startedAt, endedAt;
  final String endedBy;

  ServiceTrack._(this.row, this.pickup, this.drop, this.device, this.toPickup, this.ride, this.lastAt, this.acceptedAt, this.startedAt,
      this.endedAt, this.endedBy);

  factory ServiceTrack.of(ServiceRow row, Object? raw) {
    final data = raw is Map ? raw : const {}, points = row['points'] is Map ? row['points'] as Map : const {};
    final device = data['device'] is Map ? data['device'] as Map : const {};
    final toPickup = <LatLng>[], ride = <LatLng>[];
    num? last;
    for (final p in data['path'] is List ? data['path'] as List : const []) {
      if (p is! List || p.length < 4) continue;
      final at = servicePoint(p[0], p[1]);
      if (at == null) continue;
      (p[2] == 0 ? toPickup : ride).add(at);
      if (p[3] is num) last = p[3] as num;
    }
    // Todo con el reloj de la ciudad, como el resto de la ficha.
    DateTime? date(String key) => serviceDate(data[key]);
    final lastAt = last == null ? null : serviceDate(DateTime.fromMillisecondsSinceEpoch(last.toInt() * 1000, isUtc: true).toIso8601String());
    return ServiceTrack._(row, servicePoint(points['pickup_lat'], points['pickup_lng']), servicePoint(points['drop_lat'], points['drop_lng']),
        servicePoint(device['lat'], device['lng']), toPickup, ride, lastAt, date('accepted_at'), date('started_at'), date('ended_at'),
        svText(data['ended_by']));
  }

  bool get finished => row['state'] == 'fin';
  bool get hasPath => toPickup.isNotEmpty || ride.isNotEmpty;
  LatLng? get start => toPickup.firstOrNull ?? ride.firstOrNull;
  LatLng? get end => ride.lastOrNull ?? toPickup.lastOrNull;

  /// El último punto es de cuando terminó; si es más viejo, no se puede decir que fue «aquí».
  bool get endIsExact => lastAt != null && endedAt != null && endedAt!.difference(lastAt!).inSeconds.abs() <= 180;
  String get endLabel => !endIsExact ? 'Última ubicación'
      : finished ? 'Terminó aquí' : endedBy == 'driver' ? 'Canceló aquí' : 'Aquí estaba al cancelarse';

  List<(String, String)> facts([double? planned]) {
    final customer = serviceIsRide(row) ? 'pasajero' : 'cliente', driver = svText(row['driver_name']);
    final a = pickup, b = drop, e = end, phone = device;
    String from(LatLng at, LatLng? to, String name) => to == null ? '' : 'a ${serviceMeters(_between(at, to))} $name';
    String join(List<String> xs) => xs.where((x) => x.isNotEmpty).join(' · ');
    String upper(String x) => x.isEmpty ? x : x[0].toUpperCase() + x.substring(1);
    final out = <(String, String)>[];
    if (finished) {
      if (startedAt != null) {
        out.add((serviceIsRide(row) ? 'Subió el pasajero' : 'Recogió',
            join([serviceClock(startedAt!), if (ride.isNotEmpty) from(ride.first, a, 'del punto de recogida')])));
      }
      if (endedAt != null) {
        out.add(('Terminó', join([serviceClock(endedAt!), if (e != null && endIsExact) from(e, b, 'del destino')])));
      }
      if (ride.length > 1) out.add(('Recorrido real', serviceMeters(serviceTrackLength(ride))));
    } else {
      final who = switch (endedBy) {
        'driver' => driver.isEmpty ? upper(serviceWho(row)) : '$driver (${serviceWho(row)})',
        'customer' => svText(row['customer_name']).isEmpty ? upper(customer) : '${svText(row['customer_name'])} ($customer)',
        'admin' => 'El administrador',
        _ => '',
      };
      if (who.isNotEmpty) out.add(('Canceló', who));
      if (endedAt != null) {
        final minutes = acceptedAt == null ? null : endedAt!.difference(acceptedAt!).inMinutes;
        out.add(('Cuándo', join([serviceClock(endedAt!), if (minutes != null && minutes >= 0) '$minutes min después de tomarlo'])));
      }
      if (e != null) {
        out.add((endIsExact ? 'Dónde estaba el ${serviceWho(row)}' : 'Última ubicación del ${serviceWho(row)}',
            upper(join([ride.isEmpty ? from(e, a, 'del punto de recogida') : from(e, b, 'del destino'), if (!endIsExact) serviceClock(lastAt!)]))));
      }
      if (acceptedAt != null) {
        out.add(('En qué iba', startedAt == null ? (serviceIsRide(row) ? 'Antes de subir al pasajero' : 'Antes de recoger') : 'Con el ${serviceNoun(row)} en curso'));
      } else if (row['driver_id'] == null) {
        out.add((serviceWhoTitle(row), 'Nadie lo había tomado'));
      }
    }
    if (planned != null) out.add(('Ruta calculada', serviceMeters(planned)));
    if (toPickup.length > 1) out.add(('Fue a buscarlo', serviceMeters(serviceTrackLength(toPickup))));
    if (!finished && ride.length > 1) out.add(('Recorrió con el ${serviceNoun(row)}', serviceMeters(serviceTrackLength(ride))));
    if (row['kind'] == 'ride') {
      out.add(('Teléfono del $customer al pedir', phone == null ? 'No quedó guardado' : upper(from(phone, a, 'del punto de recogida'))));
    }
    return out;
  }
}

/// Carga el recorrido una vez (el viaje ya no cambia) y lo dibuja. [onExpand] abre el mapa grande.
class ServiceTrackCard extends StatefulWidget {
  final ServiceRow row;
  final String channel;
  final void Function(Widget child) onExpand;
  const ServiceTrackCard({super.key, required this.row, required this.channel, required this.onExpand});

  @override
  State<ServiceTrackCard> createState() => _ServiceTrackCardState();
}

class _ServiceTrackCardState extends State<ServiceTrackCard> {
  Object? raw;
  bool loading = true, failed = false;
  List<LatLng>? road;
  double? planned;

  @override
  void initState() {
    super.initState();
    _load();
    _loadRoad();
  }

  Future<void> _load() async {
    try {
      final value = await supabase.rpc('admin_service_track_v1', params: {'p_channel': widget.channel, 'p_id': widget.row['id']});
      if (mounted) setState(() { raw = value; loading = false; failed = value is! Map; });
    } catch (_) {
      if (mounted) setState(() { loading = false; failed = true; });
    }
  }

  /// Ruta por calles entre recogida y destino; si no responde queda la línea recta y no se dice el largo.
  Future<void> _loadRoad() async {
    final t = ServiceTrack.of(widget.row, null), a = t.pickup, b = t.drop;
    if (a == null || b == null) return;
    try {
      final res = await http.get(Uri.parse('https://router.project-osrm.org/route/v1/driving/'
          '${a.longitude},${a.latitude};${b.longitude},${b.latitude}?overview=full&geometries=geojson')).timeout(const Duration(seconds: 5));
      final route = ((jsonDecode(res.body) as Map)['routes'] as List).first as Map;
      final next = [for (final c in route['geometry']['coordinates'] as List) LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble())];
      if (mounted && next.length > 1) setState(() { road = next; planned = (route['distance'] as num?)?.toDouble(); });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final track = ServiceTrack.of(widget.row, raw);
    if (track.pickup == null && track.drop == null && !track.hasPath) {
      return Text(loading ? 'Cargando el recorrido…' : 'Este ${serviceNoun(widget.row)} no tiene ubicaciones guardadas.',
          style: const TextStyle(fontSize: 13, color: svGray));
    }
    const small = TextStyle(fontSize: 12.5, color: svGray);
    Widget view(double height) => ServiceTrackView(track: track, road: road, planned: planned, height: height, ready: !loading && !failed);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      view(250),
      if (loading)
        const Text('Cargando el recorrido…', style: small)
      else if (failed)
        Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
          const Text('No se pudo cargar el recorrido.', style: small),
          TextButton(onPressed: () { setState(() { loading = true; failed = false; }); _load(); }, child: const Text('Reintentar')),
        ])
      else if (widget.row['kind'] == 'ride' && widget.row['driver_id'] != null && !track.hasPath)
        Text('El recorrido del ${serviceWho(widget.row)} no quedó guardado. Se conserva 90 días.', style: small),
      const SizedBox(height: 10),
      Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          onPressed: () => widget.onExpand(view(470)),
          icon: const Icon(Icons.open_in_full_rounded, size: 17),
          label: const Text('Ver mapa grande'),
        ),
      ),
    ]);
  }
}

class ServiceTrackView extends StatelessWidget {
  final ServiceTrack track;
  final List<LatLng>? road;
  final double? planned;
  final double height;
  final bool ready;
  const ServiceTrackView({super.key, required this.track, this.road, this.planned, required this.height, this.ready = true});

  @override
  Widget build(BuildContext context) {
    final t = track, a = t.pickup, b = t.drop, e = t.end, start = t.start, phone = t.device;
    final color = serviceKindOf(t.row).color, exact = t.endIsExact, endColor = !exact ? svInk : t.finished ? svGreen : svRed;
    final all = [if (a != null) a, if (b != null) b, if (phone != null) phone, ...t.toPickup, ...t.ride];
    final originIcon = serviceHasMerchant(t.row) ? Icons.storefront_rounded : Icons.trip_origin_rounded;
    final endIcon = !exact ? Icons.two_wheeler_rounded : t.finished ? Icons.flag_rounded : Icons.close_rounded;
    Widget dot(IconData icon, Color c, double size) => Container(
          width: size, height: size,
          decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: size > 20 ? Border.all(color: Colors.white, width: 2.5) : null,
              boxShadow: size > 20 ? const [BoxShadow(color: Color(0x33000000), blurRadius: 6, offset: Offset(0, 2))] : null),
          child: Icon(icon, color: Colors.white, size: size / 2),
        );
    Marker pin(LatLng at, IconData icon, Color c) => Marker(point: at, width: 32, height: 32, child: dot(icon, c, 32));
    const label = TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF334155));
    Widget key(Widget mark, String text) =>
        Row(mainAxisSize: MainAxisSize.min, children: [mark, const SizedBox(width: 5), Flexible(child: Text(text, style: label))]);
    Widget line(Color c) => Container(width: 20, height: 4, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2)));
    final facts = ready ? t.facts(planned) : const <(String, String)>[];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        height: height,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(14)),
        child: FlutterMap(
          key: ValueKey(all.length),
          options: MapOptions(
            initialCenter: all.first,
            initialZoom: 15,
            initialCameraFit: all.toSet().length < 2 ? null
                : CameraFit.coordinates(coordinates: all, padding: const EdgeInsets.fromLTRB(38, 38, 38, 52), maxZoom: 17),
          ),
          children: [
            const AdminMapTiles(),
            PolylineLayer(polylines: [
              if (a != null && b != null) Polyline(points: road ?? [a, b], strokeWidth: 4, color: _plan, pattern: const StrokePattern.dotted()),
              if (t.toPickup.length > 1) Polyline(points: t.toPickup, strokeWidth: 5, color: _way),
              if (t.ride.length > 1) Polyline(points: t.ride, strokeWidth: 5, color: svBlue),
            ]),
            MarkerLayer(markers: [
              // Debajo de los puntos, para no tapar la recogida cuando está al lado.
              if (e != null)
                Marker(
                  point: e, width: 190, height: 24, alignment: const Alignment(0, 2.6),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(color: endColor, borderRadius: BorderRadius.circular(8)),
                      child: Text(t.endLabel, maxLines: 1, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
                    ),
                  ),
                ),
              if (a != null) pin(a, originIcon, color),
              if (b != null) pin(b, Icons.location_on_rounded, svRed),
              if (phone != null) pin(phone, Icons.person_rounded, svGreen),
              if (start != null && t.toPickup.isNotEmpty) pin(start, Icons.two_wheeler_rounded, svInk),
              if (e != null) pin(e, endIcon, endColor),
            ]),
            const AdminMapAttribution(),
          ],
        ),
      ),
      const SizedBox(height: 10),
      Wrap(spacing: 14, runSpacing: 8, children: [
        if (a != null) key(dot(originIcon, color, 18), 'Recogida'),
        if (b != null) key(dot(Icons.location_on_rounded, svRed, 18), 'Destino'),
        if (phone != null) key(dot(Icons.person_rounded, svGreen, 18), 'Teléfono del ${serviceIsRide(t.row) ? 'pasajero' : 'cliente'} al pedir'),
        if (t.toPickup.isNotEmpty) key(dot(Icons.two_wheeler_rounded, svInk, 18), '${serviceWhoTitle(t.row)} al tomarlo'),
        if (t.toPickup.length > 1) key(line(_way), 'Fue a buscarlo'),
        if (t.ride.length > 1) key(line(svBlue), 'Recorrido real'),
        if (a != null && b != null) key(line(_plan), 'Ruta calculada'),
      ]),
      const SizedBox(height: 12),
      LayoutBuilder(builder: (context, box) {
        final columns = box.maxWidth >= 760 ? 4 : 2;
        return Wrap(spacing: 12, runSpacing: 10, children: [
          for (final (name, value) in facts)
            SizedBox(
              width: ((box.maxWidth - 12 * (columns - 1)) / columns).floorToDouble(),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, style: const TextStyle(fontSize: 12, color: svGray)),
                Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              ]),
            ),
        ]);
      }),
      if (facts.isNotEmpty) const SizedBox(height: 10),
    ]);
  }
}
