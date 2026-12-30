import 'package:flutter/material.dart';

import 'admin_config_pages.dart';
import 'admin_module_ui.dart';
import 'admin_rules.dart';

/// Reglas de viajes: buscar conductor y programados a la izquierda; el viaje a la derecha.
class AdminPricingTripRulesTab extends StatefulWidget {
  const AdminPricingTripRulesTab({
    super.key,
    required this.channel,
    required this.zoneId,
    required this.canEdit,
    required this.canEditRules,
    this.allowPreview = true,
  });

  final String channel;
  final String? zoneId;
  final bool canEdit;
  final bool canEditRules;
  final bool allowPreview;

  @override
  State<AdminPricingTripRulesTab> createState() => _AdminPricingTripRulesTabState();
}

class _AdminPricingTripRulesTabState extends State<AdminPricingTripRulesTab> {
  final rules = AdminRulesController();

  @override
  void dispose() {
    rules.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AdminSearchRulesPage(canEdit: widget.canEdit),
      ...adminScheduledForm(canEdit: widget.canEdit),
      AdminRulesPage(
        embedded: true,
        showPlaceNote: false,
        title: 'Viajes programados',
        subtitle: '',
        channel: widget.channel,
        zoneId: widget.zoneId,
        canEdit: widget.canEditRules,
        allowPreview: widget.allowPreview,
        controller: rules,
        groups: const [
          AdminRuleGroup('Precio de los programados', ['scheduled_fixed_price_enabled']),
          AdminRuleGroup('Formas de pedir', ['ride_request_modes_enabled']),
          AdminRuleGroup('Conductor lejos', ['far_driver_warning_enabled']),
        ],
      ),
    ]);
    final right = AdminTripRulesPage(
      channel: widget.channel,
      zoneId: widget.zoneId,
      canEdit: widget.canEditRules,
      allowPreview: widget.allowPreview,
    );
    return AdminModulePage(children: [
      LayoutBuilder(
        builder: (_, box) => box.maxWidth < 860
            ? Column(children: [left, right])
            : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: left),
                const SizedBox(width: 14),
                Expanded(child: right),
              ]),
      ),
    ]);
  }
}
