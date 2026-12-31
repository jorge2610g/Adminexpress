import 'package:flutter/material.dart';
import 'core/admin_ui.dart';
import 'package:latlong2/latlong.dart';

import 'core/admin_controls.dart';
import 'admin_module_ui.dart';
import 'admin_polygon_editor.dart';
import 'admin_pricing_model.dart';
import 'admin_pricing_page.dart';
import 'admin_pricing_service_dialog.dart' show showPricingError;
import 'admin_rain_status_card.dart';
import 'admin_rules.dart';
import 'admin_zone_access.dart';
import 'admin_time_fares.dart';
import 'core/admin_dropdown_field.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_money.dart';
import 'core/supabase_client.dart';

const _placeTypes = {'airport': 'Aeropuerto', 'terminal': 'Terminal', 'custom': 'Otro sector especial'};

/// Lugares y horarios con precio propio y, donde se mide el clima, la lluvia.
class AdminPricingPlacesTab extends StatelessWidget {
  const AdminPricingPlacesTab(
      {super.key,
      required this.data,
      required this.rules,
      required this.canEditRules,
      this.allowPreview = true,
      this.access = AdminPricingAccess.full});

  final AdminPricingAccess access;

  final PricingData data;
  final AdminRulesController rules;
  final bool canEditRules;
  final bool allowPreview;

  /// El mismo círculo que usa el servidor para cobrar: 40 km alrededor de Trinidad.
  bool get _measuresRain {
    final lat = numOf(data.zone['center_latitude']), lng = numOf(data.zone['center_longitude']);
    return lat != null &&
        lng != null &&
        const Distance().as(LengthUnit.Meter, LatLng(lat, lng), const LatLng(-14.8333, -64.9)) <= 40000;
  }

  @override
  Widget build(BuildContext context) => AdminModulePage(children: [
        _Places(key: ValueKey('places-${data.channel}-${data.zoneId}'), data: data, canEdit: access.editFares),
        AdminTimeFaresEditor(
            key: ValueKey('time-fares-${data.zoneId}'),
            channel: data.channel,
            zone: data.zone,
            services: data.services,
            canEdit: access.editFares),
        // La lluvia se enciende con un interruptor: solo el principal.
        if (_measuresRain && !access.operator) ...[
          const AdminRuleNote('Por ahora solo mide el clima de Trinidad.', icon: Icons.beach_access_outlined),
          const Padding(padding: EdgeInsets.only(bottom: 14), child: AdminRainStatusCard()),
          AdminRulesPage(
            allowPreview: allowPreview,
            pickEnvironment: true,
            embedded: true,
            title: 'Adicional por lluvia',
            subtitle: '',
            channel: 'production',
            zoneId: data.zoneId,
            canEdit: canEditRules,
            controller: rules,
            groups: const [
              AdminRuleGroup('Cobro', ['rain_surcharge_enabled']),
            ],
          ),
        ],
      ]);
}

class _Places extends StatefulWidget {
  const _Places({super.key, required this.data, required this.canEdit});

  final PricingData data;
  final bool canEdit;

  @override
  State<_Places> createState() => _PlacesState();
}

class _PlacesState extends State<_Places> {
  List<Json>? rows;
  Object? error;

  PricingData get d => widget.data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final found = rowList(await supabase.rpc('admin_special_fare_list', params: {'p_zone_id': d.zoneId, 'p_channel': d.channel}));
      if (mounted) {
        setState(() {
          rows = found;
          error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = e);
    }
  }

  Map<String, dynamic> _params(Json row) => {
        'p_id': row['id'],
        'p_zone_id': d.zone['id'],
        'p_name': row['name'],
        'p_zone_type': row['zone_type'],
        'p_service_key': row['service_key'],
        'p_price_mode': row['price_mode'] ?? '*',
        'p_polygon': row['polygon'],
        'p_fixed_fare': row['fixed_fare'],
        'p_per_km': row['per_km'],
        'p_priority': row['priority'] ?? 100,
        'p_active': row['active'] != false,
      };

