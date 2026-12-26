import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import 'admin_pricing_model.dart';
import 'core/admin_friendly_error.dart';

/// Límites del servidor (`admin_zone_extras_save_v1`).
const extrasMaxSlots = 12, extrasMaxPlaces = 60, extrasMinPoints = 3, extrasMaxPoints = 400;

num extrasMaxAmount(String currency) => currency == 'BOB' ? 20 : 2000;

const extrasUpdating = 'Actualizando el sistema, vuelve en unos minutos.';

/// El servidor respondió con una forma que este panel no entiende (incompleta o anterior).
class ExtrasIncomplete implements Exception {
  const ExtrasIncomplete([this.message = extrasUpdating]);
  final String message;
}

String extrasError(Object? e) => e is ExtrasIncomplete ? e.message : friendlyError(e);

class ExtrasPlace {
  const ExtrasPlace(this.id, this.name, this.points, {this.active = true});
  final String id;
  final String name;

  /// Anillo exterior sin repetir el primero. No se modifica: se reemplaza.
  final List<LatLng> points;

  /// Interruptor del barrio. Se cambia al momento, con su propia llamada: no viaja al guardar.
  final bool active;

  ExtrasPlace copyWith({String? name, List<LatLng>? points, bool? active}) =>
      ExtrasPlace(id, name ?? this.name, points ?? this.points, active: active ?? this.active);

  Json toJson() => {
        'id': id,
        'name': name,
        'polygon': [for (final p in points) [p.latitude, p.longitude]],
      };
}

class ExtrasSlot {
  ExtrasSlot(this.start, this.end, this.amounts);
  int start, end;

  /// Monto por barrio (`place_id`).
  Map<String, num> amounts;
}

/// Ajustes del adicional por demanda, con los nombres del contrato.
const extrasDemandKeys = [
  'min_passengers',
  'window_minutes',
  'radius_m',
  'min_amount',
  'max_amount',
  'hold_minutes',
  'daily_cap',
  'start_minute',
  'end_minute',
];

class ExtrasData {
  ExtrasData._({
    required this.enabled,
    required this.currency,
    required this.version,
    required this.center,
    required this.dailyCap,
    required this.driverMax,
    required this.days,
    required this.paysRides,
    required this.paysParcels,
    required this.demandOn,
    required this.demand,
    required this.places,
    required this.slots,
    required this.today,
  });

  final bool enabled;
  final String currency;
  final int version;
  final LatLng? center;
  final num dailyCap;
  final int driverMax;
  final Set<int> days;
  final bool paysRides, paysParcels, demandOn;
  final Map<String, num> demand;
  final List<ExtrasPlace> places;
  final List<ExtrasSlot> slots;
  final Json today;

  factory ExtrasData.parse(Object? raw) => _strict(() {
        final data = _map(raw);
        final settings = _map(data['settings']), demand = _map(data['demand']), center = data['center'];
        final places = [
          for (final p in _list(data['places']))
            ExtrasPlace(_text(_map(p)['id']), _text(_map(p)['name']), [
              for (final point in _list(_map(p)['polygon']))
                LatLng(_num(_list(point)[0]).toDouble(), _num(_list(point)[1]).toDouble()),
            ], active: _map(p)['active'] != false),
        ];
        final slots = [
          for (final s in _list(data['slots']))
            ExtrasSlot(_num(_map(s)['start']).toInt(), _num(_map(s)['end']).toInt(), {
              for (final z in _list(_map(s)['zones'])) _text(_map(z)['place_id']): _num(_map(z)['amount']),
            }),
        ]..sort((a, b) => a.start.compareTo(b.start));
        final lat = center is Map ? numOf(center['lat']) : null, lng = center is Map ? numOf(center['lng']) : null;
        return ExtrasData._(
          enabled: _bool(data['enabled']),
          currency: _text(data['currency']),
          version: _num(data['version']).toInt(),
          center: lat == null || lng == null ? null : LatLng(lat.toDouble(), lng.toDouble()),
          dailyCap: _num(settings['daily_cap']),
          driverMax: _num(settings['driver_daily_max']).toInt(),
          days: {for (final d in _list(settings['days'])) _num(d).toInt()},
          paysRides: _bool(settings['pays_rides']),
          paysParcels: _bool(settings['pays_parcels']),
          demandOn: _bool(demand['on']),
          demand: {for (final k in extrasDemandKeys) k: _num(demand[k])},
          places: places,
          slots: slots,
          today: data['today'] is Map ? _map(data['today']) : const {},
        );
      });
}

