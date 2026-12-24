import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'admin_services_board.dart' show adminServicesAttention;
import 'core/admin_ui.dart';

/// Un módulo del menú. [sections] son las pantallas que reúne, en el orden de sus pestañas.
class AdminMenuItem {
  final String label;
  final IconData icon;
  final List<int> sections;
  const AdminMenuItem(this.label, this.icon, this.sections);
}

/// Menú del panel: una entrada por módulo. Cada quien ve solo las pantallas que su cuenta permite.
const adminMenu = <(String, List<AdminMenuItem>)>[
  ('', [AdminMenuItem('Inicio', Icons.dashboard_rounded, [0])]),
  ('OPERACIÓN', [
    AdminMenuItem('En vivo', Icons.map_rounded, [1]),
    AdminMenuItem('Pedidos y viajes', Icons.receipt_long_rounded, [43]),
    AdminMenuItem('Alertas', Icons.shield_rounded, [6, 39]),
    AdminMenuItem('Soporte', Icons.support_agent_rounded, [41]),
  ]),
  ('PERSONAS', [
    AdminMenuItem('Conductores', Icons.drive_eta_rounded, [4]),
    AdminMenuItem('Solicitudes', Icons.how_to_reg_rounded, [40]),
    AdminMenuItem('Clientes', Icons.people_rounded, [5]),
    AdminMenuItem('Equipo', Icons.admin_panel_settings_rounded, [32]),
  ]),
  ('NEGOCIO', [
    AdminMenuItem('Restaurantes y Súper', Icons.storefront_rounded, [23]),
    AdminMenuItem('Servicios y precios', Icons.sell_outlined, [16, 8, 28, 44]),
    AdminMenuItem('Promociones', Icons.card_giftcard_rounded, [35, 25, 29, 36]),
    AdminMenuItem('Asesores de ventas', Icons.badge_rounded, [37]),
    AdminMenuItem('Dinero', Icons.account_balance_wallet_rounded, [38, 9, 22, 33]),
  ]),
  ('COMUNICACIÓN', [
    AdminMenuItem('Avisos y tutoriales', Icons.notifications_active_rounded, [15, 42, 45]),
  ]),
  ('SISTEMA', [
    AdminMenuItem('Ciudades', Icons.location_city_rounded, [7]),
    AdminMenuItem('Reportes', Icons.bar_chart_rounded, [10, 14]),
    AdminMenuItem('App y pruebas', Icons.phone_iphone_rounded, [12, 11, 20, 21]),
  ]),
];

/// Nombre de cada pantalla cuando es una pestaña de su módulo.
const adminTabLabels = <int, String>{
  6: 'Emergencias',
  39: 'Viajes sospechosos',
  16: 'Servicios',
  8: 'Tarifas',
  28: 'Demanda',
  44: 'Búsqueda y ofertas',
  35: 'Cupones y premios',
  25: 'Niveles',
  29: 'Campeonato',
  36: 'Banners',
  38: 'Billeteras',
  9: 'Pagos',
  22: 'Suscripciones',
  33: 'Deudas y ajustes',
  15: 'Enviar',
  42: 'Tutoriales',
  45: 'Redes y descarga',
  10: 'Resultados',
  14: 'Quién hizo qué',
  12: 'Versiones',
  11: 'Mantenimiento',
  20: 'Cuentas de prueba',
  21: 'Prueba de carga',
};

AdminMenuItem? adminMenuItemOf(int section) {
  for (final group in adminMenu) {
    for (final item in group.$2) {
      if (item.sections.contains(section)) return item;
    }
  }
  return null;
}

/// Lo que espera respuesta en cada pantalla (la 43 la cuenta su propia lista).
final adminPending = ValueNotifier<Map<int, int>>(const {});

int adminPendingOf(AdminMenuItem item) => item.sections.fold(
    0, (sum, s) => sum + (s == 43 ? adminServicesAttention.value : adminPending.value[s] ?? 0));

class AdminCountBadge extends StatelessWidget {
  final int count;
  final Color color;
  final Color ink;
  const AdminCountBadge(this.count, {super.key, this.color = const Color(0xFFD92D20), this.ink = Colors.white});

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 18),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(9)),
        child: Text(count > 99 ? '99+' : '$count',
            textAlign: TextAlign.center,
            style: TextStyle(color: ink, fontSize: 11, height: 1, fontWeight: FontWeight.w800)),
      );
}

