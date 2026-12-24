import 'package:flutter/material.dart';

import 'admin_module_ui.dart';

import 'core/admin_restaurant_ui.dart';
import 'core/supabase_client.dart';
import 'core/admin_controls.dart';

class AdminMarketplaceRequirementsPage extends StatefulWidget {
  const AdminMarketplaceRequirementsPage({
    super.key,
    required this.channel,
    this.countryCode,
    this.zoneId,
  });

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
          ? const ['BO', 'CL']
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
          title: AdminDialogHeader(child: Text(row == null ? 'Añadir requisito' : 'Editar requisito')),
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
        title: const AdminDialogHeader(child: Text('Eliminar requisito')),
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
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: RestUi.bg,
        appBar: AppBar(
          title: const Text('Requisitos de restaurantes'),
          automaticallyImplyLeading: false,
          actions: [
            if (Navigator.canPop(context))
              IconButton(
                  tooltip: 'Cerrar ficha',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(context)),
          ],
          backgroundColor: Colors.white,
          foregroundColor: RestUi.ink,
          elevation: 0,
        ),
        body: AdminRequirementsView(
          zones: zones,
          requirements: requirements,
          zoneId: zoneId,
          loading: loading,
          onSelectZone: _selectZone,
          onAdd: () => _edit(),
          onEdit: (row) => _edit(row: row),
          onDelete: _delete,
          onToggle: (row) => _edit(row: {...row, 'active': row['active'] != true}),
        ),
      );
}

String _zoneLabel(Map<String, dynamic> z) =>
    '${z['city'] ?? z['name'] ?? 'Ciudad'}';

/// Pantalla de requisitos: ciudades a la izquierda (desplegable en móvil), cifras y lista de
/// documentos con etiquetas. Solo presentación; las acciones llegan por callbacks.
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
  });

  final List<Map<String, dynamic>> zones;
  final List<Map<String, dynamic>> requirements;
  final String? zoneId;
  final bool loading;
  final Future<void> Function(String? id) onSelectZone;
  final VoidCallback onAdd;
  final void Function(Map<String, dynamic> row) onEdit;
  final void Function(Map<String, dynamic> row) onDelete;
  final void Function(Map<String, dynamic> row) onToggle;

  String get _zoneName {
    for (final z in zones) {
      if (z['id']?.toString() == zoneId) return _zoneLabel(z);
    }
    return 'esta ciudad';
  }

  Widget _cityPicker(bool wide) {
    if (!wide) {
      return DropdownButtonFormField<String>(
        initialValue: zones.any((z) => z['id']?.toString() == zoneId) ? zoneId : null,
        isExpanded: true,
        decoration: const InputDecoration(
            labelText: 'Ciudad', border: OutlineInputBorder(), filled: true,
            fillColor: Colors.white),
        items: zones
            .map((z) => DropdownMenuItem<String>(
                value: z['id']?.toString(),
                child: Text('${_zoneLabel(z)} · ${z['country_code'] ?? ''}')))
            .toList(),
        onChanged: onSelectZone,
      );
    }
    final countries = <String>[];
    for (final z in zones) {
      final c = '${z['country_code'] ?? ''}';
      if (!countries.contains(c)) countries.add(c);
    }
    return RestCard(
      title: 'Ciudades',
      icon: Icons.public,
      margin: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final c in countries) ...[
          if (c.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 4),
              child: Text(c,
                  style: const TextStyle(
                      fontSize: 11, fontWeight: FontWeight.w700, color: RestUi.muted)),
            ),
          for (final z in zones.where((z) => '${z['country_code'] ?? ''}' == c))
            Material(
              color: z['id']?.toString() == zoneId ? RestUi.soft : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => onSelectZone(z['id']?.toString()),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                  child: Row(children: [
                    Expanded(
                        child: Text(_zoneLabel(z),
                            style: TextStyle(
                                fontWeight: z['id']?.toString() == zoneId
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: z['id']?.toString() == zoneId
                                    ? RestUi.navy
                                    : RestUi.ink))),
                  ]),
                ),
              ),
            ),
        ],
      ]),
    );
  }

  Widget _row(Map<String, dynamic> row) {
    final active = row['active'] == true;
    final required = row['required'] == true;
    final desc = (row['description'] ?? '').toString();
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: RestUi.line),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(children: [
        Container(
          width: 40,
          height: 40,
          decoration:
              BoxDecoration(color: RestUi.soft, borderRadius: BorderRadius.circular(10)),
          child: Icon(active ? Icons.description_outlined : Icons.pause_circle_outline,
              color: RestUi.navy, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(row['label']?.toString() ?? 'Requisito',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
            if (desc.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(desc,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: RestUi.muted, fontSize: 12.5)),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Wrap(spacing: 6, runSpacing: 4, children: [
                RestChip(required ? 'Obligatorio' : 'Opcional',
                    tone: required ? RestChipTone.red : RestChipTone.slate),
                RestChip(active ? 'Activo' : 'Desactivado',
                    tone: active ? RestChipTone.green : RestChipTone.slate),
              ]),
            ),
          ]),
        ),
        PopupMenuButton<String>(
          onSelected: (value) {
            if (value == 'edit') onEdit(row);
            if (value == 'delete') onDelete(row);
            if (value == 'toggle') onToggle(row);
          },
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'edit', child: Text('Editar')),
            PopupMenuItem(value: 'toggle', child: Text(active ? 'Desactivar' : 'Activar')),
            const PopupMenuItem(value: 'delete', child: Text('Eliminar')),
          ],
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeCount = requirements.where((r) => r['active'] == true).length;
    final requiredCount =
        requirements.where((r) => r['active'] == true && r['required'] == true).length;
    final list = RestCard(
      title: 'Documentos que se piden en $_zoneName',
      icon: Icons.description_outlined,
      subtitle:
          'Configura qué documentos se solicitan en cada ciudad. Los cambios se guardan por separado para Prueba y Producción.',
      margin: EdgeInsets.zero,
      trailing: FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: RestUi.navy),
        onPressed: zoneId == null ? null : onAdd,
        icon: const Icon(Icons.add, size: 18),
        label: const Text('Añadir'),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (loading) const LinearProgressIndicator(),
        if (!loading && requirements.isEmpty)
          const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text('No hay requisitos añadidos para esta ciudad.')),
        for (final row in requirements) _row(row),
      ]),
    );
    final kpis = RestResponsiveRow(breakpoint: 420, children: [
      RestKpi(label: 'Requisitos activos', value: '$activeCount'),
      RestKpi(label: 'Obligatorios', value: '$requiredCount'),
    ]);
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= 900;
      return ListView(
        padding: EdgeInsets.all(box.maxWidth < 600 ? 12 : 24),
        children: [
          if (wide)
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 260, child: _cityPicker(true)),
              const SizedBox(width: 18),
              Expanded(
                  child: Column(children: [kpis, const SizedBox(height: 16), list])),
            ])
          else ...[
            _cityPicker(false),
            const SizedBox(height: 14),
            kpis,
            const SizedBox(height: 14),
            list,
          ],
        ],
      );
    });
  }
}
