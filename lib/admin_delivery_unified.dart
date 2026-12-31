import 'package:flutter/material.dart';

import 'admin_delivery_dashboard.dart';
import 'admin_delivery_settlements.dart';
import 'admin_marketplace.dart';
import 'admin_marketplace_demos.dart';
import 'admin_marketplace_phase2.dart';
import 'admin_marketplace_requirements.dart';
import 'admin_module_ui.dart';
import 'admin_restaurant_panel_access.dart';
import 'admin_rules.dart';
import 'admin_store_access.dart';

/// Restaurantes y Súper: los locales de la ciudad, su portada, el envío, los cortes y sus ajustes.
/// Abrir la pantalla no escribe nada.
class AdminDeliveryUnifiedPage extends StatefulWidget {
  final String channel;
  final String? countryCode;
  final String? zoneId;
  final String zoneName;
  final bool readOnly;
  final AdminStoreAccess access;
  final VoidCallback? onOpenServices;
  final void Function(String orderId)? onOpenOrder;

  /// Reglas de pedidos; [extras] son las tarjetas que van debajo en «Ajustes».
  final Widget Function(AdminRuleExtras extras)? settings;

  const AdminDeliveryUnifiedPage({
    super.key,
    required this.channel,
    this.countryCode,
    this.zoneId,
    this.zoneName = '',
    this.readOnly = false,
    this.access = AdminStoreAccess.full,
    this.onOpenServices,
    this.onOpenOrder,
    this.settings,
  });

  @override
  State<AdminDeliveryUnifiedPage> createState() => _AdminDeliveryUnifiedPageState();
}

class _AdminDeliveryUnifiedPageState extends State<AdminDeliveryUnifiedPage> {
  int tab = 0;

  String get _scope => '${widget.channel}-${widget.zoneId}';

  void _open(Widget Function(BuildContext) page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: page));

  /// El resumen de ventas, envíos y cortes por periodo.
  void _summary() => _open((page) => Scaffold(
        appBar: AppBar(title: const Text('Resumen de ventas')),
        body: AdminDeliveryDashboard(
          channel: widget.channel,
          zoneId: widget.zoneId,
          servicesLink: widget.onOpenServices != null || !widget.access.operator,
          onOpenTab: (value) {
            Navigator.of(page).pop();
            if (value < 0) {
              widget.onOpenServices?.call();
            } else {
              setState(() => tab = 3);
            }
          },
        ),
      ));

  /// El operador abre las cuentas del pedido aquí mismo: «Pedidos y viajes» pide otros permisos.
  void _openOrderAccounts(String id) => _open((_) => AdminMarketplacePhase2Page(
        ordersOnly: true,
        channel: widget.channel,
        zoneId: widget.zoneId,
        openOrderId: id,
        access: widget.access,
      ));

  List<Widget> _extras(BuildContext context, AdminRulesController rules, String environment) =>
      _cards(context, environment);

  List<Widget> _cards(BuildContext context, String environment) => [
        AdminMarketplacePage(
          key: ValueKey('store-types-$environment-${widget.zoneId}'),
          channel: environment,
          zoneId: widget.zoneId,
          countryCode: widget.countryCode,
          readOnly: widget.readOnly,
          access: widget.access,
          settingsOnly: true,
        ),
        AdminCard(children: [
          AdminRow(
            icon: Icons.fact_check_outlined,
            title: 'Documentos que se le piden a un local',
            subtitle: 'Carné del dueño, permiso y otros',
            onTap: () => showDialog<void>(
                context: context,
                barrierDismissible: false,
                builder: (_) => AdminMarketplaceRequirementsPage(
                      channel: widget.channel,
                      countryCode: widget.countryCode,
                      zoneId: widget.zoneId,
                      canEdit: widget.access.edit,
                    )),
            last: widget.zoneId == null || environment != 'preview' || widget.access.operator,
          ),
          if (widget.zoneId != null && environment == 'preview' && !widget.access.operator)
            AdminRow(
              icon: Icons.restaurant_rounded,
              title: 'Locales de demostración',
              subtitle: 'Para mostrar o probar',
              onTap: () => _open((page) => Scaffold(
                    appBar: AppBar(title: const Text('Locales de demostración')),
                    body: ListView(padding: const EdgeInsets.all(16), children: [
                      AdminMarketplaceDemoSection(
                        zoneId: widget.zoneId!,
                        channel: environment,
                        onOpenProducts: (m) => goToRestaurantPanel(page, m, channel: environment),
                      ),
                    ]),
                  )),
              last: true,
            ),
        ]),
      ];

  Widget _marketplace({required bool stores}) => AdminMarketplacePage(
        key: ValueKey('${stores ? 'stores' : 'home'}-$_scope'),
        channel: widget.channel,
        zoneId: widget.zoneId,
        countryCode: widget.countryCode,
        showMerchants: stores,
        showPromos: !stores,
        readOnly: widget.readOnly,
        access: widget.access,
        onOpenOrder: widget.access.operator ? _openOrderAccounts : widget.onOpenOrder,
        onSummary: _summary,
      );

  @override
  Widget build(BuildContext context) => AdminModuleTabs(
        atTop: true,
        selected: tab,
        onSelected: (value) => setState(() => tab = value),
        tabs: [
          AdminModuleTab('Locales', Icons.storefront_rounded, (_) => _marketplace(stores: true), header: true),
          AdminModuleTab('Portada y categorías', Icons.campaign_outlined, (_) => _marketplace(stores: false)),
          AdminModuleTab('Envío y Plus', Icons.local_shipping_outlined, (_) => AdminMarketplacePhase2Page(
                key: ValueKey('logistics-$_scope'),
                channel: widget.channel,
                zoneId: widget.zoneId,
                countryCode: widget.countryCode,
                access: widget.access,
              )),
          AdminModuleTab('Cortes', Icons.account_balance_wallet_outlined, (_) => AdminDeliverySettlementsPage(
                key: ValueKey('settlements-$_scope'),
                channel: widget.channel,
                zoneId: widget.zoneId,
                zoneName: widget.zoneName,
                access: widget.access,
              )),
          // El operador no ve los interruptores: solo lo de su ciudad.
          if (widget.access.operator)
            AdminModuleTab('Ajustes', Icons.tune_rounded,
                (context) => ListView(padding: const EdgeInsets.all(16), children: _cards(context, widget.channel)))
          else if (widget.settings != null)
            AdminModuleTab('Ajustes', Icons.tune_rounded, (_) => widget.settings!(_extras)),
        ],
      );
}
