/// One set of zone-level passenger switches controls both landing cards and
/// the corresponding service availability. No landing-mode or default toggle.
const zonePassengerRideServiceKeys = <String>[
  'economy', 'comfort', 'motorcycle', 'xl',
];
const zonePassengerParcelServiceKeys = <String>['parcel', 'delivery'];
const zonePassengerModuleKeys = <String>['ride', 'delivery', 'market'];

bool zonePassengerServiceActive(Map<String, dynamic> service) =>
    service['enabled'] == true && service['passenger_visible'] == true;

/// A single visible module opens directly; multiple modules open the chooser.
/// A zone with none selected cannot be saved.
String zonePassengerStartHint(List<String> modules) {
  if (modules.isEmpty) return 'Selecciona al menos un servicio.';
  if (modules.length == 1) {
    switch (modules.first) {
      case 'ride':
        return '1 servicio · abrir Viajes directamente';
      case 'delivery':
        return '1 servicio · abrir Envíos directamente';
      case 'restaurants':
        return '1 servicio · abrir Restaurante directamente';
      case 'markets':
        return '1 servicio · abrir Supermercado directamente';
      default:
        return '1 servicio · abrir Market directamente';
    }
  }
  return '${modules.length} servicios · mostrar página de aterrizaje';
}

/// Produce only changed service flags. Never edits fares, bidding, scheduling,
/// driver identities, individual grants or service catalog metadata.
///
/// Taxi category availability remains intact when the module is toggled off:
/// only passenger visibility changes. When turning Taxi on with no enabled
/// category, chooses one safe, country-specific entry from the zone catalog.
/// Envíos requires BOTH `parcel` (passenger trip) and `delivery` (landing
/// compatibility); those two flags must be kept in sync.
List<Map<String, dynamic>> zonePassengerServiceChanges({
  required List<Map<String, dynamic>> services,
  required bool rides,
  required bool parcels,
  required String countryCode,
}) {
  final entries = <String, Map<String, dynamic>>{
    for (final row in services)
      if (row['service_key'] != null)
        row['service_key'].toString(): Map<String, dynamic>.from(row),
  };
  // New zones may have no zone service rows yet. Seed one passenger
  // category through the existing secure zone RPC, never the entire fleet.
  if (rides && !zonePassengerRideServiceKeys.any(entries.containsKey)) {
    final key = countryCode.toUpperCase() == 'BO'
        ? 'motorcycle' : 'economy';
    entries[key] = <String, dynamic>{
      'service_key': key, 'enabled': false, 'passenger_visible': false,
      'driver_visible': false, 'allow_bidding': true,
      'allow_fixed_price': true, 'scheduled_enabled': true,
      'sort_order': 10,
    };
  }
  final rideKeys = zonePassengerRideServiceKeys
      .where(entries.containsKey).toList();
  final visibleRides = rideKeys.where(
    (key) => zonePassengerServiceActive(entries[key]!),
  ).toList();
  final enabledRides = rideKeys.where(
    (key) => entries[key]?['enabled'] == true,
  ).toList();
  final fallbackKey = countryCode.toUpperCase() == 'BO'
      ? 'motorcycle' : 'economy';
  final chosenRideKey = enabledRides.contains(fallbackKey)
      ? fallbackKey
      : enabledRides.isNotEmpty ? enabledRides.first
      : entries.containsKey(fallbackKey) ? fallbackKey
      : rideKeys.isNotEmpty ? rideKeys.first : null;

  final updates = <Map<String, dynamic>>[];
  for (final key in rideKeys) {
    final old = entries[key]!;
    // An active Taxi category stays unchanged. Avoid turning on a vehicle
    // class that was deliberately hidden in the advanced service catalog.
    final needsFallback = rides && visibleRides.isEmpty && key == chosenRideKey;
    final wantedEnabled = needsFallback ? true : old['enabled'] == true;
    final wantedVisible = rides
        ? (old['passenger_visible'] == true || needsFallback)
        : false;
    if (old['enabled'] == wantedEnabled &&
        old['passenger_visible'] == wantedVisible) continue;
    updates.add(<String, dynamic>{
      ...old,
      'enabled': wantedEnabled,
      'passenger_visible': wantedVisible,
    });
  }
  return updates..addAll(zoneParcelServiceChanges(services, parcels));
}

