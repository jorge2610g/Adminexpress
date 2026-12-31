import 'package:flutter/material.dart';

import 'admin_module_ui.dart';

import 'admin_distance_fares.dart';
import 'admin_environment_store.dart';
import 'admin_people_board.dart';
import 'admin_pricing_model.dart';
import 'admin_pricing_page.dart';
import 'admin_pricing_services.dart' show serviceStateColors;
import 'admin_services_dialogs.dart' show SvChip, SvNote;
import 'admin_services_model.dart';
import 'admin_zone_access.dart';
import 'core/admin_dropdown_field.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_friendly_labels.dart';
import 'core/admin_money.dart';
import 'core/admin_zone_passenger_services.dart';
import 'core/admin_ui.dart';
import 'core/supabase_client.dart';
import 'core/admin_controls.dart';

void showPricingError(BuildContext context, Object error) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error is String ? error : friendlyError(error))));

/// Envíos y sus vehículos solo se ponen «Activo» o «Apagado».
bool isParcelRow(Json row) => row['service_key'] == 'parcel' || parcelVehicleKeys.contains(row['service_key']);

Map<String, dynamic> _zoneParams(Json row, String channel, String zoneId) => {
      'p_channel': channel,
      'p_zone_id': zoneId,
      'p_service_key': row['service_key'],
      'p_enabled': row['enabled'] == true,
      'p_passenger_visible': row['passenger_visible'] == true,
      'p_driver_visible': row['driver_visible'] == true,
      'p_allow_bidding': row['allow_bidding'] != false,
      'p_allow_fixed_price': row['allow_fixed_price'] != false,
      'p_scheduled_enabled': row['scheduled_enabled'] != false,
      'p_sort_order': int.tryParse('${row['sort_order'] ?? ''}') ?? 100,
    };

Json _withState(Json row, String state) => {
      ...row,
      'coming_soon': state == 'Muy pronto',
      if (state != 'Muy pronto') 'enabled': state == 'Activo',
      if (state != 'Muy pronto') 'passenger_visible': state == 'Activo',
    };

Future<void> _saveZone(Json before, Json after, {required String channel, required String zoneId}) async {
  await supabase.rpc('admin_set_zone_service_env_v1', params: _zoneParams(after, channel, zoneId));
  if ((after['coming_soon'] == true) != (before['coming_soon'] == true)) {
    await supabase.rpc('admin_set_zone_service_coming_soon_env_v1', params: {
      'p_channel': channel,
      'p_zone_id': zoneId,
      'p_service_key': after['service_key'],
      'p_coming_soon': after['coming_soon'] == true,
    });
  }
}

/// La ciudad no puede quedarse sin ningún módulo en el inicio (la misma regla de Ciudades).
Future<void> _checkNotLast(PricingData d, String channel, String module) async {
  if (module != 'ride' && d.landingOrder.contains('ride') && d.rideServices.any(zonePassengerServiceActive)) return;
  if (module != 'delivery' && d.parcelState == 'Activo') return;
  if (d.landingOrder.contains('market')) {
    final market = zoneMarketOpenReadiness(
        await supabase.rpc('admin_zone_market_open_v1', params: {'p_zone_id': d.zoneId, 'p_channel': channel}));
    if (market?.channelEnabled == true) return;
  }
  throw 'La ciudad necesita al menos un servicio. Activa otro antes de apagar este.';
}

/// Pone o quita un módulo del inicio de la app en el entorno elegido.
Future<void> _saveLanding(PricingData d, String module, bool on, {required String channel}) async {
  final order = d.landingOrder;
  if (order.contains(module) == on) return;
  await supabase.rpc('admin_update_zone_landing_order_env_v1', params: {
    'p_zone_id': d.zoneId,
    'p_channel': channel,
    'p_order': on ? [...order, module] : [...order.where((m) => m != module)],
  });
}

