import 'package:flutter/material.dart';

import 'admin_module_ui.dart';
import 'admin_pricing_rules.dart';
import 'admin_operator_fares.dart';
import 'admin_pricing_charges.dart';
import 'admin_pricing_demand.dart';
import 'admin_pricing_extras.dart';
import 'admin_pricing_model.dart';
import 'admin_pricing_modes.dart';
import 'admin_pricing_places.dart';
import 'admin_pricing_services.dart';
import 'admin_rules.dart';
import 'admin_services_dialogs.dart' show SvNote;
import 'admin_services_model.dart';
import 'admin_zone_access.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_zone_passenger_services.dart';
import 'core/supabase_client.dart';

/// Lo que comparten las pestañas de «Servicios y precios» de la ciudad elegida.
class PricingData {
  const PricingData({required this.zone, required this.services, this.fares = const [], this.increment, this.steps = const {}, this.channel = 'production'});

  final Json zone;
  final List<Json> services;
  final List<Json> fares;

  /// Redondeo de la moneda; `null` si no se pudo leer (la calculadora no muestra precio).
  final double? increment;

  /// Prueba y Producción tienen cada una sus precios.
  final String channel;


  /// Tramos por distancia de cada servicio; falta la clave si no se pudieron leer.
  final Map<String, List<Json>> steps;

  String get zoneId => '${zone['id']}';
  String get zoneName => '${zone['name'] ?? 'Zona'}';
  String get currency => '${zone['currency_code'] ?? 'BOB'}';

  Json? service(String key) => services.where((s) => s['service_key'] == key).firstOrNull;

  /// Módulos que salen en el inicio de la app en el entorno elegido. El que no está no se ve.
  List<String> get landingOrder {
    final raw = (channel == 'preview' ? zone['passenger_landing_order_preview'] : null) ?? zone['passenger_landing_order'];
    return raw is List ? [for (final m in raw) '$m'] : const ['ride', 'delivery', 'market'];
  }

  /// Todo lo que no es envío es una categoría de Viajes.
  List<Json> get rideServices => [
        for (final s in services)
          if (s['service_key'] != 'delivery' && !'${s['service_key']}'.startsWith('parcel')) s,
      ];

  /// Envíos como lo ve la app: «parcel» y «delivery» encendidos y en el inicio.
  String get parcelState {
    final rows = [for (final key in zonePassengerParcelServiceKeys) service(key)];
    if (service('parcel') == null || !landingOrder.contains('delivery')) return 'Apagado';
    if (rows.any((s) => s?['coming_soon'] == true)) return 'Muy pronto';
    return rows.every((s) => s != null && zonePassengerServiceActive(s)) ? 'Activo' : 'Apagado';
  }

  /// La app mira `enabled` de cada vehículo (`passenger_visible` siempre es falso en ellos).
  bool _vehicleEnabled(String key) => service(key)?['enabled'] == true && service(key)?['coming_soon'] != true;

  /// Sin ningún vehículo encendido la app ofrece Moto.
  bool get noVehicleEnabled => !parcelVehicleKeys.any(_vehicleEnabled);

  /// La lista no muestra «delivery» (acompaña a Envíos) ni los vehículos con Envíos apagado.
  List<Json> get shown => [
        for (final s in services)
          if (s['service_key'] != 'delivery' &&
              (!parcelVehicleKeys.contains(s['service_key']) || parcelState != 'Apagado'))
            s,
      ];

  /// Los vehículos no cuentan aparte de Envíos.
  int get activeCount =>
      shown.where((s) => !parcelVehicleKeys.contains(s['service_key']) && stateOf(s) == 'Activo').length;

  String stateOf(Json s) {
    final key = '${s['service_key']}';
    if (key == 'parcel') return parcelState;
    if (parcelVehicleKeys.contains(key)) {
      final on = _vehicleEnabled(key) || (key == 'parcel_moto' && noVehicleEnabled);
      return on ? parcelState : 'Apagado';
    }
    final state = appState(s);
    return state == 'Activo' && !landingOrder.contains('ride') ? 'Apagado' : state;
  }

  /// Por qué no se puede apagar ese vehículo; `null` si se puede.
  String? vehicleOffBlock(String key) =>
      parcelState != 'Apagado' && !parcelVehicleKeys.any((k) => k != key && _vehicleEnabled(k))
          ? 'Deja al menos un vehículo. Para quitar Envíos de la app, apaga Envíos.'
          : null;

  String nameOf(String? key) =>
      key == '*' ? 'Todos los servicios' : '${service(key ?? '')?['name'] ?? key ?? 'Servicio'}';

  double? price(String key, String mode, double km) {
    final used = fareKey(fares, zoneId, key, mode);
    return fareAmount(effectiveFare(fares, zoneId, used, mode), steps[used], km, increment);
  }
}

