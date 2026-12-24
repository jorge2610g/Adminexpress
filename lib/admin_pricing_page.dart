import 'package:flutter/material.dart';

import 'admin_module_ui.dart';
import 'admin_pricing_rules.dart';
import 'admin_operator_fares.dart';
import 'admin_pricing_charges.dart';
import 'admin_pricing_demand.dart';
import 'admin_pricing_model.dart';
import 'admin_pricing_places.dart';
import 'admin_pricing_services.dart';
import 'admin_rules.dart';
import 'admin_services_dialogs.dart' show SvNote;
import 'admin_services_model.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_ui.dart';
import 'core/supabase_client.dart';

/// Lo que comparten las pestañas de «Servicios y precios» de la ciudad elegida.
class PricingData {
  const PricingData({required this.zone, required this.services, this.fares = const [], this.increment, this.previewIncrement, this.steps = const {}});

  final Json zone;
  final List<Json> services;
  final List<Json> fares;

  /// Redondeo de la moneda; `null` si no se pudo leer (la calculadora no muestra precio).
  final double? increment;

  /// Redondeo de las cuentas de Prueba; solo se lee con ese entorno elegido.
  final double? previewIncrement;

  /// Las tarifas y tramos no tienen entorno; el redondeo sí.
  String get previewNote => increment != null && previewIncrement == increment
      ? 'Las cuentas de Prueba cobran las mismas tarifas que Producción.'
      : previewIncrement == null || increment == null
          ? 'Aquí ves los precios de Producción.'
          : 'Aquí ves los precios de Producción. Las cuentas de Prueba redondean distinto.';

  /// Tramos por distancia de cada servicio; falta la clave si no se pudieron leer.
  final Map<String, List<Json>> steps;

  String get zoneId => '${zone['id']}';
  String get zoneName => '${zone['name'] ?? 'Zona'}';
  String get currency => '${zone['currency_code'] ?? 'BOB'}';

  Json? service(String key) => services.where((s) => s['service_key'] == key).firstOrNull;

  /// Los envíos por vehículo siguen a «parcel»: solo se muestran si está en la app de la ciudad.
  List<Json> get shown {
    final parcel = service('parcel');
    final parcelOn = parcel != null && appState(parcel) != 'Apagado';
    return [
      for (final s in services)
        if (!parcelVehicleKeys.contains(s['service_key']) || parcelOn) s,
    ];
  }

  String stateOf(Json s) => appState(parcelVehicleKeys.contains(s['service_key']) ? service('parcel') ?? s : s);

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
  if (!canFares) return PricingData(zone: zone, services: services);
  // Las tarifas son las mismas para Prueba y Producción.
  final fares = rowList(await supabase.rpc('admin_fare_list'))
      .where((f) => f['zone_id'] == null || '${f['zone_id']}' == zoneId)
      .toList();
  double? increment;
  try {
    final raw = await supabase.rpc('admin_fare_rounding_get',
        params: {'p_currency': '${zone['currency_code'] ?? 'BOB'}'.toUpperCase(), 'p_channel': 'production'});
    increment = numOf((raw as Map)['increment']);
  } catch (_) {}
  double? previewIncrement;
  if (channel == 'preview') {
    try {
      final raw = await supabase.rpc('admin_fare_rounding_get',
          params: {'p_currency': '${zone['currency_code'] ?? 'BOB'}'.toUpperCase(), 'p_channel': 'preview'});
      previewIncrement = numOf((raw as Map)['increment']);
    } catch (_) {}
  }
  final steps = <String, List<Json>>{};
  await Future.wait([
    for (final s in services)
      () async {
        final key = '${s['service_key']}';
        try {
          final raw = await supabase.rpc('admin_distance_fare_steps_get',
              params: {'p_channel': 'production', 'p_zone_id': zoneId, 'p_service_key': key});
          steps[key] = rowList((raw as Map)['steps']);
        } catch (_) {}
      }(),
  ]);
  return PricingData(
      zone: zone,
      services: services,
      fares: fares,
      increment: increment,
      previewIncrement: previewIncrement,
      steps: steps);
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
    this.localName = 'Restaurantes y Súper',
  });

  /// `services`, `places`, `fares` (operador), `demand`, `charges` y `rules`.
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

  /// Conteo de la demanda: solo administrador central.
  final bool demandSummary;
  final bool allowPreview;
  final VoidCallback? onOpenLocalDelivery;
  final String localName;

  static const labels = {
    'services': 'Servicios',
    'places': 'Lugares y horarios',
    'fares': 'Tarifas',
    'demand': 'Demanda',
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
            )),
        'places' => _withData((d) =>
            AdminPricingPlacesTab(
            allowPreview: widget.allowPreview,data: d, rules: rules, canEditRules: widget.canEditRules)),
        'fares' => AdminOperatorFaresPage(zoneId: widget.zoneId ?? '', zoneName: widget.operatorZone ?? 'Mi zona'),
        'demand' => AdminPricingDemandTab(zoneId: widget.zoneId, showSummary: widget.demandSummary),
        'charges' => _withData((d) => AdminPricingChargesTab(data: d)),
        _ => AdminPricingTripRulesTab(
            channel: widget.rulesChannel,
            zoneId: widget.zoneId,
            canEdit: widget.canEdit,
            canEditRules: widget.canEditRules,
            allowPreview: widget.allowPreview),
      };

  @override
  Widget build(BuildContext context) {
    final side = adminNarrow(context) ? 12.0 : 22.0;
    final selected = widget.tabs.indexOf(widget.selected);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (widget.tabs.contains('services'))
        FutureBuilder<PricingData?>(
          future: data,
          builder: (context, snapshot) {
            final d = snapshot.data;
            if (d == null) return const SizedBox.shrink();
            final active = d.shown.where((s) => d.stateOf(s) == 'Activo').length;
            return Padding(
              padding: EdgeInsets.fromLTRB(side, 8, side, 0),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  Text('$active ${active == 1 ? 'servicio activo' : 'servicios activos'} en ${d.zoneName}',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: adminUiMuted)),
                  FilledButton.icon(
                    onPressed: () async {
                      if (await showServiceEditor(context, d, channel: widget.channel, canFares: widget.canFares)) {
                        _reload();
                      }
                    },
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Nuevo servicio'),
                  ),
                ],
              ),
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
