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
import 'core/admin_dropdown_field.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_friendly_labels.dart';
import 'core/admin_money.dart';
import 'core/admin_ui.dart';
import 'core/admin_zone_passenger_services.dart';
import 'core/supabase_client.dart';
import 'core/admin_controls.dart';

void showPricingError(BuildContext context, Object error) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error is String ? error : friendlyError(error))));

/// Envíos se enciende entero (sus dos filas y la portada), con su propio interruptor.
bool hasOwnState(Json row) => !isParcelKey('${row['service_key']}');

/// Lo mismo que la casilla «Envíos · Paquetería» de Ciudades.
Future<void> saveParcels(PricingData d, List<Json> services, bool on) async {
  for (final row in zoneParcelServiceChanges(services, on)) {
    await supabase.rpc('admin_set_zone_service_env_v1', params: _zoneParams(row, d.channel, d.zoneId));
  }
  final order = d.landingOrder;
  // Al apagar no se toca la portada: sin las filas activas la app ya no lo muestra.
  if (on && order is List && !order.contains('delivery')) {
    await supabase.rpc('admin_update_zone_landing_order_env_v1', params: {
      'p_zone_id': d.zoneId,
      'p_channel': d.channel,
      'p_order': [...order, 'delivery'],
    });
  }
}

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

/// «Poner Activo / Muy pronto / Apagado» desde la lista.
Future<void> saveServiceState(Json row, String state, {required String channel, required String zoneId}) =>
    _saveZone(row, _withState(row, state), channel: channel, zoneId: zoneId);

