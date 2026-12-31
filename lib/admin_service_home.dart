import 'package:flutter/material.dart';

import 'admin_image_upload_field.dart';
import 'core/admin_friendly_error.dart';
import 'core/supabase_client.dart';
import 'core/admin_controls.dart';
import 'core/admin_ui.dart';

/// Claves de servicio del inicio de Delivery (`merchant_category_key`).
const kServiceRestaurants = 'restaurants';
const kServiceMarkets = 'markets';

/// Opciones del selector: null = General (sin servicio).
const kServiceScopes = <(String?, String)>[
  (null, 'General'),
  (kServiceRestaurants, 'Restaurantes'),
  (kServiceMarkets, 'Supermercado'),
];

/// Deja solo las filas del servicio elegido; null = filas generales (sin servicio).
List<Map<String, dynamic>> filterByService(
  List<Map<String, dynamic>> rows,
  String? service,
) =>
    rows.where((r) {
      final key = r['merchant_category_key']?.toString();
      final normalized = (key == null || key.isEmpty) ? null : key;
      return normalized == service;
    }).toList();

/// Servicio al que pertenece un comercio según su `category_key`.
String serviceForMerchantCategory(String? categoryKey) =>
    categoryKey == kServiceMarkets ? kServiceMarkets : kServiceRestaurants;

/// Clave de etiqueta a partir del nombre: minúsculas, sin tildes, con guion bajo.
/// Parámetros de `admin_marketplace_upsert_home_section_v2`. Siempre manda
/// `p_country_code` (el de la fila al editar, si no el país elegido) y, al
/// editar, conserva `config`, `starts_at` y `ends_at` de la fila completa.
Map<String, dynamic> homeSectionUpsertParams({
  required Map<String, dynamic>? row,
  required String? zoneId,
  required String? countryCode,
  required String? service,
  required String key,
  required String title,
  required String subtitle,
  required String type,
  required String rule,
  required int sortOrder,
  required bool active,
  required bool previewVisible,
  required bool productionVisible,
}) {
  final rowCountry = row?['country_code']?.toString();
  final rowService = row?['merchant_category_key']?.toString();
  final svc = row == null ? service : rowService;
  return {
    'p_id': row?['id'],
    'p_zone_id': row?['zone_id'] ?? zoneId,
    'p_country_code': (rowCountry != null && rowCountry.isNotEmpty)
        ? rowCountry
        : countryCode,
    'p_section_key': key,
    'p_title': title,
    'p_subtitle': subtitle,
    'p_section_type': type,
    'p_source_rule': rule,
    'p_config': row?['config'] ?? <String, dynamic>{},
    'p_sort_order': sortOrder,
    'p_active': active,
    'p_preview_visible': previewVisible,
    'p_production_visible': productionVisible,
    'p_starts_at': row?['starts_at'],
    'p_ends_at': row?['ends_at'],
    'p_merchant_category_key': (svc == null || svc.isEmpty) ? null : svc,
  };
}

String tagKeyFromName(String name) {
  const from = 'áàäâãéèëêíìïîóòöôõúùüûñç';
  const to = 'aaaaaeeeeiiiiooooouuuunc';
  final buffer = StringBuffer();
  for (final ch in name.toLowerCase().split('')) {
    final i = from.indexOf(ch);
    buffer.write(i >= 0 ? to[i] : ch);
  }
  return buffer
      .toString()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
}

/// Selector segmentado General | Restaurantes | Supermercado.
class ServiceScopeSelector extends StatelessWidget {
  const ServiceScopeSelector({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (final s in kServiceScopes)
        AdminPillChoice(label: s.$2, selected: value == s.$1, onSelected: (_) => onChanged(s.$1)),
    ]);
  }
}

/// Categorías propias de un servicio (Restaurantes o Supermercado).
class AdminServiceCategoriesSection extends StatefulWidget {
  const AdminServiceCategoriesSection({
    super.key,
    required this.service,
    required this.zoneId,
    required this.channel,
    this.canEdit = true,
    this.ownZoneOnly = false,
  });

  final String service;
  final String? zoneId;
  final String channel;
  final bool canEdit;

  /// Operador: las categorías compartidas entre ciudades solo se miran.
  final bool ownZoneOnly;

  @override
  State<AdminServiceCategoriesSection> createState() =>
      _AdminServiceCategoriesSectionState();
}

