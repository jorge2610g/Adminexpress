import 'package:flutter/material.dart';

import 'admin_module_ui.dart';
import 'admin_pricing_model.dart';
import 'admin_pricing_page.dart';
import 'admin_pricing_service_dialog.dart' show showPricingError;
import 'core/admin_dropdown_field.dart';
import 'core/supabase_client.dart';
import 'core/admin_controls.dart';

/// Tarifas generales y por servicio: se usan cuando la ciudad no tiene una propia.
Future<void> showBackupFares(BuildContext context, PricingData d) async {
  var fares = d.fares;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(builder: (context, update) {
      Future<void> edit([Json? row]) async {
        if (!await _editFare(context, d, fares, row)) return;
        final next = rowList(await supabase.rpc('admin_fare_list', params: {'p_channel': d.channel}))
            .where((f) => f['zone_id'] == null || '${f['zone_id']}' == d.zoneId)
            .toList();
        if (context.mounted) update(() => fares = next);
      }

      final backup = [for (final f in fares) if (f['scope_type'] != 'zone_service') f];
      return AlertDialog(
        titlePadding: adminTitlePadding(context), title: const AdminDialogHeader(child: Text('Tarifas de respaldo')),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (backup.isEmpty) const Text('No hay tarifas de respaldo.'),
              for (final f in backup)
                AdminRow(
                  icon: Icons.payments_outlined,
                  title: f['scope_type'] == 'global' ? 'General' : d.nameOf('${f['service_key']}'),
                  subtitle: 'Base ${f['base_fare']} · km ${f['per_km']} · minuto ${f['per_minute']} · '
                      'mínimo ${f['minimum_fare']} · comisión ${f['commission_percent']} %'
                      '${f['price_mode'] == 'fixed' ? ' · precio fijo' : ''}${f['active'] == false ? ' · apagada' : ''}',
                  onTap: () => edit(f),
                ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(
                  key: const ValueKey('fare-new-inline'),
                  onPressed: () => edit(),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Nueva tarifa'),
                ),
              ),
            ]),
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cerrar'))],
      );
    }),
  );
}

Future<bool> _editFare(BuildContext context, PricingData d, List<Json> existing, [Json? row]) async {
  final services = d.services;
  var scope = row?['scope_type']?.toString() ?? 'service';
  var fareMode = (row?['price_mode'] ?? 'offer').toString();
  // Solo puede haber una tarifa por servicio y zona.
  bool hasZoneRule(String? key) => existing.any((f) =>
      f['scope_type'] == 'zone_service' &&
      f['service_key']?.toString() == key &&
      '${f['zone_id']}' == d.zoneId &&
      (f['price_mode'] ?? 'offer').toString() == fareMode &&
      f['id'] != row?['id']);
  var service = row?['service_key']?.toString() ??
      (services.isNotEmpty ? '${services.first['service_key']}' : 'motorcycle');
  var active = row?['active'] != false;
  final fields = {
    for (final (key, value) in const [
      ('base_fare', '5'),
      ('per_km', '1'),
      ('per_minute', '0'),
      ('minimum_fare', '5'),
      ('surge_multiplier', '1'),
      ('commission_percent', '0'),
    ])
      key: TextEditingController(text: row?[key]?.toString() ?? value),
  };
  const labels = {
    'base_fare': 'Tarifa base',
    'per_km': 'Precio por km',
    'per_minute': 'Precio por minuto',
    'minimum_fare': 'Tarifa mínima',
    'surge_multiplier': 'Multiplicador fijo',
    'commission_percent': 'Comisión %',
  };
  final save = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setLocal) => AlertDialog(
        titlePadding: adminTitlePadding(context), title: AdminDialogHeader(child: Text(row == null ? 'Nueva tarifa' : 'Editar tarifa')),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              AdminDropdownField<String>(
                initialValue: fareMode,
                decoration: const InputDecoration(
                    labelText: 'Esta tarifa es para',
                    helperText: 'Si no hay tarifa de precio fijo se usa la de ofertas.',
                    helperMaxLines: 2),
                items: const [
                  DropdownMenuItem(value: 'offer', child: Text('Ofertas')),
                  DropdownMenuItem(value: 'fixed', child: Text('Precio fijo')),
                ],
                onChanged: (v) => setLocal(() => fareMode = v ?? fareMode),
              ),
              const SizedBox(height: 10),
              AdminDropdownField<String>(
                initialValue: scope,
                decoration: const InputDecoration(labelText: 'Vale para'),
                items: [
                  DropdownMenuItem(value: 'zone_service', child: Text('Un servicio en ${d.zoneName}')),
                  const DropdownMenuItem(value: 'service', child: Text('Un servicio, en todas las ciudades')),
                  const DropdownMenuItem(value: 'global', child: Text('Todos los servicios')),
                ],
                onChanged: (v) => setLocal(() => scope = v ?? scope),
              ),
              if (scope != 'global') ...[
                const SizedBox(height: 10),
                AdminDropdownField<String>(
                  initialValue: service,
                  decoration: const InputDecoration(labelText: 'Servicio'),
                  items: [
                    for (final s in services)
                      DropdownMenuItem(
                        value: '${s['service_key']}',
                        child: Text('${s['name']}'
                            '${scope == 'zone_service' && hasZoneRule('${s['service_key']}') ? ' · ya tiene tarifa' : ''}'),
                      ),
                  ],
                  onChanged: (v) => setLocal(() => service = v ?? service),
                ),
              ],
              for (final e in fields.entries) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: e.value,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: labels[e.key]),
                ),
              ],
              AdminSwitchTile(
                contentPadding: EdgeInsets.zero,
                value: active,
                onChanged: (v) => setLocal(() => active = v),
                title: const Text('Tarifa activa'),
              ),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Guardar')),
        ],
      ),
    ),
  );
  var saved = false;
  if (save == true && context.mounted) {
    if (scope == 'zone_service' && hasZoneRule(service)) {
      showPricingError(context, 'Ese servicio ya tiene una tarifa en esta zona.');
    } else if (fields.values.any((c) => (numOf(c.text) ?? -1) < 0)) {
      showPricingError(context, 'Revisa los números de la tarifa.');
    } else {
      try {
        await supabase.rpc('admin_upsert_fare_rule', params: {
          'p_id': row?['id'],
          'p_scope_type': scope,
          'p_service_key': scope == 'global' ? null : service,
          'p_zone_id': scope == 'zone_service' ? d.zoneId : null,
          for (final e in fields.entries) 'p_${e.key}': numOf(e.value.text),
          'p_active': active,
          'p_price_mode': fareMode,
          'p_channel': d.channel,
        });
        saved = true;
      } catch (e) {
        if (context.mounted) showPricingError(context, e);
      }
    }
  }
  for (final c in fields.values) {
    c.dispose();
  }
  return saved;
}
