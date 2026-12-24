import 'package:flutter/material.dart';

import 'admin_module_ui.dart';
import 'admin_services_dialogs.dart' show SvChip;
import 'admin_services_model.dart';
import 'core/admin_ui.dart';

/// Pestaña «Portada y categorías»: banners y carruseles de la app y las categorías.
class AdminStoresHome extends StatelessWidget {
  final List<Map<String, dynamic>> banners, sections, categories, merchants;

  /// Disponible en el entorno que se está viendo.
  final bool Function(Map<String, dynamic> row) visible;
  final Future<void> Function() onRefresh;
  final VoidCallback onSettings, onNewBanner, onNewSection, onNewCategory;
  final void Function(Map<String, dynamic>) onBanner, onSection, onCategory;

  /// Selector de servicio y, si hay uno elegido, sus categorías.
  final Widget scope;
  final Widget? serviceCategories;

  const AdminStoresHome({
    super.key,
    required this.banners,
    required this.sections,
    required this.categories,
    required this.merchants,
    required this.visible,
    required this.onRefresh,
    required this.onSettings,
    required this.onNewBanner,
    required this.onNewSection,
    required this.onNewCategory,
    required this.onBanner,
    required this.onSection,
    required this.onCategory,
    required this.scope,
    this.serviceCategories,
  });

  bool _on(Map<String, dynamic> row) => row['active'] == true && visible(row);

  String _bannerKind(Map<String, dynamic> b) {
    final id = b['merchant_id']?.toString();
    for (final m in merchants) {
      if (m['id']?.toString() == id) return 'Banner · ${m['name']}';
    }
    return 'Banner';
  }

  Widget _row(IconData icon, Map<String, dynamic> row, String fallback, String subtitle, VoidCallback onTap) => AdminRow(
        icon: icon,
        title: '${row['title'] ?? fallback}',
        subtitle: subtitle,
        badge: _on(row) ? null : const SvChip('Apagado', svGray),
        value: IconButton(
            tooltip: 'Editar ${row['title'] ?? fallback}',
            icon: const Icon(Icons.edit_outlined, size: 20, color: adminUiInk),
            onPressed: onTap),
        onTap: onTap,
      );

  @override
  Widget build(BuildContext context) => AdminModulePage(
        onRefresh: onRefresh,
        children: [
          scope,
          const SizedBox(height: 12),
          AdminCard(
            title: 'Portada de la app',
            subtitle: 'Lo que ve el cliente al entrar.',
            trailing: PopupMenuButton<String>(
              tooltip: 'Agregar',
              onSelected: (v) => v == 'banner'
                  ? onNewBanner()
                  : v == 'section'
                      ? onNewSection()
                      : onSettings(),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'banner', child: Text('Banner')),
                PopupMenuItem(value: 'section', child: Text('Carrusel')),
                PopupMenuItem(value: 'texts', child: Text('Nombre y textos de la portada')),
              ],
              child: IgnorePointer(
                child: OutlinedButton.icon(onPressed: () {}, icon: const Icon(Icons.add_rounded, size: 18), label: const Text('Agregar')),
              ),
            ),
            children: [
              const Divider(height: 1, color: adminUiLine),
              for (final b in banners) _row(Icons.campaign_outlined, b, 'Banner', _bannerKind(b), () => onBanner(b)),
              for (final s in sections)
                _row(Icons.view_carousel_outlined, s, 'Sección', 'Carrusel · orden ${s['sort_order'] ?? ''}', () => onSection(s)),
              if (banners.isEmpty && sections.isEmpty) const Text('Todavía no hay banners ni carruseles.'),
            ],
          ),
          if (serviceCategories != null)
            serviceCategories!
          else
            AdminCard(
              title: 'Categorías',
              trailing: OutlinedButton.icon(
                  onPressed: onNewCategory, icon: const Icon(Icons.add_rounded, size: 18), label: const Text('Agregar')),
              children: [
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final c in categories)
                    ActionChip(
                      shape: const StadiumBorder(),
                      label: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text('${c['name'] ?? 'Categoría'}${_on(c) ? '' : ' · apagada'}'),
                        const SizedBox(width: 7),
                        const Icon(Icons.edit_outlined, size: 14, color: adminUiInk),
                      ]),
                      onPressed: () => onCategory(c),
                    ),
                ]),
                if (categories.isEmpty) const Text('Todavía no hay categorías.'),
              ],
            ),
        ],
      );
}