class _AdminServiceCategoriesSectionState
    extends State<AdminServiceCategoriesSection> {
  late Future<List<Map<String, dynamic>>> future;

  bool get _isPreview => widget.channel == 'preview';

  @override
  void initState() {
    super.initState();
    future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final value = await supabase.rpc(
      'admin_marketplace_list_service_categories',
      params: {
        'p_merchant_category_key': widget.service,
        'p_zone_id': widget.zoneId,
      },
    );
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((r) => Map<String, dynamic>.from(r))
        .toList();
  }

  void _refresh() {
    if (!mounted) return;
    setState(() => future = _load());
  }

  void _snack(Object message) {
    if (!mounted) return;
    final text = message is String ? message : friendlyError(message);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  bool _envFlag(Map<String, dynamic>? row) {
    if (row == null) return true;
    return row['${_isPreview ? 'preview' : 'production'}_visible'] == true;
  }

  Future<void> _edit(Map<String, dynamic>? row) async {
    final zoneId = row?['zone_id']?.toString() ?? widget.zoneId;
    if (zoneId == null || zoneId.isEmpty) {
      _snack('Selecciona una zona antes de crear categorías.');
      return;
    }
    final name = TextEditingController(text: row?['name']?.toString() ?? '');
    final tag = TextEditingController(text: row?['tag_key']?.toString() ?? '');
    final image =
        TextEditingController(text: row?['image_url']?.toString() ?? '');
    final order =
        TextEditingController(text: row?['sort_order']?.toString() ?? '100');
    var tagEdited = row != null;
    bool active = row?['active'] != false;
    bool visible = _envFlag(row);

    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text(row == null ? 'Nueva categoría' : 'Editar categoría'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(children: [
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Nombre'),
                  onChanged: (v) {
                    if (!tagEdited) tag.text = tagKeyFromName(v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: tag,
                  decoration: const InputDecoration(
                    labelText: 'Clave de etiqueta',
                    helperText: 'Se genera del nombre; puedes cambiarla.',
                  ),
                  onChanged: (_) => tagEdited = true,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: image,
                  decoration: const InputDecoration(labelText: 'Foto (URL)'),
                ),
                const SizedBox(height: 10),
                AdminImageUploadField(controller: image, label: 'Subir foto', compact: true),
                const SizedBox(height: 10),
                TextField(
                  controller: order,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Orden'),
                ),
                AdminSwitchTile(
                  contentPadding: EdgeInsets.zero,
                  value: active,
                  onChanged: (v) => setLocal(() => active = v),
                  title: const Text('Categoría activa'),
                ),
                AdminSwitchTile(
                  contentPadding: EdgeInsets.zero,
                  value: visible,
                  onChanged: (v) => setLocal(() => visible = v),
                  title: const Text('Disponible para los usuarios'),
                ),
              ]),
            ),
          ),
          actions: [
            if (row != null)
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, 'delete'),
                child: const Text('Eliminar'),
              ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, 'save'),
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );

    try {
      if (action == 'delete' && row != null) {
        if (!mounted) return;
        final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('¿Eliminar esta categoría?'),
            content: Text('"${row['name']}" dejará de aparecer en la app.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Eliminar'),
              ),
            ],
          ),
        );
        if (ok == true) {
          await supabase.rpc('admin_marketplace_delete_service_category',
              params: {'p_id': row['id']});
          _refresh();
          _snack('Categoría eliminada.');
        }
      } else if (action == 'save') {
        final key = tag.text.trim().isEmpty
            ? tagKeyFromName(name.text)
            : tag.text.trim();
        if (name.text.trim().isEmpty || key.isEmpty) {
          _snack('Escribe el nombre de la categoría.');
        } else {
          final otherVisible =
              row?['${_isPreview ? 'production' : 'preview'}_visible'] == true;
          await supabase
              .rpc('admin_marketplace_upsert_service_category', params: {
            'p_id': row?['id'],
            'p_merchant_category_key': widget.service,
            'p_zone_id': zoneId,
            'p_tag_key': key,
            'p_name': name.text.trim(),
            'p_image_url': image.text.trim(),
            'p_sort_order': int.tryParse(order.text.trim()) ?? 100,
            'p_active': active,
            'p_preview_visible': _isPreview ? visible : otherVisible,
            'p_production_visible': _isPreview ? otherVisible : visible,
          });
          _refresh();
          _snack('Categoría guardada.');
        }
      }
    } catch (e) {
      _snack(e);
    }

    name.dispose();
    tag.dispose();
    image.dispose();
    order.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label =
        widget.service == kServiceMarkets ? 'Supermercado' : 'Restaurantes';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Categorías del servicio',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 3),
                Text('Categorías que ve el cliente en $label.',
                    style: const TextStyle(
                        color: Color(0xFF64748B), fontSize: 12)),
              ],
            ),
          ),
          if (widget.canEdit)
            FilledButton.icon(
              onPressed: () => _edit(null),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Nueva categoría'),
            ),
        ]),
        const SizedBox(height: 10),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: future,
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting &&
                !snap.hasData) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (snap.hasError) {
              return Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('No se pudo cargar. Reintentar'),
                ),
              );
            }
            final rows = snap.data ?? const [];
            if (rows.isEmpty) {
              return const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Aún no hay categorías para este servicio.'),
                ),
              );
            }
            return Column(children: [
              for (final row in rows)
                Card(
                  child: ListTile(
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        width: 48,
                        height: 48,
                        color: const Color(0xFFF2F4F7),
                        child: (row['image_url']?.toString() ?? '').isEmpty
                            ? const Icon(Icons.category_outlined)
                            : Image.network(
                                row['image_url'].toString(),
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) =>
                                    const Icon(Icons.broken_image_outlined),
                              ),
                      ),
                    ),
                    title: Text(row['name']?.toString() ?? 'Categoría',
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Text(
                        'Etiqueta: ${row['tag_key'] ?? ''} · Orden ${row['sort_order'] ?? ''}'),
                    trailing: Wrap(spacing: 6, children: [
                      Chip(
                        label:
                            Text(row['active'] == true ? 'Activa' : 'Inactiva'),
                      ),
                      Chip(
                        label: Text(_envFlag(row) ? 'Disponible' : 'Oculta'),
                      ),
                    ]),
                    onTap: !widget.canEdit || (widget.ownZoneOnly && row['zone_id']?.toString() != widget.zoneId)
                        ? null
                        : () => _edit(row),
                  ),
                ),
            ]);
          },
        ),
      ],
    );
  }
}