  Future<bool> _save(Map<String, dynamic> params) async {
    try {
      await supabase.rpc('admin_upsert_special_fare_zone', params: {...params, 'p_channel': d.channel});
      return true;
    } catch (e) {
      if (mounted) showPricingError(context, e);
      return false;
    } finally {
      await _load();
    }
  }

  Future<void> _edit([Json? row]) async {
    final params = await showDialog<Map<String, dynamic>>(
        context: context, builder: (_) => _PlaceDialog(data: d, row: row));
    if (params != null) await _save(params);
  }

  String _subtitle(Json row) => [
        _placeTypes[row['zone_type']] ?? 'Especial',
        row['service_key'] == '*' ? 'Todos los servicios' : d.nameOf('${row['service_key']}'),
        if (row['price_mode'] == 'offer') 'solo ofertas',
        if (row['price_mode'] == 'fixed') 'solo precio fijo',
        '${adminMoney(row['fixed_fare'], d.currency)}'
            '${row['per_km'] == null ? '' : ' + ${adminMoney(row['per_km'], d.currency)} por km'}',
        'prioridad ${row['priority'] ?? 100}',
      ].join(' · ');

  @override
  Widget build(BuildContext context) => AdminCard(
        title: 'Lugares con precio propio',
        subtitle: 'Si el viaje sale o llega ahí, manda este precio.',
        trailing: !widget.canEdit ? null : AdminSmallButtons(child: OutlinedButton.icon(
          onPressed: d.services.isEmpty ? null : () => _edit(),
          icon: const Icon(Icons.add_location_alt_outlined, size: 18),
          label: const Text('Agregar lugar'),
        )),
        children: [
          const Divider(height: 1),
          if (error != null)
            Text(friendlyError(error))
          else if (rows == null)
            const LinearProgressIndicator()
          else if (rows!.isEmpty)
            const Text('No hay lugares.'),
          for (final row in rows ?? const <Json>[])
            AdminRow(
              icon: switch (row['zone_type']) {
                'airport' => Icons.flight_rounded,
                'terminal' => Icons.directions_bus_rounded,
                _ => Icons.place_outlined,
              },
              title: '${row['name'] ?? 'Lugar'}',
              subtitle: _subtitle(row),
              // Interruptor y lápiz siempre a la derecha, como en la maqueta.
              value: !widget.canEdit ? null : Row(mainAxisSize: MainAxisSize.min, children: [
                Semantics(
                  label: 'Activa',
                  child: AdminSwitch(
                      value: row['active'] != false, onChanged: (v) => _save(_params({...row, 'active': v}))),
                ),
                const SizedBox(width: 6),
                IconButton(
                    tooltip: 'Editar',
                    icon: const Icon(Icons.edit_outlined, size: 20, color: adminUiInk),
                    onPressed: () => _edit(row)),
              ]),
              last: true,
              onTap: widget.canEdit ? () => _edit(row) : null,
            ),
        ],
      );
}

/// Devuelve los parámetros de `admin_upsert_special_fare_zone` o nada si se cancela.
class _PlaceDialog extends StatefulWidget {
  const _PlaceDialog({required this.data, this.row});

  final PricingData data;
  final Json? row;

  @override
  State<_PlaceDialog> createState() => _PlaceDialogState();
}

class _PlaceDialogState extends State<_PlaceDialog> {
  late final row = widget.row;
  late final name = TextEditingController(text: '${row?['name'] ?? ''}');
  late final fare = TextEditingController(text: '${row?['fixed_fare'] ?? ''}');
  late final perKm = TextEditingController(text: '${row?['per_km'] ?? ''}');
  late final priority = TextEditingController(text: '${row?['priority'] ?? 100}');
  late String type = '${row?['zone_type'] ?? 'airport'}';
  // '*' = todos los servicios, o precio fijo y ofertas.
  late String service = '${row?['service_key'] ?? '*'}';
  late String mode = '${row?['price_mode'] ?? '*'}';
  late bool active = row?['active'] != false;
  late List<LatLng> points = [
    for (final p in rowList(row?['polygon']))
      if (numOf(p['lat']) != null && numOf(p['lng']) != null) LatLng(numOf(p['lat'])!, numOf(p['lng'])!),
  ];

