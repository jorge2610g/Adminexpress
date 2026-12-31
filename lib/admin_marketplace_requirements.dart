import 'package:flutter/material.dart';

import 'admin_module_ui.dart';
import 'admin_people_board.dart' show PeopleAction;

import 'core/admin_money.dart';
import 'core/admin_controls.dart';
import 'core/admin_dropdown_field.dart';
import 'core/admin_ui.dart';
import 'core/supabase_client.dart';

class AdminMarketplaceRequirementsPage extends StatefulWidget {
  const AdminMarketplaceRequirementsPage({
    super.key,
    required this.channel,
    this.countryCode,
    this.zoneId,
    this.canEdit = true,
  });

  final bool canEdit;
  final String channel;
  final String? countryCode;
  final String? zoneId;

  @override
  State<AdminMarketplaceRequirementsPage> createState() =>
      _AdminMarketplaceRequirementsPageState();
}

class _AdminMarketplaceRequirementsPageState
    extends State<AdminMarketplaceRequirementsPage> {
  List<Map<String, dynamic>> zones = [];
  List<Map<String, dynamic>> requirements = [];
  String? zoneId;
  bool loading = true;

  List<Map<String, dynamic>> _rows(Object? value) => value is List
      ? value.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : <Map<String, dynamic>>[];

  @override
  void initState() {
    super.initState();
    zoneId = widget.zoneId;
    _load();
  }

  Future<void> _load() async {
    try {
      final countries = widget.countryCode == null
          ? adminCountryCodes
          : [widget.countryCode!];
      final zoneLists = await Future.wait(countries.map((country) => supabase
          .rpc('admin_zone_list_for_country',
              params: {'p_country_code': country})));
      final allZones = zoneLists.expand(_rows).toList();
      final activeZones = allZones.where((z) => z['active'] != false).toList();
      final selected = activeZones.any((z) => z['id']?.toString() == zoneId)
          ? zoneId
          : activeZones.isNotEmpty
              ? activeZones.first['id']?.toString()
              : null;
      final list = selected == null
          ? <Map<String, dynamic>>[]
          : _rows(await supabase.rpc(
              'admin_marketplace_restaurant_requirements',
              params: {'p_zone_id': selected, 'p_channel': widget.channel},
            ));
      if (mounted)
        setState(() {
          zones = activeZones;
          zoneId = selected;
          requirements = list;
          loading = false;
        });
    } catch (_) {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _selectZone(String? id) async {
    if (id == null) return;
    setState(() {
      zoneId = id;
      loading = true;
    });
    try {
      final rows = _rows(await supabase.rpc(
        'admin_marketplace_restaurant_requirements',
        params: {'p_zone_id': id, 'p_channel': widget.channel},
      ));
      if (mounted)
        setState(() {
          requirements = rows;
          loading = false;
        });
    } catch (error) {
      if (mounted) setState(() => loading = false);
      _snack('No se pudieron cargar los requisitos: $error');
    }
  }

  Future<void> _edit({Map<String, dynamic>? row}) async {
    final label = TextEditingController(text: row?['label']?.toString() ?? '');
    final description = TextEditingController(
      text: row?['description']?.toString() ?? '',
    );
    final order = TextEditingController(
      text: (row?['sort_order'] ?? 100).toString(),
    );
    bool required = row?['required'] != false;
    bool active = row?['active'] != false;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          titlePadding: adminTitlePadding(context), title: AdminDialogHeader(child: Text(row == null ? 'Añadir requisito' : 'Editar requisito')),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(
                  controller: label,
                  decoration:
                      const InputDecoration(labelText: 'Nombre del requisito'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: description,
                  maxLines: 3,
                  decoration: const InputDecoration(
                      labelText: 'Qué debe cargar el restaurante'),
                ),
                AdminSwitchTile(
                  contentPadding: EdgeInsets.zero,
                  value: required,
                  onChanged: (value) => setLocal(() => required = value),
                  title: const Text('Obligatorio'),
                ),
                AdminSwitchTile(
                  contentPadding: EdgeInsets.zero,
                  value: active,
                  onChanged: (value) => setLocal(() => active = value),
                  title: const Text('Activo'),
                ),
                TextField(
                  controller: order,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'Orden de aparición'),
                ),
              ]),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancelar')),
            FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Guardar')),
          ],
        ),
      ),
    );
    if (saved == true && zoneId != null) {
      try {
        await supabase
            .rpc('admin_marketplace_upsert_restaurant_requirement', params: {
          'p_id': row?['id'],
          'p_zone_id': zoneId,
          'p_channel': widget.channel,
          'p_label': label.text.trim(),
          'p_description': description.text.trim(),
          'p_required': required,
          'p_active': active,
          'p_sort_order': int.tryParse(order.text.trim()) ?? 100,
        });
        await _selectZone(zoneId);
      } catch (error) {
        _snack('No se pudo guardar: $error');
      }
    }
    label.dispose();
    description.dispose();
    order.dispose();
  }

  Future<void> _delete(Map<String, dynamic> row) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        titlePadding: adminTitlePadding(context), title: const AdminDialogHeader(child: Text('Eliminar requisito')),
        content: Text(
            '¿Eliminar “${row['label'] ?? 'este requisito'}”? Si ya se enviaron documentos, puedes desactivarlo para conservar el historial.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Eliminar')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await supabase.rpc('admin_marketplace_delete_restaurant_requirement',
          params: {'p_id': row['id']});
      if (zoneId != null) await _selectZone(zoneId);
    } catch (error) {
      _snack(error.toString().contains('documentos enviados')
          ? 'Ya hay documentos enviados. Desactiva este requisito para conservar el historial.'
          : 'No se pudo eliminar: $error');
    }
  }

  void _snack(String value) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(value)));

  @override
  Widget build(BuildContext context) => AdminRequirementsView(
        zones: zones,
        requirements: requirements,
        zoneId: zoneId,
        loading: loading,
        canEdit: widget.canEdit,
        onSelectZone: _selectZone,
        onAdd: () => _edit(),
        onEdit: (row) => _edit(row: row),
        onDelete: _delete,
        onToggle: (row) => _edit(row: {...row, 'active': row['active'] != true}),
      );
}

