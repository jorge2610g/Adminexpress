import 'package:flutter/material.dart';

import 'admin_module_ui.dart';
import 'admin_services_dialogs.dart' show SvChip;
import 'admin_services_model.dart';
import 'core/admin_ui.dart';

/// Pestaña «Portada y categorías»: en General, las secciones del inicio; en cada servicio,
/// sus banners, carruseles y categorías.
class AdminStoresHome extends StatelessWidget {
  final List<Map<String, dynamic>> banners, sections, merchants;

  /// Disponible en el entorno que se está viendo.
  final bool Function(Map<String, dynamic> row) visible;
  final Future<void> Function() onRefresh;
  /// `null`: la cuenta no puede.
  final VoidCallback? onSettings, onNewBanner, onNewSection;
  final void Function(Map<String, dynamic>)? onBanner, onSection;

  /// Filas que esta cuenta puede abrir para cambiarlas.
  final bool Function(Map<String, dynamic> row)? editable;

  /// Selector de servicio y, si hay uno elegido, sus categorías.
  final Widget scope;
  final Widget? serviceCategories;

  /// Lo que se ve con «General» elegido (sin servicio).
  final Widget? general;

  const AdminStoresHome({
    super.key,
    required this.banners,
    required this.sections,
    required this.merchants,
    required this.visible,
    required this.onRefresh,
    required this.onSettings,
    required this.onNewBanner,
    required this.onNewSection,
    required this.onBanner,
    required this.onSection,
    required this.scope,
    this.serviceCategories,
    this.general,
    this.editable,
  });

  bool _on(Map<String, dynamic> row) => row['active'] == true && visible(row);

  String _bannerKind(Map<String, dynamic> b) {
    final id = b['merchant_id']?.toString();
    for (final m in merchants) {
      if (m['id']?.toString() == id) return 'Banner · ${m['name']}';
    }
    return 'Banner';
  }

  Widget _row(IconData icon, Map<String, dynamic> row, String fallback, String subtitle,
      void Function(Map<String, dynamic>)? action) {
    final onTap = action == null || !(editable?.call(row) ?? true) ? null : () => action(row);
    return AdminRow(
      icon: icon,
      title: '${row['title'] ?? fallback}',
      subtitle: subtitle,
      badge: _on(row) ? null : const SvChip('Apagado', svGray),
      value: onTap == null
          ? null
          : IconButton(
              tooltip: 'Editar ${row['title'] ?? fallback}',
              icon: const Icon(Icons.edit_outlined, size: 20, color: adminUiInk),
              onPressed: onTap),
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) => AdminModulePage(
        onRefresh: onRefresh,
        children: [
          scope,
          const SizedBox(height: 12),
          if (general != null)
            general!
          else ...[
            AdminCard(
              title: 'Portada de la app',
              subtitle: 'Lo que ve el cliente al entrar.',
              trailing: onNewBanner == null && onNewSection == null && onSettings == null
                  ? null
                  : PopupMenuButton<String>(
                tooltip: 'Agregar',
                onSelected: (v) => v == 'banner'
                    ? onNewBanner!()
                    : v == 'section'
                        ? onNewSection!()
                        : onSettings!(),
                itemBuilder: (_) => [
                  if (onNewBanner != null) const PopupMenuItem(value: 'banner', child: Text('Banner')),
                  if (onNewSection != null) const PopupMenuItem(value: 'section', child: Text('Carrusel')),
                  if (onSettings != null)
                    const PopupMenuItem(value: 'texts', child: Text('Nombre y textos de la portada')),
                ],
                child: IgnorePointer(
                  child: OutlinedButton.icon(onPressed: () {}, icon: const Icon(Icons.add_rounded, size: 18), label: const Text('Agregar')),
                ),
              ),
              children: [
                const Divider(height: 1, color: adminUiLine),
                for (final b in banners) _row(Icons.campaign_outlined, b, 'Banner', _bannerKind(b), onBanner),
                for (final s in sections)
                  _row(Icons.view_carousel_outlined, s, 'Sección', 'Carrusel · orden ${s['sort_order'] ?? ''}', onSection),
                if (banners.isEmpty && sections.isEmpty) const Text('Todavía no hay banners ni carruseles.'),
              ],
            ),
            if (serviceCategories != null) serviceCategories!,
          ],
        ],
      );
}

/// Los tipos de local de la app (Restaurantes, Mercados…); va en «Ajustes».
class AdminStoreTypesCard extends StatelessWidget {
  final List<Map<String, dynamic>> categories;
  final bool Function(Map<String, dynamic> row) visible;

  /// `null` en solo lectura.
  final VoidCallback? onNew;
  final void Function(Map<String, dynamic>)? onEdit;

  const AdminStoreTypesCard({super.key, required this.categories, required this.visible, this.onNew, this.onEdit});

  bool _on(Map<String, dynamic> row) => row['active'] == true && visible(row);

  @override
  Widget build(BuildContext context) => AdminCard(
        title: 'Tipos de local',
        trailing: onNew == null
            ? null
            : OutlinedButton.icon(onPressed: onNew, icon: const Icon(Icons.add_rounded, size: 18), label: const Text('Agregar')),
        children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in categories)
              ActionChip(
                shape: const StadiumBorder(),
                label: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text('${c['name'] ?? 'Categoría'}${_on(c) ? '' : ' · apagada'}'),
                  if (onEdit != null) ...[
                    const SizedBox(width: 7),
                    const Icon(Icons.edit_outlined, size: 14, color: adminUiInk),
                  ],
                ]),
                onPressed: onEdit == null ? null : () => onEdit!(c),
              ),
          ]),
          if (categories.isEmpty) const Text('Todavía no hay categorías.'),
        ],
      );
}