/// Ciudad y datos que se están viendo, en un solo botón.
class AdminScopePill extends StatelessWidget {
  final String city;
  final String detail;
  final bool preview;
  final VoidCallback? onTap;
  const AdminScopePill({super.key, required this.city, required this.detail, required this.preview, this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xFFF8FAFC),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Color(0xFFD6DFEB))),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            constraints: const BoxConstraints(minHeight: 42),
            padding: EdgeInsets.symmetric(horizontal: MediaQuery.sizeOf(context).width < 700 ? 8 : 11, vertical: 3),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.location_on_rounded, size: 17, color: preview ? const Color(0xFFB54708) : adminUiBlue),
              const SizedBox(width: 7),
              Flexible(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(city,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: MediaQuery.sizeOf(context).width < 700 ? 12 : 13, height: 1.15, fontWeight: FontWeight.w800, color: adminUiInk)),
                  Text(detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 10.5,
                          height: 1.15,
                          fontWeight: FontWeight.w700,
                          color: preview ? const Color(0xFFB54708) : adminUiMuted)),
                ]),
              ),
              if (onTap != null) const Icon(Icons.expand_more_rounded, size: 18, color: adminUiMuted),
            ]),
          ),
        ),
      );
}

/// Fila con botón redondo para elegir una sola opción.
class AdminRadioRow extends StatelessWidget {
  final String title;
  final String help;
  final bool selected;
  final VoidCallback? onTap;
  const AdminRadioRow({super.key, required this.title, required this.help, required this.selected, this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        inMutuallyExclusiveGroup: true,
        checked: selected,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            child: Row(children: [
              Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                  color: selected ? adminUiBlue : const Color(0xFF98A2B3)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: adminUiInk)),
                  Text(help, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: adminUiMuted)),
                ]),
              ),
            ]),
          ),
        ),
      );
}

/// Barra superior de la computadora.
class AdminTopBar extends StatelessWidget {
  final String title;
  final Widget scope;
  final VoidCallback? onNewTrip;
  final VoidCallback onRefresh;
  final Widget account;
  const AdminTopBar(
      {super.key, required this.title, required this.scope, this.onNewTrip, required this.onRefresh, required this.account});

  @override
  Widget build(BuildContext context) => Container(
        height: 66,
        margin: const EdgeInsets.fromLTRB(18, 12, 18, 0),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFDDE6F0)),
          boxShadow: const [BoxShadow(color: Color(0x120F172A), blurRadius: 22, offset: Offset(0, 8))],
        ),
        child: Row(children: [
          Expanded(
            child: Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: adminUiInk)),
          ),
          const SizedBox(width: 9),
          ConstrainedBox(
              constraints: BoxConstraints(maxWidth: math.min(260, MediaQuery.sizeOf(context).width * .36)), child: scope),
          if (onNewTrip != null) ...[
            const SizedBox(width: 9),
            // `.bt.f.s`: la versión chica del botón.
            FilledButton.icon(
                onPressed: onNewTrip,
                style: const ButtonStyle(
                  minimumSize: WidgetStatePropertyAll(Size(0, 34)),
                  padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 12)),
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Nuevo viaje', style: TextStyle(fontSize: 12))),
          ],
          const SizedBox(width: 9),
          IconButton(tooltip: 'Actualizar', onPressed: onRefresh, icon: const Icon(Icons.refresh_rounded, size: 20)),
          const SizedBox(width: 9),
          account,
        ]),
      );
}

/// Barra inferior del teléfono: lo de cada día a un toque y el resto en «Más».
class AdminBottomBar extends StatelessWidget {
  final int selected;
  final List<AdminMenuItem> items;
  final ValueChanged<int> onSelected;
  final VoidCallback onMore;
  const AdminBottomBar(
      {super.key, required this.selected, required this.items, required this.onSelected, required this.onMore});

  static const _main = [0, 43, 1, 4];

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        child: SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: adminUiLine))),
            child: ListenableBuilder(
              listenable: Listenable.merge([adminPending, adminServicesAttention]),
              builder: (context, _) {
                final main = [
                  for (final s in _main) ...items.where((i) => i.sections.contains(s)),
                ];
                final rest = items.where((i) => !main.contains(i));
                return Row(children: [
                  for (final item in main)
                    Expanded(
                      child: _button(item.icon, item.sections.first == 43 ? 'Pedidos' : item.label,
                          item.sections.contains(selected), adminPendingOf(item), () => onSelected(item.sections.first)),
                    ),
                  Expanded(
                    child: _button(Icons.menu_rounded, 'Más', !main.any((i) => i.sections.contains(selected)),
                        rest.fold(0, (sum, i) => sum + adminPendingOf(i)), onMore),
                  ),
                ]);
              },
            ),
          ),
        ),
      );

  Widget _button(IconData icon, String label, bool on, int count, VoidCallback onTap) {
    final color = on ? adminUiBlue : adminUiMuted;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 50),
        child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
          Stack(clipBehavior: Clip.none, children: [
            Icon(icon, size: 22, color: color),
            if (count > 0) Positioned(left: 16, top: -6, child: AdminCountBadge(count)),
          ]),
          const SizedBox(height: 2),
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, height: 1.3, color: color, fontWeight: on ? FontWeight.w800 : FontWeight.w700)),
        ]),
      ),
    );
  }
}