String _zoneLabel(Map<String, dynamic> z) {
  final country = '${z['country'] ?? z['country_code'] ?? ''}';
  return '${z['city'] ?? z['name'] ?? 'Ciudad'}${country.isEmpty ? '' : ' · $country'}';
}

/// Ventana «Requisitos de restaurantes»: ciudad, cifras y documentos que se piden.
/// Solo presentación; las acciones llegan por callbacks.
class AdminRequirementsView extends StatelessWidget {
  const AdminRequirementsView({
    super.key,
    required this.zones,
    required this.requirements,
    required this.zoneId,
    required this.loading,
    required this.onSelectZone,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
    required this.onToggle,
    this.canEdit = true,
  });

  final bool canEdit;

  final List<Map<String, dynamic>> zones;
  final List<Map<String, dynamic>> requirements;
  final String? zoneId;
  final bool loading;
  final Future<void> Function(String? id) onSelectZone;
  final VoidCallback onAdd;
  final void Function(Map<String, dynamic> row) onEdit;
  final void Function(Map<String, dynamic> row) onDelete;
  final void Function(Map<String, dynamic> row) onToggle;

  Widget _figure(String label, int value) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        decoration: BoxDecoration(
          border: Border.all(color: adminUiLine),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: adminUiMuted)),
          Text('$value', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: adminUiInk)),
        ]),
      );

  Widget _row(Map<String, dynamic> row) {
    final active = row['active'] == true;
    final desc = (row['description'] ?? '').toString();
    final color = active ? const Color(0xFF14804A) : const Color(0xFF475467);
    return AdminRow(
      icon: active ? Icons.description_outlined : Icons.pause_circle_outline,
      title: row['label']?.toString() ?? 'Requisito',
      subtitle: [row['required'] == true ? 'Obligatorio' : 'Opcional', if (desc.isNotEmpty) desc].join('\n'),
      value: AdminStatusPill(label: active ? 'Activo' : 'Desactivado', color: color),
      actions: !canEdit ? const [] : [
        PeopleAction(Icons.edit_outlined, 'Editar', () => onEdit(row)),
        PeopleAction(active ? Icons.pause_circle_outline : Icons.play_circle_outline,
            active ? 'Desactivar' : 'Activar', () => onToggle(row)),
        PeopleAction(Icons.delete_outline_rounded, 'Eliminar', () => onDelete(row)),
      ],
      last: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeCount = requirements.where((r) => r['active'] == true).length;
    final requiredCount =
        requirements.where((r) => r['active'] == true && r['required'] == true).length;
    return AdminWindow(
      title: 'Requisitos de restaurantes',
      width: 620,
      actions: [
        TextButton(onPressed: () => Navigator.maybePop(context), child: const Text('Cerrar')),
        if (canEdit)
          FilledButton.icon(
            onPressed: zoneId == null ? null : onAdd,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Añadir'),
          ),
      ],
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text(
          'Configura qué documentos se solicitan en cada ciudad. Los cambios se guardan por separado para Prueba y Producción.',
          style: TextStyle(fontSize: 12.5, color: adminUiMuted, height: 1.4),
        ),
        const SizedBox(height: 13),
        AdminDropdownField<String>(
          initialValue: zones.any((z) => z['id']?.toString() == zoneId) ? zoneId : null,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Ciudad'),
          items: [
            for (final z in zones) DropdownMenuItem(value: z['id']?.toString(), child: Text(_zoneLabel(z))),
          ],
          onChanged: onSelectZone,
        ),
        const SizedBox(height: 13),
        Row(children: [
          Expanded(child: _figure('Requisitos activos', activeCount)),
          const SizedBox(width: 12),
          Expanded(child: _figure('Obligatorios', requiredCount)),
        ]),
        const SizedBox(height: 13),
        if (loading) const LinearProgressIndicator(),
        if (!loading && requirements.isEmpty)
          const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text('No hay requisitos añadidos para esta ciudad.')),
        for (final row in requirements) ...[
          const Divider(height: 1, thickness: 1, color: adminUiLine),
          _row(row),
        ],
      ]),
    );
  }
}