/// Si apagar esa categoría deja a Viajes sin ninguna.
bool _lastRide(PricingData d, Json row) =>
    d.landingOrder.contains('ride') &&
    appState(row) != 'Apagado' &&
    !d.rideServices.any((s) => s['service_key'] != row['service_key'] && zonePassengerServiceActive(s));

/// Enciende o apaga Envíos como lo hace Ciudades: «parcel», «delivery» y el inicio juntos. No toca Viajes.
Future<void> _saveParcelModule(PricingData d, bool on, {required String channel, Json? parcel}) async {
  if (!on) await _checkNotLast(d, channel, 'delivery');
  final rows = {
    for (final key in zonePassengerParcelServiceKeys)
      if (d.service(key) != null) key: key == 'parcel' && parcel != null ? parcel : d.service(key)!,
  };
  final changes = {
    for (final c in zonePassengerServiceChanges(
        services: rows.values.toList(), rides: false, parcels: on, countryCode: '${d.zone['country_code'] ?? ''}'))
      c['service_key']: c,
  };
  for (final key in zonePassengerParcelServiceKeys) {
    final before = d.service(key) ?? <String, dynamic>{};
    final change = changes[key];
    // Desde el editor, «parcel» se guarda también por lo demás que se cambió.
    final edited = key == 'parcel' && parcel != null && !identical(parcel, d.service(key));
    if (change == null && !edited && before['coming_soon'] != true) continue;
    await _saveZone(before, {...?(change ?? rows[key]), 'coming_soon': false}, channel: channel, zoneId: d.zoneId);
  }
  await _saveLanding(d, 'delivery', on, channel: channel);
}

/// «Poner Activo / Muy pronto / Apagado». [edited] trae lo demás que se cambió en el editor.
Future<void> saveServiceState(PricingData d, Json row, String state, {required String channel, Json? edited}) async {
  final key = '${row['service_key']}';
  final next = edited ?? row;
  if (key == 'parcel') return _saveParcelModule(d, state == 'Activo', channel: channel, parcel: next);
  if (parcelVehicleKeys.contains(key)) {
    final block = state == 'Activo' ? null : d.vehicleOffBlock(key);
    if (block != null) throw block;
    final after = {...next, 'enabled': state == 'Activo', if (state == 'Activo') 'coming_soon': false};
    return _saveZone(row, after, channel: channel, zoneId: d.zoneId);
  }
  final last = state == 'Apagado' && _lastRide(d, row);
  if (last) await _checkNotLast(d, channel, 'ride');
  await _saveZone(row, _withState(next, state), channel: channel, zoneId: d.zoneId);
  if (state == 'Activo') await _saveLanding(d, 'ride', true, channel: channel);
  if (last) await _saveLanding(d, 'ride', false, channel: channel);
}

Future<bool> showServiceEditor(BuildContext context, PricingData data,
        {Json? row,
        required String channel,
        required bool canFares,
        AdminPricingAccess access = AdminPricingAccess.full}) async =>
    await showDialog<bool>(
      context: context,
      builder: (_) => _ServiceDialog(data: data, row: row, channel: channel, canFares: canFares, access: access),
    ) ==
    true;

const _fareFields = {
  'base': ('base_fare', 'Base', '5'),
  'km': ('per_km', 'Por km', '1'),
  'min': ('minimum_fare', 'Mínimo', '5'),
  'commission': ('commission_percent', 'Comisión de Express · %', '0'),
  'minute': ('per_minute', 'Por minuto', '0'),
  'surge': ('surge_multiplier', 'Multiplicador fijo', '1'),
};

/// La tarifa de un modo (ofertas o precio fijo) mientras se edita.
class _FareBox {
  _FareBox(PricingData d, String key, this.mode) {
    own = zoneFare(d.fares, d.zoneId, key, mode);
    final used = fareKey(d.fares, d.zoneId, key, mode);
    final rule = own ?? effectiveFare(d.fares, d.zoneId, used, mode);
    note = own != null
        ? ''
        : rule == null
            ? 'Sin tarifa propia.'
            : 'Sin tarifa propia: hoy usa otra. Si cambias algo se guarda la de este servicio.';
    for (final e in _fareFields.entries) {
      fields[e.key] = TextEditingController(text: rule == null ? e.value.$3 : numText(rule[e.value.$1] ?? e.value.$3));
    }
    active = own == null || own!['active'] != false;
    _start = _snapshot;
  }