Future<bool> showServiceEditor(BuildContext context, PricingData data,
        {Json? row, required String channel, required bool canFares}) async {
  // Los escalones se guardan aparte: aunque después se cancele, la lista tiene que releerse.
  var stepsSaved = false;
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => _ServiceDialog(
        data: data, row: row, channel: channel, canFares: canFares, onStepsSaved: () => stepsSaved = true),
  );
  return saved == true || stepsSaved;
}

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
      {required this.data,
      required this.row,
      required this.channel,
      required this.canFares,
      required this.onStepsSaved});

  final PricingData data;
  final Json? row;
  final String channel;
  final bool canFares;
  final VoidCallback onStepsSaved;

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
  late String mode = priceMode(initial);
  late String tab = isNew ? 'name' : 'price';
  late final keyCtrl = TextEditingController();
  late final name = TextEditingController(text: '${row?['name'] ?? ''}');
  late final description = TextEditingController(text: '${row?['description'] ?? ''}');
  late final order = TextEditingController(text: '${row?['sort_order'] ?? 100}');
  late final km = TextEditingController(text: '5');
  late final boxes = <String, _FareBox>{
    if (!isNew && widget.canFares)
      for (final m in ['offer', 'fixed']) m: _FareBox(d, key, m),
  };
  late bool parcels = d.parcelsOn;
  late final steps = <String, List<Json>>{...d.steps};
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
    setState(() {
      saving = true;
      error = null;
    });
    try {
      // Siempre se guarda el servicio completo; las tarifas, solo las que cambiaron.
      if (!vehicleKey) {
        // El nombre y la descripción son del catálogo; en Prueba solo se crean si es nuevo.
        if (!catalogLocked) {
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
        await _saveZone(initial, next, channel: widget.channel, zoneId: d.zoneId);
        if (parcels != d.parcelsOn) {
          await saveParcels(d, [for (final s in d.services) s['service_key'] == key ? next : s], parcels);
        }
      }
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
          error = friendlyError(e);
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

  List<Widget> _tierLines(List<Json> tiers) {
    final last = numOf(tiers.last['up_to_km']) ?? 0, top = numOf(tiers.last['fare']) ?? 0;
    final next = fareAmount(null, tiers, last + 1, 0);
    return [
      for (final t in tiers)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text('Hasta ${numText(t['up_to_km'])} km: ${adminMoney(numOf(t['fare']) ?? 0, d.currency)}'),
        ),
      if (next != null)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(next > top
              ? 'Más de ${numText(last)} km: suma ${adminMoney(next - top, d.currency)} por cada km que empieza'
              : 'Más de ${numText(last)} km: ${adminMoney(top, d.currency)}'),
        ),
    ];
  }

  Widget _box(_FareBox b) {
    final kilometers = numOf(km.text);
    final tiers = steps[fareKey(d.fares, d.zoneId, key, b.mode)];
    final byTiers = (tiers ?? const []).isNotEmpty;
    final rule = {
      for (final e in _fareFields.entries) e.value.$1: b.value(e.key),
    };
    // Si la tarifa queda apagada no se sabe cuál se usará: no se muestra el precio.
    final price = kilometers == null || !b.valid || !b.active
        ? null
        : fareAmount(rule, tiers, kilometers, d.increment);
    // Con escalones, base, km, mínimo, minuto y multiplicador no se cobran: no se muestran.
    final main = byTiers ? ['commission'] : ['base', 'km', 'min', 'commission'];
    return Container(
      key: ValueKey('fare-${b.mode}'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(border: Border.all(color: adminUiLine), borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(b.mode == 'offer' ? 'Con ofertas' : 'Precio fijo', style: const TextStyle(fontWeight: FontWeight.w800)),
        if (b.note.isNotEmpty) Text(b.note, style: const TextStyle(fontSize: 12, color: adminUiMuted)),
        if (byTiers) ..._tierLines(tiers!),
        for (final f in main) _number(b.fields[f]!, _fareFields[f]!.$2),
        if (!byTiers) ExpansionTile(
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
          if (shownBoxes.any((b) => (steps[fareKey(d.fares, d.zoneId, key, b.mode)] ?? const []).isNotEmpty))
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: SvNote(
                  'Mandan los escalones. El precio base, el precio por km y el mínimo no se cobran. '
                  'Para volver a ellos, borra todos los escalones.',
                  svGreen, Icons.stacked_line_chart_rounded),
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
                      child: AdminDistanceFaresEditor(
                          channel: widget.channel,
                          zone: d.zone,
                          services: [row!],
                          onSaved: (service, saved) {
                            widget.onStepsSaved();
                            if (mounted) setState(() => steps[service] = saved);
                          }),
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
    final state = appState(draft);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('En ${d.zoneName}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: adminUiMuted)),
      if (isNew || hasOwnState(row!))
        for (final (e, help) in const [
          ('Activo', 'Se puede pedir.'),
          ('Muy pronto', 'No se ve en la app ni se puede pedir.'),
          ('Apagado', 'Nadie lo ve.'),
        ])
          ListTile(
            contentPadding: EdgeInsets.zero,
            selected: state == e,
            leading: Icon(state == e ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                color: state == e ? adminUiBlue : const Color(0xFF98A2B3)),
            title: Text(e, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: adminUiInk)),
            subtitle: Text(help, style: const TextStyle(fontSize: 12, color: adminUiMuted)),
            onTap: () => setState(() => draft = _withState(draft, e)),
          )
      else ...[
        _switch('coming_soon', 'Mostrar «Muy pronto» en ${d.zoneName}', help: 'No se ve en la app ni se puede pedir.'),
      ],
      _switch('driver_visible', 'Lo ven los conductores'),
      _switch('scheduled_enabled', 'Se puede programar', fallback: true),
      _switch('allow_bidding', 'Permitir ofertas', fallback: true),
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
    final state = isNew ? appState(draft) : d.stateOf(draft);
    final tabs = [
      ('price', 'Precio', null),
      if (!vehicleKey) ('seen', 'Quién lo ve', null),
      if (!vehicleKey) ('name', 'Nombre y vehículo', null),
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
            if (!isNew && !vehicleKey && !hasOwnState(row!))
              AdminSwitchTile(
                contentPadding: EdgeInsets.zero,
                value: parcels,
                onChanged: saving ? null : (v) => setState(() => parcels = v),
                title: const Text('Envíos encendido', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                subtitle: Text(
                    parcels == d.parcelsOn
                        ? parcels
                            ? 'Se puede pedir en ${d.zoneName}.'
                            : 'Nadie lo ve en ${d.zoneName}.'
                        : 'Toca Guardar para ${parcels ? 'encenderlo' : 'apagarlo'} en ${d.zoneName}.',
                    style: const TextStyle(fontSize: 12)),
              ),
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
