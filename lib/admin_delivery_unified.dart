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

/// Restaurantes y Súper: los locales de la ciudad, su portada, el envío, los cortes y sus ajustes.
/// Abrir la pantalla no escribe nada.
class AdminDeliveryUnifiedPage extends StatefulWidget {
  final String channel;
  final String? countryCode;
  final String? zoneId;
  final String zoneName;
  final bool readOnly;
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

  List<Widget> _extras(BuildContext context, AdminRulesController rules, String environment) => [
        AdminMarketplacePage(
          key: ValueKey('store-types-$environment-${widget.zoneId}'),
          channel: environment,
          zoneId: widget.zoneId,
          countryCode: widget.countryCode,
          readOnly: widget.readOnly,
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
                    )),
            last: widget.zoneId == null || environment != 'preview',
          ),
          if (widget.zoneId != null && environment == 'preview')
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
        onOpenOrder: widget.onOpenOrder,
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
              )),
          AdminModuleTab('Cortes', Icons.account_balance_wallet_outlined, (_) => AdminDeliverySettlementsPage(
                key: ValueKey('settlements-$_scope'),
                channel: widget.channel,
                zoneId: widget.zoneId,
                zoneName: widget.zoneName,
              )),
          if (widget.settings != null)
            AdminModuleTab('Ajustes', Icons.tune_rounded, (_) => widget.settings!(_extras)),
        ],
      );
}
