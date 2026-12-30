// Tarifas como las calcula el servidor, para mostrarlas y para la calculadora «¿Cuánto cuesta un viaje?».
// Copia de `quote_service_fare_for_location_base` y `fare_round_value`; sin demanda, lluvia,
// lugares ni horarios con precio propio.

typedef Json = Map<String, dynamic>;

List<Json> rowList(Object? v) => v is List ? [for (final r in v.whereType<Map>()) Map<String, dynamic>.from(r)] : [];

double? numOf(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}'.trim().replaceAll(',', '.'));

/// Número para un campo: sin decimales que sobren.
String numText(Object? v) {
  final n = numOf(v);
  if (n == null) return '';
  return n == n.roundToDouble() ? n.toStringAsFixed(0) : '$n';
}

const parcelVehicleKeys = ['parcel_moto', 'parcel_auto', 'parcel_carga'];

/// Envíos: el general, los de cada vehículo y «delivery», su segunda fila.
bool isParcelKey(String key) => key.startsWith('parcel') || key == 'delivery';

const priceModeLabels = {'offer': 'Solo ofertas', 'fixed': 'Solo precio fijo', 'both': 'Ofertas y precio fijo'};

String priceMode(Json service) {
  final m = service['price_mode']?.toString();
  return priceModeLabels.containsKey(m) ? m! : 'offer';
}

/// Cómo se ve el servicio en la app de la ciudad.
String appState(Json s) => s['coming_soon'] == true
    ? 'Muy pronto'
    : s['enabled'] == true && s['passenger_visible'] == true
        ? 'Activo'
        : 'Apagado';

/// La tarifa propia de la zona para ese servicio y modo, activa o no.
Json? zoneFare(List<Json> fares, String zoneId, String key, String mode) {
  for (final f in fares) {
    if (f['scope_type'] == 'zone_service' &&
        '${f['zone_id']}' == zoneId &&
        f['service_key'] == key &&
        (f['price_mode'] ?? 'offer') == mode) {
      return f;
    }
  }
  return null;
}

/// La tarifa que usa el servidor (`effective_fare_rule_at`, sin horarios): zona, servicio, general.
Json? effectiveFare(List<Json> fares, String zoneId, String key, String mode) {
  Json? best;
  var score = 0;
  for (final f in fares) {
    final priced = (f['price_mode'] ?? 'offer').toString();
    if (f['active'] == false || (priced != 'offer' && priced != mode)) continue;
    final rank = switch (f['scope_type']) {
      'zone_service' when '${f['zone_id']}' == zoneId && f['service_key'] == key => 3,
      'service' when f['service_key'] == key => 2,
      'global' => 1,
      _ => 0,
    };
    final s = rank == 0 ? 0 : rank * 2 + (priced == mode ? 1 : 0);
    if (s > score) (best, score) = (f, s);
  }
  return best;
}

/// Los envíos por vehículo usan su clave solo si la zona tiene tarifa propia; si no, la de «parcel».
String fareKey(List<Json> fares, String zoneId, String key, String mode) =>
    parcelVehicleKeys.contains(key) && effectiveFare(fares, zoneId, key, mode)?['scope_type'] != 'zone_service'
        ? 'parcel'
        : key;

double _round2(double v) => (v * 100 + 1e-7).round() / 100;

/// Precio de un viaje de [km]; `null` si con estos datos no se puede saber.
/// [steps] son los tramos por distancia (ordenados), que reemplazan a la tarifa.
double? fareAmount(Json? rule, List<Json>? steps, double km, double? increment) {
  if (steps == null || increment == null || km < 0) return null;
  double amount;
  if (steps.isNotEmpty) {
    final tiers = <(double, double)>[];
    for (final s in steps) {
      final upTo = numOf(s['up_to_km']), fare = numOf(s['fare']);
      // Un tramo incompleto no permite saber el precio.
      if (upTo == null || fare == null) return null;
      tiers.add((upTo, fare));
    }
    final i = tiers.indexWhere((t) => t.$1 >= km);
    if (i >= 0) {
      amount = tiers[i].$2;
    } else {
      final (lastKm, last) = tiers.last;
      var slope = 0.0;
      if (tiers.length > 1) {
        final (prevKm, prev) = tiers[tiers.length - 2];
        slope = (last - prev) / (lastKm - prevKm);
        if (slope.isNaN || slope.isInfinite || slope < 0) slope = 0;
      }
      amount = last + (km - lastKm).ceil() * slope;
    }
  } else {
    // Con precio por minuto hace falta saber cuánto dura: no se calcula.
    if (rule == null || (numOf(rule['per_minute']) ?? 0) > 0) return null;
    final surge = numOf(rule['surge_multiplier']) ?? 1;
    amount = ((numOf(rule['base_fare']) ?? 0) + (numOf(rule['per_km']) ?? 0) * km) * (surge < 1 ? 1 : surge);
    final min = numOf(rule['minimum_fare']) ?? 0;
    if (amount < min) amount = min;
  }
  final step = increment == 0 ? .01 : increment;
  return _round2((_round2(amount) / step + 1e-9).round() * step);
}

/// Cuánto sube (o baja) un multiplicador guardado: 1,35 → «+35 %».
String demandPercent(Object? multiplier) {
  final p = percentOf(multiplier);
  return p == null ? '—' : '${p > 0 ? '+' : ''}${numText(p)} %';
}

double? percentOf(Object? multiplier) {
  final m = numOf(multiplier);
  return m == null ? null : ((m - 1) * 10000).round() / 100;
}
