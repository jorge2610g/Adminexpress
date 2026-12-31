import 'dart:async';

import 'package:flutter/material.dart';

import 'core/admin_friendly_error.dart';

import 'core/supabase_client.dart';
import 'admin_home_sections.dart';
import 'admin_image_upload_field.dart';
import 'banner_date_row.dart';
import 'admin_restaurant_editor.dart';
import 'admin_stores_detail.dart';
import 'admin_stores_home.dart';
import 'admin_module_ui.dart';
import 'admin_stores_list.dart';
import 'admin_stores_preview.dart';
import 'admin_service_home.dart';
import 'admin_store_access.dart';
import 'admin_restaurant_panel_access.dart';
import 'core/admin_zone_clock.dart';
import 'core/admin_controls.dart';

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
  final AdminStoreAccess access;

  /// Solo las tarjetas que van en «Ajustes» (tipos de local y textos de la portada),
  /// sin desplazamiento propio.
  final bool settingsOnly;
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
    this.access = AdminStoreAccess.full,
    this.settingsOnly = false,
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

  /// Sube en cada actualización, para que «General» también vuelva a cargar.
  int _revision = 0;

  /// Locales de la zona, para elegir de quién es un anuncio.
  List<Map<String, dynamic>> _bannerMerchants = const [];

  @override
  void initState() {
    super.initState();
    future = _load();
    applicationsFuture = _loadApplications();
  }

  Future<List<Map<String, dynamic>>> _loadApplications() async {
    // Solo la lista de locales las muestra.
    if (!widget.showMerchants || widget.settingsOnly) return const [];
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
    // La lista de locales y «Ajustes» no usan lo de la portada: no se pide.
    if (!widget.showPromos || widget.settingsOnly) {
      _bannerMerchants = _rows(state['merchants']);
      return state;
    }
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
      _revision++;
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
                    AdminBannerDateRow(
                      label: 'Desde',
                      empty: 'Desde ahora',
                      value: startsAt,
                      onChanged: (value) => setLocal(() => startsAt = value),
                    ),
                    AdminBannerDateRow(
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
      bool locked = false,
    }) =>
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          RadioListTile<String>(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: 'zone',
            groupValue: value,
            onChanged: locked ? null : (v) => onChanged(v ?? 'zone'),
            title: Text(zoneLabel),
          ),
          RadioListTile<String>(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: 'flat',
            groupValue: value,
            onChanged: locked ? null : (v) => onChanged(v ?? 'flat'),
            title: Text(flatLabel),
          ),
          if (value == 'flat')
            Padding(
              padding: const EdgeInsets.only(left: 4, right: 4, bottom: 6),
              child: TextField(
                controller: flatController,
                enabled: !locked,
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
                      locked: !widget.access.money,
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
                      locked: !widget.access.money,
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
        // Sin «dinero» vuelven los valores guardados tal cual.
        'p_courier_flat_fare': widget.access.money ? courierValue : row['courier_flat_fare'],
        'p_menu_pricing': menuPricing,
        'p_menu_flat_fee': widget.access.money ? menuValue : row['menu_flat_fee'],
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
        access: widget.access,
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
        access: widget.access,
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
        // Entrar al panel del local es del principal.
        builder: (_) => AdminStorePreview(
            merchant: row, channel: widget.channel, readOnly: widget.readOnly || widget.access.operator),
      ));

  /// Tarjetas de «Ajustes»: tipos de local y textos de la portada.
  Widget _settingsCards() => FutureBuilder<Map<String, dynamic>>(
        future: future,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _refresh,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('No se pudieron cargar los tipos de local. Reintentar'),
              ),
            );
          }
          final data = snapshot.data;
          if (data == null) return const LinearProgressIndicator();
          final settings = data['settings'] is Map
              ? Map<String, dynamic>.from(data['settings'] as Map)
              : <String, dynamic>{};
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AdminStoreTypesCard(
              categories: _rows(data['categories']),
              visible: (row) => _envFlag(row, 'visible'),
              // Los tipos de local y los textos son de todas las ciudades.
              onNew: widget.readOnly || widget.access.operator ? null : () => _editCategory(null),
              onEdit: widget.readOnly || widget.access.operator ? null : _editCategory,
            ),
            if (!widget.readOnly && !widget.access.operator)
              AdminCard(children: [
                AdminRow(
                  icon: Icons.edit_outlined,
                  title: 'Nombre y textos de la portada',
                  subtitle: 'Nombre del módulo, buscador y título',
                  onTap: () => _editSettings(settings),
                  last: true,
                ),
              ]),
          ]);
        },
      );

  @override
  Widget build(BuildContext context) {
    if (widget.settingsOnly) {
      return widget.zoneId == null ? const SizedBox.shrink() : _settingsCards();
    }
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
          Widget list() => FutureBuilder<List<Map<String, dynamic>>>(
            future: applicationsFuture,
            builder: (context, applications) {
              final waiting = applications.connectionState == ConnectionState.waiting;
              return AdminStoresList(
                key: ValueKey('stores-${widget.channel}-${widget.zoneId}'),
                channel: widget.channel,
                zoneId: widget.zoneId,
                merchants: merchants,
                onRefresh: () async => _refresh(),
                onNew: widget.access.edit ? () => _editMerchant(null, categories) : null,
                onOpen: (row) => _openStore(row, categories),
                onEnter: widget.readOnly || widget.access.operator ? null : _openProducts,
                onPreview: _previewStore,
                onEdit: widget.access.edit ? (row) => _editMerchant(row, categories) : null,
                onServices: widget.access.edit ? _editCourier : null,
                onAccess: widget.access.operator ? null : (row) => _editMerchant(row, categories, access: true),
                onSummary: widget.onSummary,
                // Al reintentar no se deja el error viejo a la vista.
                applications: applications.hasError ? null : applications.data,
                applicationsError: waiting ? null : applications.error,
                onRetryApplications: _refresh,
                onApprove: widget.readOnly || widget.zoneId == null || !widget.access.approve
                    ? null
                    : (row) => _reviewApplication(row, approve: true),
                onReject: widget.readOnly || !widget.access.approve ? null : (row) => _reviewApplication(row, approve: false),
                onDocuments: _showApplicationDocuments,
              );
            },
          );
          if (!widget.showPromos) return list();
          final home = AdminStoresHome(
            banners: filterByService(_rows(data['banners']), _service),
            sections: filterByService(_rows(data['home_sections']), _service),
            merchants: merchants,
            visible: (row) => _envFlag(row, 'visible'),
            onRefresh: () async => _refresh(),
            onSettings: widget.access.operator ? null : () => _editSettings(settings),
            onNewBanner: widget.access.edit ? () => _editBanner(null) : null,
            onNewSection: widget.access.edit ? () => _editHomeSection(null) : null,
            onBanner: widget.access.edit ? _editBanner : null,
            onSection: widget.access.edit ? _editHomeSection : null,
            // Lo que comparten varias ciudades lo cambia solo el principal.
            editable: (row) => !widget.access.operator || row['zone_id']?.toString() == widget.zoneId,
            scope: ServiceScopeSelector(
              value: _service,
              onChanged: (v) => setState(() => _service = v),
            ),
            general: _service != null
                ? null
                : AdminHomeSections(
                    key: ValueKey('general-${widget.zoneId}-${widget.channel}'),
                    channel: widget.channel,
                    zoneId: widget.zoneId,
                    merchants: merchants,
                    readOnly: widget.readOnly || !(widget.access.edit || widget.access.operator && widget.access.ads),
                    storesOnly: widget.access.operator && !widget.access.ads,
                    revision: _revision,
                  ),
            serviceCategories: _service == null
                ? null
                : AdminServiceCategoriesSection(
                    key: ValueKey('svc-$_service-${widget.zoneId}-${widget.channel}'),
                    service: _service!,
                    zoneId: widget.zoneId,
                    channel: widget.channel,
                    canEdit: widget.access.edit,
                    ownZoneOnly: widget.access.operator,
                  ),
          );
          if (!widget.showMerchants) return home;
          return Column(children: [Expanded(child: list()), Expanded(child: home)]);
        },
      ),
    );
  }
}