Future<PricingData?> loadPricing(
    {required String channel, required String? countryCode, required String? zoneId, required bool canFares}) async {
  if (zoneId == null || zoneId.isEmpty || countryCode == null || countryCode.isEmpty) return null;
  final zone = rowList(await supabase.rpc('admin_zone_list_for_country', params: {'p_country_code': countryCode}))
      .where((z) => '${z['id']}' == zoneId)
      .firstOrNull;
  if (zone == null) return null;
  final services =
      rowList(await supabase.rpc('admin_zone_service_list_env_v1', params: {'p_zone_id': zoneId, 'p_channel': channel}));
  if (!canFares) return PricingData(zone: zone, services: services, channel: channel);
  final fares = rowList(await supabase.rpc('admin_fare_list', params: {'p_channel': channel}))
      .where((f) => f['zone_id'] == null || '${f['zone_id']}' == zoneId)
      .toList();
  double? increment;
  try {
    final raw = await supabase.rpc('admin_fare_rounding_get',
        params: {'p_currency': '${zone['currency_code'] ?? 'BOB'}'.toUpperCase(), 'p_channel': channel});
    increment = numOf((raw as Map)['increment']);
  } catch (_) {}
  final steps = <String, List<Json>>{};
  await Future.wait([
    for (final s in services)
      () async {
        final key = '${s['service_key']}';
        try {
          final raw = await supabase.rpc('admin_distance_fare_steps_get',
              params: {'p_channel': channel, 'p_zone_id': zoneId, 'p_service_key': key});
          steps[key] = rowList((raw as Map)['steps']);
        } catch (_) {}
      }(),
  ]);
  return PricingData(
      zone: zone,
      services: services,
      fares: fares,
      increment: increment,
      channel: channel,
      steps: steps);
}

/// Pestaña → pantalla (la que manda el permiso) y posición dentro de ella.
Map<String, (int, int)> pricingTabs({required String? role, required bool Function(int section) allowed}) {
  final operator = role == 'operator';
  return {
    if (allowed(16)) 'services': (16, 0),
    if (allowed(8) && !operator) 'places': (8, 0),
    if (allowed(8) && operator) 'fares': (8, 0),
    if (allowed(8) && operator) 'places': (8, 1),
    if (allowed(28)) 'demand': (28, 0),
    // Va con «Servicios» porque, como ella, se ve por Prueba o Producción.
    if (allowed(16) && role == 'super_admin') 'extras': (16, 1),
    if (allowed(16) && role == 'super_admin') 'modes': (16, 2),
    // El operador las abre con «Precios»: son dinero.
    if (allowed(8) && operator) 'extras': (8, 2),
    if (allowed(8) && operator) 'modes': (8, 3),
    if (allowed(8) && !operator) 'charges': (8, 1),
    if (allowed(8) && operator) 'charges': (8, 4),
    if (allowed(44)) 'rules': (44, 0),
  };
}

/// Módulo «Servicios y precios». El panel decide qué pestañas puede abrir la cuenta.
class AdminPricingPage extends StatefulWidget {
  const AdminPricingPage({
    super.key,
    required this.tabs,
    required this.selected,
    required this.onSelected,
    required this.channel,
    required this.rulesChannel,
    required this.countryCode,
    required this.zoneId,
    required this.canEdit,
    required this.canEditRules,
    this.operatorZone,
    this.canFares = true,
    this.demandSummary = false,
    this.allowPreview = true,
    this.onOpenLocalDelivery,
    this.onOpenPlans,
    this.onOpenDriver,
    this.localName = 'Restaurantes y Súper',
    this.access = AdminPricingAccess.full,
  });

  /// `services`, `places`, `fares` (operador), `demand`, `extras`, `modes`, `charges` y `rules`.
  final List<String> tabs;
  final String selected;
  final ValueChanged<String> onSelected;
  final String channel;
  final String rulesChannel;
  final String? countryCode;
  final String? zoneId;

  /// Puede cambiar reglas y mantenimiento (no es de solo lectura).
  final bool canEdit;
  final bool canEditRules;

  /// Nombre de la zona del operador; `null` para el administrador.
  final String? operatorZone;
  final bool canFares;

  /// Conteo de la demanda: administrador central y operador (su ciudad).
  final bool demandSummary;
  final bool allowPreview;
  final VoidCallback? onOpenLocalDelivery;
  final String localName;
  final AdminPricingAccess access;

  /// Desde «Ofertado y precio fijo»: ir a los planes y abrir la ficha de un conductor.
  final VoidCallback? onOpenPlans;
  final Future<void> Function(String driverId)? onOpenDriver;