  final String mode;
  Json? own;
  String note = '';
  bool active = true;
  final fields = <String, TextEditingController>{};
  late final String _start;

  // Se comparan los números: reescribir «1000» como «1000.0» no es un cambio.
  String get _snapshot => [for (final f in fields.values) numOf(f.text) ?? f.text, '$active'].join('|');
  bool get changed => _snapshot != _start;
  bool get valid => fields.values.every((c) => (numOf(c.text) ?? -1) >= 0);
  double value(String key) => numOf(fields[key]!.text) ?? 0;

  void dispose() {
    for (final c in fields.values) {
      c.dispose();
    }
  }
}

class _ServiceDialog extends StatefulWidget {
  const _ServiceDialog(
      {required this.data, required this.row, required this.channel, required this.canFares, required this.access});
  final AdminPricingAccess access;

  final PricingData data;
  final Json? row;
  final String channel;
  final bool canFares;

  @override
  State<_ServiceDialog> createState() => _ServiceDialogState();
}

class _ServiceDialogState extends State<_ServiceDialog> {
  PricingData get d => widget.data;
  Json? get row => widget.row;
  bool get isNew => row == null;
  late final String key = '${row?['service_key'] ?? ''}';
  late final bool vehicleKey = parcelVehicleKeys.contains(key);
  late final Json initial = row ??
      {
        'vehicle_type': 'motorcycle',
        'enabled': false,
        'passenger_visible': false,
        'driver_visible': false,
        'scheduled_enabled': true,
        'sort_order': 100,
      };
  late Json draft = {...initial};

  /// Estado elegido en un servicio que ya existe; `null` si no se tocó.
  String? picked;
  late String mode = priceMode(initial);
  AdminPricingAccess get access => widget.access;
  bool get _showPrice => !access.operator || (widget.canFares && access.editFares);
  late String tab = isNew ? 'name' : (_showPrice ? 'price' : 'seen');
  late final keyCtrl = TextEditingController();
  late final name = TextEditingController(text: '${row?['name'] ?? ''}');
  late final description = TextEditingController(text: '${row?['description'] ?? ''}');
  late final order = TextEditingController(text: '${row?['sort_order'] ?? 100}');
  late final km = TextEditingController(text: '5');
  late final boxes = <String, _FareBox>{
    if (!isNew && widget.canFares)
      for (final m in ['offer', 'fixed']) m: _FareBox(d, key, m),
  };
  bool saving = false;
  String? error;

  bool get catalogLocked => AdminEnvironmentStore(widget.channel).isPreview && !isNew;

  @override
  void dispose() {
    for (final c in [keyCtrl, name, description, order, km]) {
      c.dispose();
    }
    for (final b in boxes.values) {
      b.dispose();
    }
    super.dispose();
  }

  List<_FareBox> get shownBoxes => [
        for (final b in boxes.values)
          if (mode == 'both' || mode == b.mode) b,
      ];

  Json get _next => {
        ...draft,
        'service_key': isNew ? keyCtrl.text.trim() : key,
        'name': name.text.trim(),
        'description': description.text.trim(),
        'sort_order': int.tryParse(order.text.trim()) ?? 100,
      };

