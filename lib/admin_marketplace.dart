import 'dart:async';

import 'package:flutter/material.dart';

import 'core/admin_friendly_error.dart';

import 'core/supabase_client.dart';
import 'admin_image_upload_field.dart';
import 'admin_restaurant_editor.dart';
import 'admin_stores_detail.dart';
import 'admin_stores_home.dart';
import 'admin_module_ui.dart';
import 'admin_stores_list.dart';
import 'admin_stores_preview.dart';
import 'admin_service_home.dart';
import 'admin_restaurant_panel_access.dart';
import 'core/admin_zone_clock.dart';
import 'core/admin_controls.dart';

const _blue = Color(0xFF2563EB);
const _ink = Color(0xFF0F172A);
const _muted = Color(0xFF64748B);

/// Clave de categoría de los supermercados en `marketplace_merchants.category_key`.
const kMarketsCategoryKey = 'markets';

/// Desactivado por el propietario 2026-12-20: los comercios los crea el administrador y no
/// se registran solos. Cambiar a true para reactivar solicitudes y requisitos de alta.
const bool kMerchantSelfSignupEnabled = false;

class AdminMarketplacePage extends StatefulWidget {
  final String channel;
  final String? countryCode;
  final String? zoneId;
  final bool showMerchants;

  /// Muestra categorías y banners (se puede ocultar para no repetirlos en otra pestaña).
  final bool showPromos;

  /// Solo lectura: la ficha no cambia destacados ni crea banners.
  final bool readOnly;
  final void Function(String orderId)? onOpenOrder;
  final VoidCallback? onSummary;

  const AdminMarketplacePage({
    super.key,
    this.channel = 'production',
    this.countryCode,
    this.zoneId,
    this.showMerchants = true,
    this.showPromos = true,
    this.readOnly = false,
    this.onOpenOrder,
    this.onSummary,
  });

  @override
  State<AdminMarketplacePage> createState() => _AdminMarketplacePageState();
}

class _AdminMarketplacePageState extends State<AdminMarketplacePage> {
  late Future<Map<String, dynamic>> future;
  late Future<List<Map<String, dynamic>>> applicationsFuture;

  /// Servicio elegido en el selector de «Banners y categorías»: null = General.
  String? _service;

  /// Locales de la zona, para elegir de quién es un anuncio.
  List<Map<String, dynamic>> _bannerMerchants = const [];

  @override
  void initState() {
    super.initState();
    future = _load();
    applicationsFuture = _loadApplications();
  }

  Future<List<Map<String, dynamic>>> _loadApplications() async {
    final value = await supabase.rpc(
      'admin_marketplace_merchant_applications',
      params: {'p_channel': widget.channel, 'p_zone_id': widget.zoneId},
    );
    return _rows(value);
  }

  Future<Map<String, dynamic>> _load() async {
    final zoneId = widget.zoneId;
    final countryCode = widget.countryCode;
    if (zoneId == null ||
        zoneId.isEmpty ||
        countryCode == null ||
        countryCode.isEmpty) {
      return <String, dynamic>{
        'settings': <String, dynamic>{},
        'categories': <Map<String, dynamic>>[],
        'banners': <Map<String, dynamic>>[],
        'merchants': <Map<String, dynamic>>[],
      };
    }
    final value = await supabase.rpc(
      'admin_marketplace_state_scoped',
      params: {'p_country_code': countryCode, 'p_zone_id': zoneId},
    );
    final state =
        value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
    // Cada entorno (Prueba / Producción) tiene sus propias columnas de
    // visibilidad y disponibilidad; el panel muestra las del entorno elegido.
    try {
      final sections =
          await supabase.rpc('admin_marketplace_list_home_sections');
      final listed = _rows(sections)
          .where((row) => row['zone_id']?.toString() == zoneId)
          .toList();
      // La lista no trae config, starts_at, ends_at ni country_code: se
      // completan con la fila completa de admin_marketplace_v2_state (por id).
      // Si no se pudo, la fila queda sin esos campos y el guardado los pide.
      try {
        final v2 = await supabase
            .rpc('admin_marketplace_v2_state', params: {'p_zone_id': zoneId});
        final full = <String, Map<String, dynamic>>{};
        if (v2 is Map) {
          for (final r in _rows(v2['home_sections'])) {
            full[r['id']?.toString() ?? ''] = r;
          }
        }
        for (final row in listed) {
          final f = full[row['id']?.toString()];
          if (f == null) continue;
          for (final k in const [
            'config',
            'starts_at',
            'ends_at',
            'country_code'
          ]) {
            if (f.containsKey(k)) row[k] = f[k];
          }
        }
      } catch (_) {}
      state['home_sections'] = listed;
    } catch (_) {
      state['home_sections'] = <Map<String, dynamic>>[];
    }
    // El estado por zona puede no traer las columnas nuevas de banners:
    // se completan desde admin_marketplace_state (por id).
    try {
      final banners = _rows(state['banners']);
      if (banners.any((b) => !b.containsKey('merchant_category_key'))) {
        final plain = await supabase.rpc('admin_marketplace_state');
        final full = <String, Map<String, dynamic>>{};
        if (plain is Map) {
          for (final r in _rows(plain['banners'])) {
            full[r['id']?.toString() ?? ''] = r;
          }
        }
        for (final b in banners) {
          final f = full[b['id']?.toString()];
          if (f == null) continue;
          for (final k in const ['merchant_category_key', 'image_url']) {
            if (!b.containsKey(k) && f.containsKey(k)) b[k] = f[k];
          }
        }
        state['banners'] = banners;
      }
    } catch (_) {}
    _bannerMerchants = _rows(state['merchants']);
    return state;
  }

