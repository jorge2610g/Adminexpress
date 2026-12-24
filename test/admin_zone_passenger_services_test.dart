import 'package:flutter_test/flutter_test.dart';
import '../lib/core/admin_zone_passenger_services.dart';

Map<String, dynamic> service(String key, {
  bool enabled = false,
  bool visible = false,
  bool driverVisible = true,
}) => <String, dynamic>{
  'service_key': key,
  'enabled': enabled,
  'passenger_visible': visible,
  'driver_visible': driverVisible,
  'allow_bidding': false,
  'allow_fixed_price': true,
  'scheduled_enabled': false,
  'sort_order': 40,
};

void main() {
  test('one / two / three checked modules yield direct or landing', () {
    expect(zonePassengerStartHint(['ride']), contains('abrir Viajes directamente'));
    expect(zonePassengerStartHint(['delivery']), contains('abrir Envíos directamente'));
    expect(zonePassengerStartHint(['market']), contains('abrir Market directamente'));
    expect(zonePassengerStartHint(['ride', 'delivery']),
        contains('mostrar página de aterrizaje'));
    expect(zonePassengerStartHint(['ride', 'delivery', 'market']),
        contains('mostrar página de aterrizaje'));
    expect(zonePassengerStartHint([]), contains('Selecciona'));
  });

  test('existing visible taxi categories and driver grants are preserved', () {
    final items = [
      service('economy', enabled: true, visible: true),
      service('comfort', enabled: false),
      service('motorcycle', enabled: true, visible: false),
      service('delivery'),
      service('parcel'),
    ];
    final updates = zonePassengerServiceChanges(
      services: items, rides: true, parcels: false, countryCode: 'CL',
    );
    expect(updates.where((v) => zonePassengerRideServiceKeys
        .contains(v['service_key'])), isEmpty);
    expect(updates.every((v) =>
        v['service_key'] == 'parcel' || v['service_key'] == 'delivery'
            ? v['driver_visible'] == false
            : v['driver_visible'] == true), isTrue);
  });

  test('switching off Taxi hides passenger service without changing enabled',
      () {
    final updates = zonePassengerServiceChanges(
      services: [service('economy', enabled: true, visible: true)],
      rides: false, parcels: false, countryCode: 'CL',
    );
    final taxi = updates.singleWhere((v) => v['service_key'] == 'economy');
    expect(taxi['enabled'], isTrue);
    expect(taxi['passenger_visible'], isFalse);
    expect(taxi['driver_visible'], isTrue);
  });

  test('enabling Envíos syncs parcel engine and landing compatibility', () {
    final updates = zonePassengerServiceChanges(
      services: [
        service('economy', enabled: true, visible: true),
        service('parcel'),
        service('delivery'),
      ],
      rides: true, parcels: true, countryCode: 'CL',
    );
    expect(updates.map((v) => v['service_key']).toSet(),
        {'parcel', 'delivery'});
    expect(updates.every((v) => v['enabled'] == true &&
        v['passenger_visible'] == true), isTrue);
    expect(updates.every((v) => v['driver_visible'] == true), isTrue);
  });

  test('Envíos activates passenger and zone-wide driver discovery together', () {
    final updates = zonePassengerServiceChanges(
      services: [
        service('economy', enabled: true, visible: true),
        service('parcel', enabled: true, visible: true, driverVisible: false),
        service('delivery', enabled: true, visible: true, driverVisible: false),
      ],
      rides: true, parcels: true, countryCode: 'CL',
    );
    expect(updates.map((v) => v['service_key']).toSet(), {'parcel', 'delivery'});
    expect(updates.every((v) =>
        v['enabled'] == true &&
        v['passenger_visible'] == true &&
        v['driver_visible'] == true), isTrue);
  });

  test('Switching Envíos off stops discovery, not other vehicle categories', () {
    final updates = zonePassengerServiceChanges(
      services: [
        service('economy', enabled: true, visible: true),
        service('parcel', enabled: true, visible: true),
        service('delivery', enabled: true, visible: true),
      ],
      rides: true, parcels: false, countryCode: 'CL',
    );
    expect(updates.map((v) => v['service_key']).toSet(), {'parcel', 'delivery'});
    expect(updates.every((v) => v['driver_visible'] == false), isTrue);
  });

  test('re-enabling single Taxi falls back to correct existing country type',
      () {
    final updates = zonePassengerServiceChanges(
      services: [
        service('economy'),
        service('motorcycle'),
      ],
      rides: true, parcels: false, countryCode: 'BO',
    );
    final moto = updates.singleWhere((v) => v['service_key'] == 'motorcycle');
    expect(moto['enabled'], isTrue);
    expect(moto['passenger_visible'], isTrue);
    expect(updates.where((v) => v['service_key'] == 'economy'), isEmpty);
  });

  const stored = {'restaurants': 'active', 'markets': 'coming_soon'};

  test('un activo guardado sin Market abierto se muestra oculto', () {
    for (final (order, channel) in [(false, true), (true, false), (false, false)]) {
      expect(
        zoneMarketShownStates(stored: stored, orderHasMarket: order, channelEnabled: channel),
        {'restaurants': 'hidden', 'markets': 'coming_soon'},
      );
    }
    expect(
      zoneMarketShownStates(stored: stored, orderHasMarket: true, channelEnabled: true),
      stored,
    );
  });

  test('market va en el orden solo si algún selector está activo', () {
    expect(zoneMarketOpen({'restaurants': 'active', 'markets': 'hidden'}), isTrue);
    expect(zoneMarketOpen({'restaurants': 'hidden', 'markets': 'active'}), isTrue);
    expect(zoneMarketOpen({'restaurants': 'coming_soon', 'markets': 'hidden'}), isFalse);
  });

  test('guardar sin tocar no escribe ni abre nada', () {
    const shown = {'restaurants': 'hidden', 'markets': 'coming_soon'};
    expect(zoneMarketModuleWrites(stored: stored, shown: shown, selected: shown), isEmpty);
  });

  test('abrir uno no abre el otro que estaba cerrado', () {
    const closed = {'restaurants': 'active', 'markets': 'active'};
    expect(
      zoneMarketModuleWrites(
        stored: closed,
        shown: {'restaurants': 'hidden', 'markets': 'hidden'},
        selected: {'restaurants': 'active', 'markets': 'hidden'},
      ),
      {'markets': 'hidden'},
    );
  });

  test('cerrar los dos guarda lo elegido', () {
    expect(
      zoneMarketModuleWrites(
        stored: stored,
        shown: stored,
        selected: {'restaurants': 'hidden', 'markets': 'coming_soon'},
      ),
      {'restaurants': 'hidden'},
    );
  });

  test('canal y locales visibles se leen por entorno', () {
    const data = {
      'settings': {'preview_enabled': true, 'production_enabled': false},
      'merchants': [
        {'active': true, 'preview_visible': true, 'production_visible': false},
      ],
    };
    expect(zoneMarketReadiness(data, 'preview'), (channelEnabled: true, hasVisibleMerchants: true));
    expect(zoneMarketReadiness(data, 'production'), (channelEnabled: false, hasVisibleMerchants: false));
    expect(zoneMarketReadiness(const [], 'production'), isNull);
  });

  test('abierto exige el canal y la zona', () {
    Map<String, Object> data(bool channel, bool zone) =>
        {'channel_enabled': channel, 'zone_enabled': zone, 'has_rates': true, 'visible_merchants': 2};
    expect(zoneMarketOpenReadiness(data(true, true)), (channelEnabled: true, hasVisibleMerchants: true));
    for (final (channel, zone) in [(true, false), (false, true), (false, false)]) {
      expect(zoneMarketOpenReadiness(data(channel, zone))!.channelEnabled, isFalse);
    }
    expect(zoneMarketOpenReadiness(const []), isNull);
  });
}