/// Encender o apagar Envíos: sus dos filas van siempre juntas. Lo usan la casilla
/// de Ciudades y el interruptor de «Servicios y precios».
List<Map<String, dynamic>> zoneParcelServiceChanges(
    List<Map<String, dynamic>> services, bool parcels) {
  final updates = <Map<String, dynamic>>[];
  for (final key in zonePassengerParcelServiceKeys) {
    final old = services.where((row) => row['service_key'] == key).firstOrNull ??
        <String, dynamic>{
          'service_key': key, 'enabled': false, 'passenger_visible': false,
          'driver_visible': false, 'allow_bidding': true,
          'allow_fixed_price': true, 'scheduled_enabled': true,
          'sort_order': key == 'parcel' ? 48 : 50,
        };
    // Module visibility for drivers follows the passenger-facing switch.
    // Individual driver approval and vehicle capacity are still required.
    if (old['enabled'] == parcels &&
        old['passenger_visible'] == parcels &&
        old['driver_visible'] == parcels) {
      continue;
    }
    updates.add(<String, dynamic>{
      ...old,
      'enabled': parcels,
      'passenger_visible': parcels,
      'driver_visible': parcels,
    });
  }
  return updates;
}

/// Envíos se puede pedir de verdad: sus dos filas activas y en la portada de la ciudad.
bool zoneParcelsOn(List<Map<String, dynamic>> services, Object? landingOrder) =>
    zonePassengerParcelServiceKeys.every((key) =>
        services.any((s) => s['service_key'] == key && zonePassengerServiceActive(s))) &&
    (landingOrder is! List || landingOrder.contains('delivery'));

/// Market del entorno según `admin_marketplace_state_scoped`: canal encendido y
/// algún comercio visible. null si la respuesta no se entiende.
({bool channelEnabled, bool hasVisibleMerchants})? zoneMarketReadiness(
  Object? data,
  String channel,
) {
  if (data is! Map) return null;
  final env = channel == 'preview' ? 'preview' : 'production';
  final settings = data['settings'];
  final merchants = data['merchants'];
  return (
    channelEnabled: settings is Map && settings['${env}_enabled'] == true,
    hasVisibleMerchants: merchants is List &&
        merchants.whereType<Map>().any(
              (m) => m['active'] == true && m['${env}_visible'] == true,
            ),
  );
}

/// Estado que muestran los selectores Restaurante y Supermercado. Un «active»
/// guardado sin 'market' en el orden de la zona (o con el canal apagado) no
/// recibe pedidos: se muestra «hidden» para que guardar no los abra sin querer.
Map<String, String> zoneMarketShownStates({
  required Map<String, String> stored,
  required bool orderHasMarket,
  required bool channelEnabled,
}) => {
      for (final e in stored.entries)
        e.key: e.value == 'active' && !(orderHasMarket && channelEnabled)
            ? 'hidden'
            : e.value,
    };

/// 'market' va en el orden de la zona si y solo si algún selector está activo.
bool zoneMarketOpen(Map<String, String> states) => states.containsValue('active');

/// Selectores que hay que guardar. Si la zona queda abierta, todo lo que difiera
/// de lo guardado (un «active» oculto se abriría solo); si no, solo lo que la
/// persona cambió.
Map<String, String> zoneMarketModuleWrites({
  required Map<String, String> stored,
  required Map<String, String> shown,
  required Map<String, String> selected,
}) {
  final base = zoneMarketOpen(selected) ? stored : shown;
  return {
    for (final e in selected.entries)
      if (e.value != base[e.key]) e.key: e.value,
  };
}

/// Lo mismo según `admin_zone_market_open_v1`: abierto exige el canal del entorno
/// y el de la zona. null si la respuesta no se entiende.
({bool channelEnabled, bool hasVisibleMerchants})? zoneMarketOpenReadiness(Object? data) {
  if (data is! Map || data['channel_enabled'] is! bool) return null;
  final merchants = data['visible_merchants'];
  return (
    channelEnabled: data['channel_enabled'] == true && data['zone_enabled'] == true,
    hasVisibleMerchants: merchants is num && merchants > 0,
  );
}