class ExtrasActive {
  const ExtrasActive(
      {required this.eventId,
      required this.name,
      required this.amount,
      required this.passengers,
      required this.drivers,
      required this.startedAt,
      required this.trips,
      required this.placeId});
  final String eventId, placeId, name;
  final num amount;
  final int passengers, drivers, trips;
  final DateTime startedAt;
}

class ExtrasPast {
  const ExtrasPast(
      {required this.name,
      required this.amount,
      required this.startedAt,
      required this.endedAt,
      required this.passengers,
      required this.trips,
      required this.paid,
      required this.reason});
  final String name, reason;
  final num amount, paid;
  final int passengers, trips;
  final DateTime startedAt, endedAt;
}

/// `admin_zone_extras_demand_v1`: lo que está pasando ahora.
class ExtrasLive {
  const ExtrasLive(this.now, this.spent, this.cap, this.active, this.quiet, this.today);

  /// Hora de la ciudad, «13:20».
  final String now;
  final num spent, cap;
  final List<ExtrasActive> active;
  final List<String> quiet;
  final List<ExtrasPast> today;

  factory ExtrasLive.parse(Object? raw) => _strict(() {
        final data = _map(raw);
        return ExtrasLive(
          _text(data['now']),
          _num(data['spent']),
          _num(data['cap']),
          [
            for (final r in _list(data['active']).map(_map))
              ExtrasActive(
                eventId: _text(r['event_id']),
                placeId: _text(r['place_id']),
                name: _text(r['name']),
                amount: _num(r['amount']),
                passengers: _num(r['passengers']).toInt(),
                drivers: _num(r['drivers']).toInt(),
                startedAt: DateTime.parse(_text(r['started_at'])),
                trips: _num(r['trips']).toInt(),
              ),
          ],
          [for (final q in _list(data['quiet'])) _text(q)],
          [
            for (final r in _list(data['today']).map(_map))
              ExtrasPast(
                name: _text(r['name']),
                amount: _num(r['amount']),
                startedAt: DateTime.parse(_text(r['started_at'])),
                endedAt: DateTime.parse(_text(r['ended_at'])),
                passengers: _num(r['passengers']).toInt(),
                trips: _num(r['trips']).toInt(),
                paid: _num(r['paid']),
                reason: '${r['end_reason'] ?? ''}',
              ),
          ],
        );
      });

  /// Diferencia de la ciudad con UTC, a partir de su hora «ahora».
  Duration offset(DateTime clock) {
    final parts = now.split(':');
    final local = (int.tryParse(parts.first) ?? 0) * 60 + (int.tryParse(parts.last) ?? 0);
    final utc = clock.toUtc();
    var diff = ((local - utc.hour * 60 - utc.minute) / 15).round() * 15;
    if (diff > 14 * 60) diff -= 24 * 60;
    if (diff < -12 * 60) diff += 24 * 60;
    return Duration(minutes: diff);
  }
}

const extrasEndReasons = {
  'drivers_arrived': 'Se apagó porque llegaron conductores.',
  'quiet': 'Se apagó porque ya nadie pedía.',
  'cap': 'Se apagó al llegar al tope del día.',
  'admin': 'La apagaste desde el panel.',
  'closed': 'Se apagó porque la demanda quedó apagada, fuera de su horario o se quitó el barrio.',
};

T _strict<T>(T Function() read) {
  try {
    return read();
  } on ExtrasIncomplete {
    rethrow;
  } catch (_) {
    throw const ExtrasIncomplete();
  }
}

Json _map(Object? v) => Map<String, dynamic>.from(v as Map);
List<Object?> _list(Object? v) => v as List<Object?>;
num _num(Object? v) => numOf(v)!;
bool _bool(Object? v) => v as bool;
String _text(Object? v) => v as String;

/// Identificador de un barrio nuevo (uuid v4).
String extrasNewId([math.Random? random]) {
  final r = random ?? math.Random.secure();
  final b = [for (var i = 0; i < 16; i++) r.nextInt(256)];
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = [for (final x in b) x.toRadixString(16).padLeft(2, '0')].join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}
