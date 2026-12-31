import 'package:flutter/material.dart';

import 'admin_driver_quick_offers.dart';
import 'admin_fare_rounding.dart';
import 'admin_module_ui.dart';
import 'admin_pricing_page.dart';
import 'admin_zone_access.dart';
import 'admin_zone_cancellation_fees.dart';

/// Cancelación, redondeo y botones de oferta de la ciudad.
class AdminPricingChargesTab extends StatelessWidget {
  const AdminPricingChargesTab({super.key, required this.data, this.access = AdminPricingAccess.full});

  final PricingData data;
  final AdminPricingAccess access;

  @override
  Widget build(BuildContext context) => AdminModulePage(children: [
        AdminZoneCancellationFeesEditor(
            key: ValueKey('cancellation-fees-${data.zoneId}'),
            channel: data.channel,
            zone: data.zone,
            canEdit: access.editFares),
        AdminFareRoundingEditor(
            key: ValueKey('fare-rounding-${data.currency}'),
            channel: data.channel,
            currencyCode: data.currency,
            canEdit: !access.operator),
        AdminDriverQuickOffersEditor(
            key: ValueKey('quick-offers-${data.zoneId}'),
            channel: data.channel,
            zone: data.zone,
            services: data.services,
            canEdit: access.editFares),
      ]);
}