  List<Map<String, dynamic>> _rows(Object? value) {
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }

  void _refresh() {
    if (!mounted) return;
    setState(() {
      future = _load();
      applicationsFuture = _loadApplications();
    });
  }

  Future<void> _reviewApplication(
    Map<String, dynamic> row, {
    required bool approve,
  }) async {
    if (approve && (widget.zoneId == null || widget.zoneId!.isEmpty)) {
      _snack('Selecciona una zona activa antes de aprobar el restaurante.');
      return;
    }
    if (approve) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          titlePadding: adminTitlePadding(context), title: const AdminDialogHeader(child: Text('Aprobar restaurante')),
          content: Text(
            'Se creará “${row['restaurant_name'] ?? 'Restaurante'}” '
            'en ${widget.channel == 'preview' ? 'Preview' : 'Producción'} '
            'y la cuenta registrada quedará como propietaria.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Aprobar'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      try {
        await supabase.rpc(
          'admin_marketplace_approve_merchant_application',
          params: {'p_application_id': row['id'], 'p_zone_id': widget.zoneId},
        );
        _snack('Restaurante aprobado.');
        _refresh();
      } catch (error) {
        _snack('No se pudo aprobar la solicitud: $error');
      }
      return;
    }

    final reason = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        titlePadding: adminTitlePadding(context), title: const AdminDialogHeader(child: Text('Rechazar solicitud')),
        content: TextField(
          controller: reason,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Motivo'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Rechazar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      try {
        await supabase.rpc(
          'admin_marketplace_reject_merchant_application',
          params: {
            'p_application_id': row['id'],
            'p_reason': reason.text.trim(),
          },
        );
        _snack('Solicitud rechazada.');
        _refresh();
      } catch (error) {
        _snack('No se pudo rechazar la solicitud: $error');
      }
    }
    reason.dispose();
  }

  Future<void> _showApplicationDocuments(Map<String, dynamic> row) async {
    final raw = row['requirements'];
    final documents = raw is List
        ? raw
            .whereType<Map>()
            .map((value) => Map<String, dynamic>.from(value))
            .toList()
        : <Map<String, dynamic>>[];
    final prepared = <Map<String, dynamic>>[];
    for (final document in documents) {
      final path = document['object_path']?.toString() ?? '';
      if (path.isEmpty) continue;
      try {
        final url = await supabase.storage
            .from('marketplace-merchant-requirements')
            .createSignedUrl(path, 600);
        prepared.add({...document, 'signed_url': url});
      } catch (_) {
        prepared.add({...document, 'signed_url': null});
      }
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        titlePadding: adminTitlePadding(context), title: AdminDialogHeader(child: Text('Documentos · ${row['restaurant_name'] ?? 'Restaurante'}')),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (prepared.isEmpty)
                  const Text('No se cargaron documentos adicionales.'),
                for (final document in prepared) ...[
                  Text(document['label']?.toString() ?? 'Documento',
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  if (document['signed_url'] is String)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.network(
                        document['signed_url'].toString(),
                        height: 260,
                        width: double.infinity,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) =>
                            const Text('No se pudo mostrar la imagen.'),
                      ),
                    )
                  else
                    const Text('No se pudo abrir este documento.'),
                  const SizedBox(height: 18),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cerrar'))
        ],
      ),
    );
  }

  Widget _applicationInfo(
    IconData icon,
    String label,
    String value, {
    int maxLines = 2,
  }) {
    if (value.trim().isEmpty) return const SizedBox.shrink();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 17, color: _muted),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _muted,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                maxLines: maxLines,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _ink,
                  fontSize: 12,
                  height: 1.25,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _applicationCard(Map<String, dynamic> row) {
    final name = row['restaurant_name']?.toString().trim();
    final email = row['email']?.toString().trim() ?? '';
    final city = row['city']?.toString().trim() ?? '';
    final address = row['address']?.toString().trim() ?? '';
    final lat = double.tryParse(row['latitude']?.toString() ?? '');
    final lng = double.tryParse(row['longitude']?.toString() ?? '');
    final coordinates = lat == null || lng == null
        ? ''
        : '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}';
    final logo = row['logo_url']?.toString() ?? '';
    final cover = row['cover_image_url']?.toString() ?? '';
    final requirements =
        row['requirements'] is List ? (row['requirements'] as List).length : 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE7ECF3)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final infoWidth = constraints.maxWidth >= 760
              ? 230.0
              : constraints.maxWidth >= 500
                  ? 210.0
                  : constraints.maxWidth;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: logo.isEmpty
                        ? Container(
                            width: 50,
                            height: 50,
                            color: const Color(0xFFEAF2FF),
                            child: const Icon(
                              Icons.storefront_rounded,
                              color: _blue,
                              size: 24,
                            ),
                          )
                        : Image.network(
                            logo,
                            width: 50,
                            height: 50,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                              width: 50,
                              height: 50,
                              color: const Color(0xFFEAF2FF),
                              child: const Icon(
                                Icons.storefront_rounded,
                                color: _blue,
                                size: 24,
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name?.isNotEmpty == true ? name! : 'Restaurante',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _ink,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _muted,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (cover.isNotEmpty)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.network(
                        cover,
                        width: 78,
                        height: 50,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          width: 78,
                          height: 50,
                          color: const Color(0xFFF1F5F9),
                          child: const Icon(
                            Icons.photo_outlined,
                            size: 20,
                            color: _muted,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF3E7),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'Pendiente',
                      style: TextStyle(
                        color: Color(0xFFC76B16),
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 18,
                runSpacing: 12,
                children: [
                  SizedBox(
                    width: infoWidth,
                    child: _applicationInfo(
                      Icons.location_city_outlined,
                      'Ciudad',
                      city.isEmpty ? 'Sin ciudad seleccionada' : city,
                      maxLines: 1,
                    ),
                  ),
                  SizedBox(
                    width: infoWidth,
                    child: _applicationInfo(
                      Icons.location_on_outlined,
                      'Dirección del local',
                      address.isEmpty ? 'Sin dirección' : address,
                      maxLines: 2,
                    ),
                  ),
                  if (coordinates.isNotEmpty)
                    SizedBox(
                      width: infoWidth,
                      child: _applicationInfo(
                        Icons.map_outlined,
                        'Ubicación en el mapa',
                        coordinates,
                        maxLines: 1,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (requirements > 0)
                    OutlinedButton.icon(
                      onPressed: () => _showApplicationDocuments(row),
                      icon: const Icon(Icons.description_outlined, size: 17),
                      label: Text('Documentos · $requirements'),
                    ),
                  OutlinedButton.icon(
                    onPressed: () => _reviewApplication(row, approve: false),
                    icon: const Icon(Icons.close_rounded, size: 17),
                    label: const Text('Rechazar'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFB42318),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: widget.zoneId == null
                        ? null
                        : () => _reviewApplication(row, approve: true),
                    icon: const Icon(Icons.check_rounded, size: 17),
                    label: const Text('Aprobar restaurante'),
                  ),
                  if (widget.zoneId == null)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        'Selecciona primero la zona activa.',
                        style: TextStyle(color: _muted, fontSize: 11),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _applicationsSection() => FutureBuilder<List<Map<String, dynamic>>>(
        future: applicationsFuture,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            if (!kMerchantSelfSignupEnabled) return const SizedBox.shrink();
            return Card(
              child: ListTile(
                leading: const Icon(Icons.error_outline, color: Colors.red),
                title: const Text('Solicitudes de restaurantes'),
                subtitle: const Text('No se pudieron cargar las solicitudes.'),
                trailing: IconButton(
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh),
                ),
              ),
            );
          }
          final rows = snapshot.data ?? const <Map<String, dynamic>>[];
          // Autoregistro desactivado: solo se muestra si quedan solicitudes pendientes.
          if (!kMerchantSelfSignupEnabled && rows.isEmpty)
            return const SizedBox.shrink();
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.storefront_rounded,
                          color: _blue, size: 22),
                      const SizedBox(width: 9),
                      const Expanded(
                        child: Text(
                          'Solicitudes de restaurantes',
                          style: TextStyle(
                            color: _ink,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEAF2FF),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${rows.length} pendientes',
                          style: const TextStyle(
                            color: _blue,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton(
                        tooltip: 'Actualizar solicitudes',
                        onPressed: _refresh,
                        icon: const Icon(Icons.refresh_rounded, size: 19),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Revisa cada solicitud antes de aprobarla en ${widget.channel == 'preview' ? 'Preview' : 'Producción'}. '
                    '${widget.zoneId == null ? 'Selecciona una zona activa para aprobar.' : 'Zona activa lista para revisar.'}',
                    style: const TextStyle(
                      color: _muted,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                  if (snapshot.connectionState == ConnectionState.waiting &&
                      !snapshot.hasData) ...[
                    const SizedBox(height: 12),
                    const LinearProgressIndicator(),
                  ],
                  const SizedBox(height: 14),
                  if (rows.isEmpty &&
                      snapshot.connectionState == ConnectionState.done)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE7ECF3)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.inbox_outlined, color: _muted),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'No hay solicitudes pendientes.',
                              style: TextStyle(
                                color: _muted,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  for (final row in rows) _applicationCard(row),
                ],
              ),
            ),
          );
        },
      );

  void _snack(Object message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(
            message is String ? message : friendlyError(message))));
  }

  bool get _isPreviewChannel => widget.channel == 'preview';

  /// Valor del entorno elegido en «Mostrar datos» para una columna
  /// `preview_*` / `production_*` del registro.
  bool _envFlag(Map<String, dynamic>? row, String suffix,
      {bool whenNew = true}) {
    if (row == null) return whenNew;
    return row['${_isPreviewChannel ? 'preview' : 'production'}_$suffix'] ==
        true;
  }

  /// Parámetros `p_preview_<suffix>` / `p_production_<suffix>`: el valor
  /// elegido va solo al entorno activo; el otro conserva su valor actual.
  Map<String, dynamic> _envParams(
    Map<String, dynamic>? row,
    String suffix,
    bool value,
  ) {
    final other =
        row?['${_isPreviewChannel ? 'production' : 'preview'}_$suffix'] == true;
    return {
      'p_preview_$suffix': _isPreviewChannel ? value : other,
      'p_production_$suffix': _isPreviewChannel ? other : value,
    };
  }

  Future<void> _editSettings(Map<String, dynamic> settings) async {
    final channelAvailability = _envFlag(settings, 'enabled', whenNew: false);
    final module = TextEditingController(
      text: settings['module_name']?.toString() ?? 'Express Market',
    );
    final search = TextEditingController(
      text: settings['search_placeholder']?.toString() ??
          'Locales, productos y promociones',
    );
    final hero = TextEditingController(
      text: settings['hero_title']?.toString() ??
          'Todo lo que necesitas, en Express',
    );
    final subtitle = TextEditingController(
      text: settings['hero_subtitle']?.toString() ??
          'Comida, mercados, tiendas y más.',
    );

    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          titlePadding: adminTitlePadding(context), title: const AdminDialogHeader(child: Text('Configuración de Express Market')),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      'La disponibilidad de Market para cada zona se elige '
                      'desde Zonas de operación → Servicios para pasajeros. '
                      'Aquí solamente se personaliza el contenido de Market.',
                      style: TextStyle(fontSize: 12, height: 1.4),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: module,
                    decoration: const InputDecoration(
                      labelText: 'Nombre del módulo',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: search,
                    decoration: const InputDecoration(
                      labelText: 'Texto del buscador',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: hero,
                    decoration: const InputDecoration(
                      labelText: 'Título principal',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: subtitle,
                    decoration: const InputDecoration(
                      labelText: 'Subtítulo principal',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );

    if (save == true) {
      try {
        await supabase.rpc(
          'admin_marketplace_update_settings',
          params: {
            ..._envParams(settings, 'enabled', channelAvailability),
            'p_module_name': module.text.trim(),
            'p_search_placeholder': search.text.trim(),
            'p_hero_title': hero.text.trim(),
            'p_hero_subtitle': subtitle.text.trim(),
          },
        );
        _refresh();
        _snack('Configuración actualizada.');
      } catch (e) {
        _snack(e);
      }
    }

    module.dispose();
    search.dispose();
    hero.dispose();
    subtitle.dispose();
  }

  Future<void> _editCategory(Map<String, dynamic>? row) async {
    final key = TextEditingController(
      text: row?['category_key']?.toString() ?? '',
    );
    final name = TextEditingController(text: row?['name']?.toString() ?? '');
    final icon = TextEditingController(
      text: row?['icon_key']?.toString() ?? 'storefront',
    );
    final order = TextEditingController(
      text: row?['sort_order']?.toString() ?? '100',
    );
    bool active = row?['active'] != false;
    bool visible = _envFlag(row, 'visible');

    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          titlePadding: adminTitlePadding(context), title: AdminDialogHeader(child: Text(row == null ? 'Nueva categoría' : 'Editar categoría')),
          content: SizedBox(
            width: 512,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  AdminFields([
                  TextField(
                    controller: name,
                    decoration: const InputDecoration(labelText: 'Nombre'),
                  ),
                  TextField(
                    controller: key,
                    enabled: row == null,
                    decoration: const InputDecoration(
                      labelText: 'Clave',
                      hintText: 'ej. pharmacies',
                    ),
                  ),
                  TextField(
                    controller: icon,
                    decoration: const InputDecoration(
                      labelText: 'Icono interno',
                    ),
                  ),
                  TextField(
                    controller: order,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Orden'),
                  ),
                  ]),
                  AdminSwitchTile(
                    contentPadding: EdgeInsets.zero,
                    value: active,
                    onChanged: (value) => setLocal(() => active = value),
                    title: const Text('Categoría activa'),
                  ),
                  AdminSwitchTile(
                    contentPadding: EdgeInsets.zero,
                    value: visible,
                    onChanged: (value) => setLocal(() => visible = value),
                    title: const Text('Disponible para los usuarios'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );

    if (save == true) {
      try {
        await supabase.rpc(
          'admin_marketplace_upsert_category',
          params: {
            'p_id': row?['id'],
            'p_category_key': key.text.trim(),
            'p_name': name.text.trim(),
            'p_icon_key': icon.text.trim(),
            'p_active': active,
            ..._envParams(row, 'visible', visible),
            'p_sort_order': int.tryParse(order.text.trim()) ?? 100,
          },
        );
        _refresh();
        _snack('Categoría guardada.');
      } catch (e) {
        _snack(e);
      }
    }

    key.dispose();
    name.dispose();
    icon.dispose();
    order.dispose();
  }

  Future<void> _editBanner(Map<String, dynamic>? row, {Map<String, dynamic>? merchant}) async {
    final title = TextEditingController(text: row?['title']?.toString() ?? '');
    final subtitle = TextEditingController(
      text: row?['subtitle']?.toString() ?? '',
    );
    final cta = TextEditingController(
      text: row?['cta_label']?.toString() ?? '',
    );
    final style = TextEditingController(
      text: row?['style_key']?.toString() ?? 'blue',
    );
    final order = TextEditingController(
      text: row?['sort_order']?.toString() ?? '100',
    );
    final image =
        TextEditingController(text: row?['image_url']?.toString() ?? '');
    final bannerService =
        row == null
        ? ((merchant ?? const {})['category_key']?.toString() ?? _service)
        : row['merchant_category_key']?.toString();
    // Local del anuncio: solo los de este servicio en la zona elegida.
    final service = bannerService ?? '';
    final merchants = service.isEmpty
        ? const <Map<String, dynamic>>[]
        : _bannerMerchants
            .where((m) => m['category_key']?.toString() == service)
            .toList();
    String? merchantId = (row == null ? (merchant ?? const {})['id'] : row['merchant_id'])?.toString();
    final merchantKnown = merchantId == null ||
        merchants.any((m) => m['id']?.toString() == merchantId);
    DateTime? startsAt =
        zoneParse(row?['starts_at']);
    DateTime? endsAt =
        zoneParse(row?['ends_at']);
    bool active = row?['active'] != false;
    bool visible = _envFlag(row, 'visible');

    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          titlePadding: adminTitlePadding(context), title: AdminDialogHeader(child: Text(row == null ? 'Nuevo banner' : 'Editar banner')),
          content: SizedBox(
            width: 530,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  AdminFields([
                  if (service.isNotEmpty) ...[
                    AdminWide(DropdownButtonFormField<String?>(
                      key: const ValueKey('banner-merchant'),
                      initialValue: merchantId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Local del anuncio',
                        helperText:
                            'Al tocar el anuncio se abre este local. Sin foto propia se usa la del local.',
                        helperMaxLines: 2,
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Ninguno (aviso de Express)'),
                        ),
                        if (!merchantKnown)
                          DropdownMenuItem<String?>(
                            value: merchantId,
                            child: const Text('Local de otra zona'),
                          ),
                        for (final m in merchants)
                          DropdownMenuItem<String?>(
                            value: m['id']?.toString(),
                            child: Text(
                              m['name']?.toString() ?? 'Local',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (value) => setLocal(() => merchantId = value),
                    )),
                    _BannerDateRow(
                      label: 'Desde',
                      empty: 'Desde ahora',
                      value: startsAt,
                      onChanged: (value) => setLocal(() => startsAt = value),
                    ),
                    _BannerDateRow(
                      label: 'Hasta',
                      empty: 'Sin fecha final',
                      value: endsAt,
                      endOfDay: true,
                      onChanged: (value) => setLocal(() => endsAt = value),
                    ),
                  ],
                  TextField(
                    controller: title,
                    decoration: const InputDecoration(labelText: 'Título'),
                  ),
                  TextField(
                    controller: subtitle,
                    decoration: const InputDecoration(labelText: 'Subtítulo'),
                  ),
                  TextField(
                    controller: cta,
                    decoration: const InputDecoration(labelText: 'Botón / CTA'),
                  ),
                  TextField(
                    controller: style,
                    decoration: const InputDecoration(
                      labelText: 'Estilo',
                      helperText: 'blue, yellow, green, purple',
                      helperMaxLines: 2,
                    ),
                  ),
                  TextField(
                    controller: image,
                    decoration: const InputDecoration(labelText: 'Foto (URL)'),
                  ),
                  TextField(
                    controller: order,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Orden'),
                  ),
                  AdminWide(AdminImageUploadField(controller: image, label: 'Subir foto', compact: true)),
                  ]),
                  AdminSwitchTile(
                    contentPadding: EdgeInsets.zero,
                    value: active,
                    onChanged: (value) => setLocal(() => active = value),
                    title: const Text('Banner activo'),
                  ),
                  AdminSwitchTile(
                    contentPadding: EdgeInsets.zero,
                    value: visible,
                    onChanged: (value) => setLocal(() => visible = value),
                    title: const Text('Disponible para los usuarios'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );

    if (save == true) {
      try {
        if (row != null && !row.containsKey('merchant_category_key')) {
          _snack(
              'No se pudo leer el servicio del banner. Recarga e intenta de nuevo.');
          return;
        }
        await supabase.rpc(
          'admin_marketplace_upsert_banner_v3',
          params: {
            'p_merchant_category_key':
                (bannerService == null || bannerService.isEmpty)
                    ? null
                    : bannerService,
            'p_image_url': image.text.trim(),
            'p_merchant_id': merchantId,
            'p_starts_at': startsAt == null ? null : zoneInstant(startsAt!).toIso8601String(),
            'p_ends_at': endsAt == null ? null : zoneInstant(endsAt!).toIso8601String(),
            'p_id': row?['id'],
            'p_title': title.text.trim(),
            'p_subtitle': subtitle.text.trim(),
            'p_cta_label': cta.text.trim(),
            'p_style_key': style.text.trim(),
            'p_active': active,
            ..._envParams(row, 'visible', visible),
            'p_sort_order': int.tryParse(order.text.trim()) ?? 100,
          },
        );
        _refresh();
        _snack('Banner guardado.');
      } catch (e) {
        _snack(e);
      }
    }

    title.dispose();
    subtitle.dispose();
    cta.dispose();
    style.dispose();
    image.dispose();
    order.dispose();
  }

  Future<void> _editHomeSection(Map<String, dynamic>? row) async {
    final title = TextEditingController(text: row?['title']?.toString() ?? '');
    final subtitle = TextEditingController(
      text: row?['subtitle']?.toString() ?? '',
    );
    final key = TextEditingController(
      text: row?['section_key']?.toString() ?? '',
    );
    final order = TextEditingController(
      text: row?['sort_order']?.toString() ?? '100',
    );
    String type = row?['section_type']?.toString() ?? 'merchants';
    String rule = row?['source_rule']?.toString() ?? 'popular';
    bool active = row?['active'] != false;
    bool visible = _envFlag(row, 'visible');
    const types = {
      'merchants': 'Locales',
      'products': 'Productos',
      'promotions': 'Promociones',
    };
    const rules = {
      'popular': 'Más pedidos',
      'trusted': 'Locales de confianza',
      'preferences': 'Según preferencias del usuario',
      'deals': 'Con descuentos',
      'lowest_price': 'Menor precio',
      'sponsored': 'Patrocinados',
    };

    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          titlePadding: adminTitlePadding(context), title: AdminDialogHeader(child: Text(row == null ? 'Nueva sección' : 'Editar sección')),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  AdminFields([
                  TextField(
                    controller: title,
                    decoration: const InputDecoration(labelText: 'Título'),
                  ),
                  TextField(
                    controller: subtitle,
                    decoration: const InputDecoration(labelText: 'Subtítulo'),
                  ),
                  if (row == null) ...[
                      TextField(
                      controller: key,
                      decoration: const InputDecoration(
                        labelText: 'Clave interna',
                        hintText: 'ej. nuevos_locales (sin espacios)',
                      ),
                    ),
                  ],
                  DropdownButtonFormField<String>(
                    value: type,
                    decoration: const InputDecoration(labelText: 'Qué muestra'),
                    items: types.entries
                        .map((e) => DropdownMenuItem(
                              value: e.key,
                              child: Text(e.value),
                            ))
                        .toList(),
                    onChanged: (v) => setLocal(() => type = v ?? type),
                  ),
                  DropdownButtonFormField<String>(
                    value: rules.containsKey(rule) ? rule : 'popular',
                    decoration: const InputDecoration(labelText: 'Criterio'),
                    items: rules.entries
                        .map((e) => DropdownMenuItem(
                              value: e.key,
                              child: Text(e.value),
                            ))
                        .toList(),
                    onChanged: (v) => setLocal(() => rule = v ?? rule),
                  ),
                  TextField(
                    controller: order,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Orden (menor sale primero)',
                    ),
                  ),
                  ]),
                  AdminSwitchTile(
                    contentPadding: EdgeInsets.zero,
                    value: active,
                    onChanged: (value) => setLocal(() => active = value),
                    title: const Text('Sección activa'),
                  ),
                  AdminSwitchTile(
                    contentPadding: EdgeInsets.zero,
                    value: visible,
                    onChanged: (value) => setLocal(() => visible = value),
                    title: const Text('Disponible para los usuarios'),
                  ),
                ],
              ),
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
        final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            titlePadding: adminTitlePadding(context), title: const AdminDialogHeader(child: Text('¿Eliminar esta sección?')),
            content: Text(
              '"${row['title']}" dejará de aparecer en el inicio de Delivery.',
            ),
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
          await supabase.rpc(
            'admin_marketplace_delete_home_section',
            params: {'p_id': row['id']},
          );
          _refresh();
          _snack('Sección eliminada.');
        }
      } else if (action == 'save') {
        if (row == null && !RegExp(r'^[a-z0-9_]+$').hasMatch(key.text.trim())) {
          _snack('La clave solo admite minúsculas, números y guion bajo.');
        } else {
          if (row != null &&
              !(row.containsKey('config') &&
                  row.containsKey('starts_at') &&
                  row.containsKey('ends_at'))) {
            _snack('No se pudo leer la sección completa (config y fechas). '
                'Recarga e intenta de nuevo; no se guardó nada.');
            return;
          }
          await supabase.rpc(
            'admin_marketplace_upsert_home_section_v2',
            params: homeSectionUpsertParams(
              row: row,
              zoneId: widget.zoneId,
              countryCode: widget.countryCode,
              service: _service,
              key: key.text.trim(),
              title: title.text.trim(),
              subtitle: subtitle.text.trim(),
              type: type,
              rule: rule,
              sortOrder: int.tryParse(order.text.trim()) ?? 100,
              active: active,
              previewVisible:
                  _envParams(row, 'visible', visible)['p_preview_visible']
                      as bool,
              productionVisible:
                  _envParams(row, 'visible', visible)['p_production_visible']
                      as bool,
            ),
          );
          _refresh();
          _snack('Sección guardada.');
        }
      }
    } catch (e) {
      _snack(e);
    }

    title.dispose();
    subtitle.dispose();
    key.dispose();
    order.dispose();
  }

  Future<List<Map<String, dynamic>>> _zones() async {
    final value = await supabase.rpc(
      'admin_zone_list_for_country',
      params: {'p_country_code': widget.countryCode},
    );
    return _rows(value)
        .where((row) => row['id']?.toString() == widget.zoneId)
        .toList();
  }

  /// Servicios y tarifas del restaurante: qué ve en su portal y cómo se calcula el envío de
  /// los pedidos del menú y de «Solicitar repartidor» (cada uno con su propia tarifa).
  Future<void> _editCourier(Map<String, dynamic> row) async {
    var mode = row['courier_mode']?.toString() ?? 'menu';
    var courierPricing = row['courier_pricing']?.toString() ?? 'zone';
    var menuPricing = row['menu_fee_pricing']?.toString() ?? 'zone';
    String money(Object? v) => v == null
        ? ''
        : (double.tryParse(v.toString()) ?? 0)
            .toStringAsFixed(2)
            .replaceFirst(RegExp(r'\.?0+$'), '');
    final courierFare =
        TextEditingController(text: money(row['courier_flat_fare']));
    final menuFee = TextEditingController(text: money(row['menu_flat_fee']));
    Widget pricingChoice({
      required String value,
      required ValueChanged<String> onChanged,
      required String zoneLabel,
      required String flatLabel,
      required TextEditingController flatController,
      required String flatField,
    }) =>
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          RadioListTile<String>(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: 'zone',
            groupValue: value,
            onChanged: (v) => onChanged(v ?? 'zone'),
            title: Text(zoneLabel),
          ),
          RadioListTile<String>(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: 'flat',
            groupValue: value,
            onChanged: (v) => onChanged(v ?? 'flat'),
            title: Text(flatLabel),
          ),
          if (value == 'flat')
            Padding(
              padding: const EdgeInsets.only(left: 4, right: 4, bottom: 6),
              child: TextField(
                controller: flatController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: flatField,
                  helperText:
                      'En la moneda de la zona. Se cobra igual para cualquier destino.',
                ),
              ),
            ),
        ]);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setLocal) => AlertDialog(
          titlePadding: adminTitlePadding(context), title: AdminDialogHeader(child: Text('Servicios y tarifas · ${row['name'] ?? 'Comercio'}')),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Qué ve el restaurante en su portal',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: mode,
                    items: const [
                      DropdownMenuItem(
                          value: 'menu', child: Text('Solo pedidos con menú')),
                      DropdownMenuItem(
                          value: 'courier',
                          child: Text('Solo solicitar repartidor')),
                      DropdownMenuItem(value: 'both', child: Text('Ambos')),
                    ],
                    onChanged: (v) => setLocal(() => mode = v ?? 'menu'),
                  ),
                  if (mode == 'courier')
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                          'Con «Solo solicitar repartidor» el restaurante deja de aparecer en la app de los clientes y no usa menú ni comisión.',
                          style: TextStyle(fontSize: 12)),
                    ),
                  if (mode != 'courier') ...[
                    const SizedBox(height: 18),
                    const Text('Envío de los pedidos del menú',
                        style: TextStyle(fontWeight: FontWeight.w800)),
                    const Text('Lo que paga el cliente que pide por la app.',
                        style: TextStyle(fontSize: 12)),
                    pricingChoice(
                      value: menuPricing,
                      onChanged: (v) => setLocal(() => menuPricing = v),
                      zoneLabel: 'Tarifa de Express de la zona',
                      flatLabel: 'Tarifa fija de este restaurante',
                      flatController: menuFee,
                      flatField: 'Envío fijo del menú (0 = gratis)',
                    ),
                  ],
                  if (mode != 'menu') ...[
                    const SizedBox(height: 18),
                    const Text('Solicitar repartidor',
                        style: TextStyle(fontWeight: FontWeight.w800)),
                    const Text(
                        'El delivery que se le paga al repartidor en cada solicitud.',
                        style: TextStyle(fontSize: 12)),
                    pricingChoice(
                      value: courierPricing,
                      onChanged: (v) => setLocal(() => courierPricing = v),
                      zoneLabel: 'Tarifa de Express por distancia',
                      flatLabel: 'Tarifa fija de este restaurante',
                      flatController: courierFare,
                      flatField: 'Delivery fijo de Solicitar repartidor',
                    ),
                  ],
                ],
              ),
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
    double? parse(TextEditingController c) =>
        double.tryParse(c.text.trim().replaceAll(',', '.'));
    final courierValue = parse(courierFare);
    final menuValue = parse(menuFee);
    courierFare.dispose();
    menuFee.dispose();
    if (ok != true || !mounted) return;
    try {
      await supabase.rpc('admin_marketplace_set_service_settings', params: {
        'p_merchant_id': row['id'],
        'p_mode': mode,
        'p_courier_pricing': courierPricing,
        'p_courier_flat_fare': courierValue,
        'p_menu_pricing': menuPricing,
        'p_menu_flat_fee': menuValue,
      });
      if (!mounted) return;
      _snack('Configuración guardada.');
      _refresh();
    } catch (error) {
      if (mounted) _snack('No se pudo guardar: ${friendlyError(error)}');
    }
  }

  /// Editor completo del restaurante (datos, fotos, ubicación, horarios, accesos y tarifas).
  Future<void> _editMerchant(
    Map<String, dynamic>? row,
    List<Map<String, dynamic>> categories, {
    bool access = false,
  }) async {
    final zones = await _zones();
    if (!mounted) return;
    await showAdminPageWindow(
      context,
      AdminRestaurantEditorPage(
        merchant: row,
        categories: categories,
        zones: zones,
        defaultZoneId: widget.zoneId,
        initialTab: access ? AdminRestaurantEditorPage.accessTab : 0,
        onEditServices: _editCourier,
        channel: widget.channel,
      ),
    );
    if (mounted) _refresh();
  }

  Future<void> _openProducts(Map<String, dynamic> merchant) =>
      goToRestaurantPanel(context, merchant, channel: widget.channel);

  void _openStore(Map<String, dynamic> row, List<Map<String, dynamic>> categories) {
    void close(VoidCallback next) {
      Navigator.of(context, rootNavigator: true).pop();
      next();
    }

    showDialog<void>(
      context: context,
      builder: (_) => AdminStoreDetail(
        merchant: row,
        channel: widget.channel,
        readOnly: widget.readOnly,
        loader: () => loadStoreDetail(row, widget.channel, widget.zoneId),
        onEnter: () => _openProducts(row),
        onEdit: () => close(() => _editMerchant(row, categories)),
        onServices: () => close(() => _editCourier(row)),
        onAccess: () => close(() => _editMerchant(row, categories, access: true)),
        onBanner: () => close(() => _editBanner(null, merchant: row)),
        onPreview: () => close(() => _previewStore(row)),
        onOpenOrder: widget.onOpenOrder == null ? null : (id) => close(() => widget.onOpenOrder!(id)),
      ),
    ).then((_) => _refresh());
  }

  void _previewStore(Map<String, dynamic> row) => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => AdminStorePreview(merchant: row, channel: widget.channel, readOnly: widget.readOnly),
      ));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: FutureBuilder<Map<String, dynamic>>(
        future: future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            // Con `AdminModulePage` las pestañas se ven mientras carga.
            return const AdminModulePage(children: [Center(child: CircularProgressIndicator())]);
          }
          if (snapshot.hasError) {
            return AdminModulePage(children: [
              Center(
                child: FilledButton.icon(
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Reintentar'),
                ),
              ),
            ]);
          }

          final data = snapshot.data ?? const <String, dynamic>{};
          final settings = data['settings'] is Map
              ? Map<String, dynamic>.from(data['settings'] as Map)
              : <String, dynamic>{};
          final categories = _rows(data['categories']);
          final merchants = _rows(data['merchants']);
          final list = AdminStoresList(
            key: ValueKey('stores-${widget.channel}-${widget.zoneId}'),
            channel: widget.channel,
            zoneId: widget.zoneId,
            merchants: merchants,
            onRefresh: () async => _refresh(),
            onNew: () => _editMerchant(null, categories),
            onOpen: (row) => _openStore(row, categories),
            onEnter: widget.readOnly ? null : _openProducts,
            onPreview: _previewStore,
            onEdit: (row) => _editMerchant(row, categories),
            onServices: _editCourier,
            onAccess: (row) => _editMerchant(row, categories, access: true),
            onSummary: widget.onSummary,
            applications: _applicationsSection(),
          );
          if (!widget.showPromos) return list;
          final home = AdminStoresHome(
            banners: filterByService(_rows(data['banners']), _service),
            sections: filterByService(_rows(data['home_sections']), _service),
            categories: categories,
            merchants: merchants,
            visible: (row) => _envFlag(row, 'visible'),
            onRefresh: () async => _refresh(),
            onSettings: () => _editSettings(settings),
            onNewBanner: () => _editBanner(null),
            onNewSection: () => _editHomeSection(null),
            onNewCategory: () => _editCategory(null),
            onBanner: _editBanner,
            onSection: _editHomeSection,
            onCategory: _editCategory,
            scope: ServiceScopeSelector(
              value: _service,
              onChanged: (v) => setState(() => _service = v),
            ),
            serviceCategories: _service == null
                ? null
                : AdminServiceCategoriesSection(
                    key: ValueKey('svc-$_service-${widget.zoneId}-${widget.channel}'),
                    service: _service!,
                    zoneId: widget.zoneId,
                    channel: widget.channel,
                  ),
          );
          if (!widget.showMerchants) return home;
          return Column(children: [Expanded(child: list), Expanded(child: home)]);
        },
      ),
    );
  }
}

class _BannerDateRow extends StatelessWidget {
  final String label;
  final String empty;
  final DateTime? value;
  final bool endOfDay;
  final ValueChanged<DateTime?> onChanged;
  const _BannerDateRow({
    required this.label,
    required this.empty,
    required this.value,
    required this.onChanged,
    this.endOfDay = false,
  });

  @override
  Widget build(BuildContext context) {
    final date = value;
    String two(int n) => n.toString().padLeft(2, '0');
    return InkWell(
      onTap: () async {
        final now = DateTime.now();
        final picked = await showDatePicker(
          context: context,
          initialDate: date ?? now,
          firstDate: DateTime(2025),
          lastDate: DateTime(now.year + 3),
        );
        if (picked == null) return;
        onChanged(
          endOfDay
              ? DateTime(picked.year, picked.month, picked.day, 23, 59, 59)
              : picked,
        );
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: date == null
              ? null
              : IconButton(
                  tooltip: 'Quitar fecha',
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: () => onChanged(null),
                ),
        ),
        child: Text(date == null ? empty : '${two(date.day)}/${two(date.month)}/${date.year}'),
      ),
    );
  }
}
