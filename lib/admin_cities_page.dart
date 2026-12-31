import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import 'admin_control_sections.dart' show showAdminZonePaymentMethodsEditor;
import 'admin_country_coverage.dart';
import 'admin_environment_store.dart';
import 'admin_module_ui.dart';
import 'admin_people_board.dart';
import 'admin_polygon_editor.dart';
import 'admin_services_dialogs.dart' show SvChip, SvNote;
import 'admin_services_model.dart';
import 'admin_zone_access.dart';
import 'admin_zone_coverage_editor.dart';
import 'core/admin_map_tiles.dart';
import 'core/admin_controls.dart';
import 'core/admin_dropdown_field.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_service_bar_order.dart';
import 'core/admin_ui.dart';
import 'core/admin_zone_coverage_label.dart';
import 'core/admin_zone_coverage_layer.dart';
import 'core/admin_zone_passenger_services.dart';
import 'core/supabase_client.dart';
import 'partner_panel.dart';

part 'admin_cities_cards.dart';
part 'admin_cities_flows.dart';
part 'admin_cities_helpers.dart';

/// Ciudades y zonas de riesgo.
class AdminCitiesPage extends StatefulWidget {
  const AdminCitiesPage({
    super.key,
    this.channel = 'production',
    this.countryCode,
    this.zoneId,
    this.servicesChannel = 'production',
    this.allCities = false,
    this.initialTab = 0,
    this.access = AdminCityAccess.full,
  });

  final AdminCityAccess access;

  final String channel;
  final String? countryCode;
  final String? zoneId;
  final String servicesChannel;

  /// Todos ven solo la ciudad elegida arriba. El administrador central ve además las que el
  /// selector no ofrece (país sin ninguna ciudad abierta): si no, no podría volver a abrirlas.
  final bool allCities;
  final int initialTab;

  @override
  State<AdminCitiesPage> createState() => _AdminCitiesPageState();
}

typedef _CitiesData = ({
  List<Map<String, dynamic>> countries,
  List<Map<String, dynamic>> zones,
  List<Map<String, dynamic>> safety
});

class _AdminCitiesPageState extends State<AdminCitiesPage> {
  late int tab = widget.initialTab;
  int revision = 0;
  _CitiesData? data;
  Object? error;

  AdminEnvironmentStore get _environment => AdminEnvironmentStore(widget.channel);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AdminCitiesPage old) {
    super.didUpdateWidget(old);
    if (old.zoneId != widget.zoneId || old.countryCode != widget.countryCode) _load();
  }

  Future<_CitiesData> _fetch() async {
    final selected = widget.zoneId, code = widget.countryCode?.trim().toUpperCase();
    final countries = _environment.isPreview
        ? await _environment.previewList('service_countries')
        : _list(await supabase.rpc('admin_country_list'));
    var zones = <Map<String, dynamic>>[];
    if (_environment.isPreview) {
      zones = await _environment.previewList('service_zones');
    } else {
      final codes = widget.allCities
          ? [for (final c in countries) '${c['country_code']}'.toUpperCase()]
          : [if (code != null && code.isNotEmpty) code];
      for (final c in codes) {
        zones.addAll(_list(await supabase.rpc('admin_zone_list_for_country', params: {'p_country_code': c})));
      }
    }
    String country(Map<String, dynamic> z) => '${z['country_code']}'.trim().toUpperCase();
    final open = {for (final z in zones) if (z['active'] == true) country(z)};
    zones = zones
        .where((z) => '${z['id']}' == selected || (widget.allCities && !open.contains(country(z))))
        .toList();
    // Las zonas de riesgo no guardan ciudad: solo el principal.
    final safety = widget.access.operator || selected == null || selected.isEmpty
        ? <Map<String, dynamic>>[]
        : (_environment.isPreview
                ? await _environment.previewList('security_zones')
                : _list(await supabase.rpc('admin_security_zone_list')))
            .where((r) => '${r['zone_id']}' == selected)
            .toList();
    return (
      countries: [
        for (final c in countries)
          if (code == null || code.isEmpty || '${c['country_code']}'.trim().toUpperCase() == code) c
      ],
      zones: zones,
      safety: safety
    );
  }

  int _loads = 0;

  Future<void> _load() async {
    final load = ++_loads;
    try {
      final next = await _fetch();
      if (mounted && load == _loads) {
        setState(() {
          data = next;
          error = null;
          revision++;
        });
      }
    } catch (e) {
      if (mounted && load == _loads) setState(() => error = e);
    }
  }

  _CityFlows _flows(BuildContext context) {
    final zone = widget.zoneId, channel = widget.channel, services = widget.servicesChannel;
    return _CityFlows(context,
        channel: channel,
        servicesChannel: services,
        countryCode: widget.countryCode,
        access: widget.access,
        current: () => widget.zoneId == zone && widget.channel == channel && widget.servicesChannel == services);
  }

  Future<void> _run(Future<void> Function(_CityFlows flows) action) async {
    final flows = _flows(context);
    await action(flows);
    if (flows.saved) await _load();
  }

  Future<void> _countries() async {
    await showAdminPageWindow(context, AdminCountryCoveragePage(channel: widget.channel, countryCode: widget.countryCode), width: 620);
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) {
      return AdminModulePage(children: [
        if (error == null) const Center(child: CircularProgressIndicator()) else _Error(error: error, onRetry: _load),
      ]);
    }
    final side = adminNarrow(context) ? 12.0 : 22.0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // La cabecera va encima de las pestañas.
      if (!widget.access.operator) AdminHeaderLine(actions: [
        if (tab == 0)
          FilledButton.icon(
            onPressed: () => _run((f) => f.edit()),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Nueva ciudad'),
          )
        else
          FilledButton.icon(
            onPressed: () => _run((f) => f.editSafety()),
            icon: const Icon(Icons.add_moderator_outlined, size: 18),
            label: const Text('Nueva zona'),
          ),
      ]),
      if (!widget.access.operator) Padding(
        padding: EdgeInsets.fromLTRB(side, 6, side, 0),
        child: CountTabs(
          tabs: [('0', 'Ciudades', d.zones.length), ('1', 'Zonas de riesgo', d.safety.length)],
          value: '$tab',
          onChanged: (v) => setState(() => tab = int.parse(v)),
        ),
      ),
      Expanded(
        child: AdminTabsScope(
          child: tab == 0
            ? _CitiesTab(
                key: ValueKey('cities-$revision'),
                zones: d.zones,
                countries: d.countries,
                channel: widget.channel,
                servicesChannel: widget.servicesChannel,
                onRefresh: _load,
                onEdit: (zone) => _run((f) => f.edit(zone)),
                onPayments: (zone) async {
                  if (await showAdminZonePaymentMethodsEditor(context, zone, channel: widget.channel)) await _load();
                },
                onPartners: (zone) async {
                  await _flows(context).showPartners(zone);
                  if (mounted) await _load();
                },
                onCountries: _countries,
                access: widget.access,
              )
            : _RiskTab(
                rows: d.safety,
                onRefresh: _load,
                onEdit: (row) => _run((f) => f.editSafety(row)),
                onToggle: (row, active) => _run((f) => f.setSafetyActive(row, active)),
              ),
        ),
      ),
    ]);
  }
}