  Future<void> _save() async {
    final next = _next;
    if ('${next['service_key']}'.isEmpty || '${next['name']}'.isEmpty) {
      return setState(() => error = 'Escribe el nombre y la clave.');
    }
    if (isNew && d.service('${next['service_key']}') != null) {
      return setState(() => error = 'Ya hay un servicio con esa clave.');
    }
    final fares = shownBoxes.where((b) => b.changed).toList();
    if (fares.any((b) => !b.valid)) return setState(() => error = 'Revisa los números del precio.');
    final newState = isNew || picked == null || picked == d.stateOf(initial) ? null : picked;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      // Lo que no se puede apagar se avisa antes de guardar nada.
      if (newState == 'Apagado') {
        if (vehicleKey) {
          final block = d.vehicleOffBlock(key);
          if (block != null) throw block;
        } else if (key == 'parcel') {
          await _checkNotLast(d, widget.channel, 'delivery');
        } else if (_lastRide(d, initial)) {
          await _checkNotLast(d, widget.channel, 'ride');
        }
      }
      // Siempre se guarda el servicio completo; las tarifas, solo las que cambiaron.
      if (!vehicleKey && access.editServices) {
        // El nombre y la descripción son del catálogo; en Prueba solo se crean si es nuevo.
        // El operador no cambia el catálogo: solo lo de su ciudad.
        if (!catalogLocked && !access.operator) {
          await supabase.rpc('admin_upsert_service', params: {
            'p_id': row?['id'],
            'p_service_key': next['service_key'],
            'p_name': next['name'],
            'p_description': next['description'],
            'p_icon_key': 'local_taxi',
            'p_vehicle_type': next['vehicle_type'],
            'p_enabled': true,
            'p_allow_bidding': next['allow_bidding'] != false,
            'p_allow_fixed_price': next['allow_fixed_price'] != false,
            'p_passenger_visible': true,
            'p_driver_visible': true,
            'p_scheduled_enabled': next['scheduled_enabled'] != false,
            'p_sort_order': next['sort_order'],
          });
        }
        // Con un estado nuevo en Envíos, «parcel» se guarda junto con «delivery».
        if (newState == null) await _saveZone(initial, next, channel: widget.channel, zoneId: d.zoneId);
      }
      if (newState != null) await saveServiceState(d, initial, newState, channel: widget.channel, edited: next);
      if (isNew && appState(next) == 'Activo') await _saveLanding(d, 'ride', true, channel: widget.channel);
      if (next['service_key'] != 'delivery' && mode != priceMode(initial)) {
        await supabase.rpc('admin_set_zone_service_price_mode_env_v1', params: {
          'p_channel': widget.channel,
          'p_zone_id': d.zoneId,
          'p_service_key': next['service_key'],
          'p_price_mode': mode,
        });
      }
      for (final b in fares) {
        await supabase.rpc('admin_upsert_fare_rule', params: {
          'p_id': b.own?['id'],
          'p_scope_type': 'zone_service',
          'p_service_key': key,
          'p_zone_id': d.zoneId,
          'p_base_fare': b.value('base'),
          'p_per_km': b.value('km'),
          'p_per_minute': b.value('minute'),
          'p_minimum_fare': b.value('min'),
          'p_surge_multiplier': b.value('surge'),
          'p_commission_percent': b.value('commission'),
          'p_active': b.active,
          'p_price_mode': b.mode,
          'p_channel': widget.channel,
        });
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Servicio guardado para ${d.zoneName}.')));
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          saving = false;
          error = e is String ? e : friendlyError(e);
        });
      }
    }
  }

  Widget _number(TextEditingController c, String label) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: TextField(
          controller: c,
          onChanged: (_) => setState(() {}),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: label),
        ),
      );

  Widget _box(_FareBox b) {
    final kilometers = numOf(km.text);
    final steps = d.steps[fareKey(d.fares, d.zoneId, key, b.mode)];
    final rule = {
      for (final e in _fareFields.entries) e.value.$1: b.value(e.key),
    };
    // Si la tarifa queda apagada no se sabe cuál se usará: no se muestra el precio.
    final price = kilometers == null || !b.valid || !b.active
        ? null
        : fareAmount(rule, steps, kilometers, d.increment);
    final main = ['base', 'km', 'min', 'commission'];
    return Container(
      key: ValueKey('fare-${b.mode}'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(border: Border.all(color: adminUiLine), borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(b.mode == 'offer' ? 'Con ofertas' : 'Precio fijo', style: const TextStyle(fontWeight: FontWeight.w800)),
        if (b.note.isNotEmpty) Text(b.note, style: const TextStyle(fontSize: 12, color: adminUiMuted)),
        for (final f in main) _number(b.fields[f]!, _fareFields[f]!.$2),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: EdgeInsets.zero,
          shape: const Border(),
          title: const Text('Más opciones', style: TextStyle(fontSize: 13)),
          children: [
            for (final f in ['minute', 'surge']) _number(b.fields[f]!, _fareFields[f]!.$2),
            AdminSwitchTile(
              contentPadding: EdgeInsets.zero,
              value: b.active,
              onChanged: (v) => setState(() => b.active = v),
              title: const Text('Tarifa activa', style: TextStyle(fontSize: 13)),
            ),
          ],
        ),
        if (price != null)
          Text.rich(TextSpan(text: '${numText(kilometers)} km = ', children: [
            TextSpan(
                text: adminMoney(price, d.currency),
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: adminUiBlue)),
          ])),
      ]),
    );
  }

  Widget _priceTab() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (key != 'delivery')
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (m, label) in const [('both', 'Ambos'), ('offer', 'Solo ofertas'), ('fixed', 'Solo precio fijo')])
              AdminPillChoice(label: label, selected: mode == m, onSelected: (_) => setState(() => mode = m)),
          ]),
        if (mode == 'fixed')
          const SvNote('Express calcula el precio y el pasajero no puede cambiarlo.', svBlue, Icons.info_outline_rounded),
        if (isNew)
          const SvNote('Guarda el servicio y después pon su precio.', svBlue, Icons.info_outline_rounded),
        if (boxes.isNotEmpty) ...[
          const SizedBox(height: 12),
          if ((d.steps[key] ?? const []).isNotEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: SvNote('Este servicio cobra por tramos de distancia: reemplazan la base, el km y el mínimo.',
                  svAmber, Icons.stacked_line_chart_rounded),
            ),
          LayoutBuilder(builder: (_, c) {
            final all = shownBoxes;
            final two = all.length == 2 && c.maxWidth >= 520;
            final width = two ? (c.maxWidth - 12) / 2 : c.maxWidth;
            return Wrap(spacing: 12, runSpacing: 12, children: [
              for (final b in all) SizedBox(width: width, child: _box(b)),
            ]);
          }),
          _number(km, 'Probar con · km'),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(Icons.stacked_line_chart_rounded, size: 18),
              label: const Text('Precio por tramos de distancia'),
              onPressed: () => showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  contentPadding: const EdgeInsets.all(12),
                  content: SizedBox(
                    width: 560,
                    child: SingleChildScrollView(
                      child: AdminDistanceFaresEditor(channel: widget.channel, zone: d.zone, services: [row!]),
                    ),
                  ),
                  actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar'))],
                ),
              ),
            ),
          ),
        ],
      ]);

  Widget _switch(String field, String title, {String? help, bool fallback = false}) => AdminSwitchTile(
        contentPadding: EdgeInsets.zero,
        value: fallback ? draft[field] != false : draft[field] == true,
        onChanged: (v) => setState(() => draft[field] = v),
        title: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        subtitle: help == null ? null : Text(help, style: const TextStyle(fontSize: 12)),
      );

  Widget _seenTab() {
    final parcelRow = !isNew && isParcelRow(row!);
    final state = isNew ? appState(draft) : picked ?? d.stateOf(initial);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('En ${d.zoneName}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: adminUiMuted)),
      for (final (e, help) in [
        ('Activo', 'Se puede pedir.'),
        if (!parcelRow) ('Muy pronto', 'No se ve en la app ni se puede pedir.'),
        ('Apagado', 'Nadie lo ve.'),
      ])
        ListTile(
          contentPadding: EdgeInsets.zero,
          selected: state == e,
          leading: Icon(state == e ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
              color: state == e ? adminUiBlue : const Color(0xFF98A2B3)),
          title: Text(e, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: adminUiInk)),
          subtitle: Text(help, style: const TextStyle(fontSize: 12, color: adminUiMuted)),
          onTap: () => setState(() => isNew ? draft = _withState(draft, e) : picked = e),
        ),
      // En los vehículos solo se elige el estado; en Envíos los conductores siguen al estado.
      if (!vehicleKey) ...[
        if (!parcelRow) _switch('driver_visible', 'Lo ven los conductores'),
        _switch('scheduled_enabled', 'Se puede programar', fallback: true),
        // Ofertas o precio fijo son parte del precio.
        if (!access.operator || access.editFares) _switch('allow_bidding', 'Permitir ofertas', fallback: true),
      ],
    ]);
  }

  Widget _nameTab() {
    final vehicle = '${draft['vehicle_type'] ?? 'motorcycle'}';
    const vehicles = {'motorcycle': 'Moto', 'car': 'Auto', 'xl': 'XL', 'any': 'Cualquiera'};
    final fields = <Widget>[
      TextField(controller: name, decoration: const InputDecoration(labelText: 'Nombre', hintText: 'Ej. Moto Express')),
      if (isNew)
        TextField(
            controller: keyCtrl,
            decoration: const InputDecoration(
                labelText: 'Clave (no se puede cambiar después)', hintText: 'motorcycle')),
      AdminDropdownField<String>(
        initialValue: vehicle,
        decoration: const InputDecoration(labelText: 'Vehículo'),
        items: [
          for (final e in {
            ...vehicles,
            if (!vehicles.containsKey(vehicle))
              vehicle: friendlyVehicle(vehicle).isEmpty ? 'Sin vehículo' : friendlyVehicle(vehicle),
          }.entries)
            DropdownMenuItem(value: e.key, child: Text(e.value)),
        ],
        onChanged: catalogLocked ? null : (v) => setState(() => draft['vehicle_type'] = v),
      ),
      TextField(
          controller: description,
          enabled: !catalogLocked,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Descripción')),
      TextField(
          controller: order,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Orden en la app')),
    ];
    // En la computadora, de tres en tres.
    return LayoutBuilder(builder: (_, box) {
      final width = box.maxWidth >= 560 ? (box.maxWidth - 20) / 3 : box.maxWidth;
      return Wrap(spacing: 10, runSpacing: 10, children: [for (final f in fields) SizedBox(width: width, child: f)]);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = isNew ? appState(draft) : picked ?? d.stateOf(initial);
    final tabs = [
      if (_showPrice) ('price', 'Precio', null),
      if (access.editServices) ('seen', 'Quién lo ve', null),
      if (!vehicleKey && !access.operator) ('name', 'Nombre y vehículo', null),
    ];
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
      titlePadding: adminTitlePadding(context), title: AdminDialogHeader(busy: saving, 
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(isNew ? 'Nuevo servicio' : '${row!['name']}'),
          Text([friendlyVehicle('${initial['vehicle_type'] ?? ''}'), d.zoneName].where((t) => t.isNotEmpty).join(' · '),
              style: const TextStyle(fontSize: 12.5, color: adminUiMuted)),
        ]),
      ),
      content: SizedBox(
        width: 660,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (!isNew) Align(alignment: Alignment.centerLeft, child: SvChip(state, serviceStateColors[state]!)),
            CountTabs(tabs: tabs, value: tab, onChanged: (v) => setState(() => tab = v)),
            const SizedBox(height: 14),
            switch (tab) { 'seen' => _seenTab(), 'name' => _nameTab(), _ => _priceTab() },
            if (error != null) SvNote(error!, svRed, Icons.error_outline_rounded),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: saving ? null : () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton.icon(
          onPressed: saving ? null : _save,
          icon: const Icon(Icons.save_outlined, size: 18),
          label: Text(saving ? 'Guardando…' : 'Guardar'),
        ),
      ],
    );
  }
}