  static const labels = {
    'services': 'Servicios',
    'places': 'Lugares y horarios',
    'fares': 'Tarifas',
    'demand': 'Demanda',
    'extras': 'Adicionales',
    'modes': 'Ofertado y precio fijo',
    'charges': 'Cobros',
    'rules': 'Reglas de viajes',
  };

  @override
  State<AdminPricingPage> createState() => _AdminPricingPageState();
}

class _AdminPricingPageState extends State<AdminPricingPage> {
  late Future<PricingData?> data = _load();
  final rules = AdminRulesController();

  Future<PricingData?> _load() => loadPricing(
      channel: widget.channel, countryCode: widget.countryCode, zoneId: widget.zoneId, canFares: widget.canFares);

  void _reload() => setState(() => data = _load());

  @override
  void didUpdateWidget(covariant AdminPricingPage old) {
    super.didUpdateWidget(old);
    if (old.channel != widget.channel || old.zoneId != widget.zoneId) _reload();
  }

  @override
  void dispose() {
    rules.dispose();
    super.dispose();
  }

  Widget _withData(Widget Function(PricingData data) builder) => FutureBuilder<PricingData?>(
        future: data,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done && !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return AdminModulePage(children: [
              SvNote(friendlyError(snapshot.error), svRed, Icons.cloud_off_rounded),
              Center(child: TextButton(onPressed: _reload, child: const Text('Reintentar'))),
            ]);
          }
          final d = snapshot.data;
          if (d == null) {
            return const AdminModulePage(children: [Text('Primero crea una zona de operación.')]);
          }
          return builder(d);
        },
      );

  Widget _page(String tab) => switch (tab) {
        'services' => _withData((d) => AdminPricingServicesTab(
              data: d,
              channel: widget.channel,
              canFares: widget.canFares,
              onChanged: _reload,
              onOpenLocalDelivery: widget.onOpenLocalDelivery,
              localName: widget.localName,
              access: widget.access,
            )),
        'places' => _withData((d) =>
            AdminPricingPlacesTab(
            allowPreview: widget.allowPreview,data: d, rules: rules, canEditRules: widget.canEditRules,
            access: widget.access)),
        'fares' => AdminOperatorFaresPage(
            zoneId: widget.zoneId ?? '', zoneName: widget.operatorZone ?? 'Mi zona', canEdit: widget.access.editFares),
        'demand' => AdminPricingDemandTab(
            channel: widget.channel, zoneId: widget.zoneId, showSummary: widget.demandSummary, readOnly: widget.access.operator),
        'extras' => _withData((d) => AdminPricingExtrasTab(
            zoneId: d.zoneId,
            zoneName: d.zoneName,
            channel: widget.channel,
            canEdit: widget.access.operator ? widget.access.editPay : widget.canEditRules,
            canSwitch: !widget.access.operator)),
        'modes' => _withData((d) => AdminPricingModesTab(
              zoneId: d.zoneId,
              zoneName: d.zoneName,
              channel: widget.channel,
              canEdit: widget.access.operator ? widget.access.editPay : widget.canEditRules,
              canSwitch: !widget.access.operator,
              canSeePeople: widget.access.seeDrivers,
              onOpenPlans: widget.onOpenPlans,
              onOpenDriver: widget.onOpenDriver,
            )),
        'charges' => _withData((d) => AdminPricingChargesTab(data: d, access: widget.access)),
        _ => AdminPricingTripRulesTab(
            channel: widget.rulesChannel,
            zoneId: widget.zoneId,
            canEdit: widget.canEdit,
            canEditRules: widget.canEditRules,
            allowPreview: widget.allowPreview),
      };

  @override
  Widget build(BuildContext context) {
    final selected = widget.tabs.indexOf(widget.selected);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (widget.tabs.contains('services'))
        FutureBuilder<PricingData?>(
          future: data,
          builder: (context, snapshot) {
            final d = snapshot.data;
            if (d == null) return const SizedBox.shrink();
            final active = d.activeCount;
            return AdminHeaderLine(
              summary: '$active ${active == 1 ? 'servicio activo' : 'servicios activos'} en ${d.zoneName}',
              actions: [
                // El catálogo de servicios es de todas las ciudades: solo el principal.
                if (!widget.access.operator) FilledButton.icon(
                  onPressed: () async {
                    if (await showServiceEditor(context, d, channel: widget.channel, canFares: widget.canFares)) {
                      _reload();
                    }
                  },
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Nuevo servicio'),
                ),
              ],
            );
          },
        ),
      Expanded(
        child: AdminModuleTabs(
          selected: selected < 0 ? 0 : selected,
          onSelected: (i) => widget.onSelected(widget.tabs[i]),
          tabs: [
            for (final t in widget.tabs)
              AdminModuleTab(AdminPricingPage.labels[t]!, Icons.sell_outlined, (_) => _page(t)),
          ],
        ),
      ),
    ]);
  }
}