  @override
  void dispose() {
    for (final c in [name, fare, perKm, priority]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _field(TextEditingController c, String label, {bool number = true, String? hint}) => TextField(
        controller: c,
        onChanged: (_) => setState(() {}),
        keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : null,
        decoration: InputDecoration(labelText: label, hintText: hint),
      );

  Widget _choice(String label, String value, Map<String, String> items, ValueChanged<String> onChanged) =>
      AdminDropdownField<String>(
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [for (final e in items.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))],
        onChanged: (v) => v == null ? null : setState(() => onChanged(v)),
      );

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final lat = numOf(d.zone['center_latitude']), lng = numOf(d.zone['center_longitude']);
    final valid = points.length >= 3 && (numOf(fare.text) ?? 0) > 0 && name.text.trim().isNotEmpty;
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
      titlePadding: adminTitlePadding(context), title: AdminDialogHeader(child: Text(row == null ? 'Nuevo lugar con precio propio' : 'Editar lugar')),
      content: SizedBox(
        width: 640,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Si el origen o el destino entra en el dibujo, este precio manda sobre el normal de ${d.zoneName}. '
                'Si dos se cruzan, manda el de mayor prioridad.'),
            const SizedBox(height: 12),
            AdminFields([
            _field(name, 'Nombre', number: false, hint: 'Ej. Aeropuerto'),
            _choice('Tipo de lugar', type, _placeTypes, (v) => type = v),
            _choice(
                'Servicio',
                service,
                {'*': 'Todos los servicios', for (final s in d.services) '${s['service_key']}': '${s['name']}'},
                (v) => service = v),
            _choice('Modo de precio', mode,
                const {'*': 'Ofertas y precio fijo', 'offer': 'Solo ofertas', 'fixed': 'Solo precio fijo'},
                (v) => mode = v),
            _field(fare, 'Tarifa base · ${d.currency}'),
            _field(perKm, 'Por km · ${d.currency}'),
            _field(priority, 'Prioridad'),
            ]),
            const SizedBox(height: 6),
            const Text(
              'El viaje cuesta la tarifa base más el precio por km. Si dejas «Por km» vacío se usa el del servicio. '
              'Se respetan el mínimo y la demanda.',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
            const SizedBox(height: 12),
            AdminPolygonEditor(
              points: points,
              tone: type == 'airport'
                  ? const Color(0xFF7F56D9)
                  : type == 'terminal'
                      ? const Color(0xFF0E9384)
                      : const Color(0xFF2563EB),
              title: 'Dibuja el perímetro',
              initialCenter: lat != null && lng != null ? LatLng(lat, lng) : null,
              onAdd: (p) => setState(() => points = [...points, p]),
              onUndo: () => setState(() => points = points.sublist(0, points.length - 1)),
              onClear: () => setState(() => points = []),
            ),
            AdminSwitchTile(
              contentPadding: EdgeInsets.zero,
              value: active,
              onChanged: (v) => setState(() => active = v),
              title: const Text('Precio activo'),
            ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton.icon(
          onPressed: !valid
              ? null
              : () => Navigator.pop(context, <String, dynamic>{
                    'p_id': row?['id'],
                    'p_zone_id': d.zone['id'],
                    'p_name': name.text.trim(),
                    'p_zone_type': type,
                    'p_service_key': service,
                    'p_price_mode': mode,
                    'p_polygon': [for (final p in points) {'lat': p.latitude, 'lng': p.longitude}],
                    'p_fixed_fare': numOf(fare.text),
                    'p_per_km': perKm.text.trim().isEmpty ? null : numOf(perKm.text),
                    'p_priority': int.tryParse(priority.text.trim()) ?? 100,
                    'p_active': active,
                  }),
          icon: const Icon(Icons.save_outlined),
          label: const Text('Guardar'),
        ),
      ],
    );
  }
}
