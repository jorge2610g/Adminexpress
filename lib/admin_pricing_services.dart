import 'package:flutter/material.dart';

import 'admin_module_ui.dart';
import 'admin_people_board.dart';
import 'admin_pricing_model.dart';
import 'admin_pricing_page.dart';
import 'admin_pricing_service_dialog.dart';
import 'admin_pricing_fare_dialog.dart';
import 'admin_services_dialogs.dart' show SvChip, SvNote;
import 'admin_services_model.dart';
import 'core/admin_friendly_labels.dart';
import 'core/admin_money.dart';
import 'core/admin_ui.dart';

export 'admin_pricing_service_dialog.dart' show showServiceEditor;

const serviceStateColors = {'Activo': svGreen, 'Muy pronto': svAmber, 'Apagado': svGray};

IconData serviceIcon(Json s) => '${s['service_key']}'.startsWith('parcel') || s['service_key'] == 'delivery'
    ? Icons.inventory_2_outlined
    : switch (s['vehicle_type']) {
        'motorcycle' => Icons.two_wheeler_rounded,
        'any' => Icons.commute_rounded,
        _ => Icons.local_taxi_rounded,
      };

/// Lista de servicios con su precio y la calculadora.
class AdminPricingServicesTab extends StatefulWidget {
  const AdminPricingServicesTab({
    super.key,
    required this.data,
    required this.channel,
    required this.canFares,
    required this.onChanged,
    this.onOpenLocalDelivery,
    this.localName = '',
  });

  final PricingData data;
  final String channel;
  final bool canFares;
  final VoidCallback onChanged;
  final VoidCallback? onOpenLocalDelivery;
  final String localName;

  @override
  State<AdminPricingServicesTab> createState() => _AdminPricingServicesTabState();
}

class _AdminPricingServicesTabState extends State<AdminPricingServicesTab> {
  final km = TextEditingController(text: '5');

  @override
  void dispose() {
    km.dispose();
    super.dispose();
  }

  PricingData get d => widget.data;

  Future<void> _edit(Json row) async {
    if (await showServiceEditor(context, d, row: row, channel: widget.channel, canFares: widget.canFares)) {
      if (mounted) widget.onChanged();
    }
  }

  Future<void> _setState(Json row, String state) async {
    final name = '${row['name']}';
    if (!await adminConfirm(context,
        title: 'Poner «$state»',
        text: '$name en ${d.zoneName}: ${switch (state) {
          'Activo' => 'se puede pedir.',
          'Muy pronto' => 'no se ve en la app ni se puede pedir.',
          _ => 'nadie lo ve.',
        }}',
        action: 'Poner «$state»')) {
      return;
    }
    try {
      await saveServiceState(row, state, channel: widget.channel, zoneId: d.zoneId);
      if (mounted) widget.onChanged();
    } catch (e) {
      if (mounted) showPricingError(context, e);
    }
  }

  /// Base y precio por km, o «—» si ese modo no se usa o no tiene tarifa.
  (String, String) _rate(Json row, String mode) {
    final key = '${row['service_key']}';
    final used = fareKey(d.fares, d.zoneId, key, mode);
    if ((d.steps[used] ?? const []).isNotEmpty) return ('Por tramos', '');
    final rule = effectiveFare(d.fares, d.zoneId, used, mode);
    if (priceMode(row) == (mode == 'offer' ? 'fixed' : 'offer') || rule == null) return ('—', '');
    return (adminMoney(rule['base_fare'], d.currency), '+ ${adminMoney(rule['per_km'], d.currency)} por km');
  }

  String _cost(Json row) {
    final kilometers = numOf(km.text);
    if (kilometers == null) return '—';
    final price = d.price('${row['service_key']}', priceMode(row) == 'offer' ? 'offer' : 'fixed', kilometers);
    return price == null ? '—' : adminMoney(price, d.currency);
  }

  Widget _two((String, String) v) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(v.$1, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: adminUiInk)),
        if (v.$2.isNotEmpty)
          Text(v.$2, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: adminUiMuted)),
      ]);

  Widget _menu(Json row) {
    final state = d.stateOf(row);
    final fixedState = !hasOwnState(row);
    return AdminRowMenu([
      PeopleAction(Icons.edit_outlined, 'Editar', () => _edit(row)),
      if (!fixedState)
        for (final (e, icon) in const [
          ('Activo', Icons.check_rounded),
          ('Muy pronto', Icons.schedule_rounded),
          ('Apagado', Icons.visibility_off_outlined),
        ])
          if (e != state) PeopleAction(icon, 'Poner «$e»', () => _setState(row, e)),
    ]);
  }

  Widget _row(Json row, bool wide, {bool last = false}) {
    final state = d.stateOf(row);
    final vehicle = friendlyVehicle('${row['vehicle_type'] ?? ''}');
    final chip = SvChip(state, serviceStateColors[state]!);
    final cost = Text(_cost(row), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: adminUiBlue));
    final head = InkWell(
      onTap: () => _edit(row),
      child: Row(children: [
        AdminIconTile(icon: serviceIcon(row), size: 38),
        const SizedBox(width: 11),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${row['name']}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: adminUiInk)),
            Text([if (vehicle.isNotEmpty) vehicle, priceModeLabels[priceMode(row)]!.toLowerCase()].join(' · '),
                style: const TextStyle(fontSize: 12, color: adminUiMuted)),
          ]),
        ),
      ]),
    );
    final offer = _rate(row, 'offer'), fixed = _rate(row, 'fixed');
    // El último servicio no lleva línea debajo.
    final line = BoxDecoration(border: last ? null : const Border(bottom: BorderSide(color: Color(0xFFEDF1F6))));
    if (wide) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: line,
        child: Row(children: [
          Expanded(child: head),
          SizedBox(width: 110, child: Align(alignment: Alignment.centerLeft, child: chip)),
          if (widget.canFares) ...[
            SizedBox(width: 132, child: _two(offer)),
            SizedBox(width: 132, child: _two(fixed)),
            SizedBox(width: 120, child: cost),
          ],
          SizedBox(width: 42, child: _menu(row)),
        ]),
      );
    }
    Widget pair(String label, String value, {String extra = '', Color color = adminUiInk}) => Text.rich(TextSpan(children: [
          TextSpan(text: '$label ', style: const TextStyle(color: adminUiMuted, fontWeight: FontWeight.w500, fontSize: 11)),
          TextSpan(text: value, style: TextStyle(color: color, fontWeight: FontWeight.w800)),
          if (extra.isNotEmpty)
            TextSpan(text: ' $extra', style: const TextStyle(color: adminUiMuted, fontWeight: FontWeight.w500, fontSize: 11)),
        ]), style: const TextStyle(fontSize: 12.5));
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: line,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Expanded(child: head), _menu(row)]),
        Padding(
          padding: const EdgeInsets.only(left: 49, top: 6),
          child: Wrap(spacing: 10, runSpacing: 5, crossAxisAlignment: WrapCrossAlignment.center, children: [
            chip,
            if (widget.canFares) ...[
              pair('Ofertas', offer.$1, extra: offer.$2),
              pair('Fijo', fixed.$1, extra: fixed.$2),
              pair('${km.text} km', _cost(row), color: adminUiBlue),
            ],
          ]),
        ),
      ]),
    );
  }

  Widget _link(IconData icon, String title, String subtitle, VoidCallback onTap) => AdminCard(
      children: [AdminRow(icon: icon, title: title, subtitle: subtitle, onTap: onTap, last: true)]);

  @override
  Widget build(BuildContext context) => AdminModulePage(
        onRefresh: () async => widget.onChanged(),
        children: [
          if (widget.channel == 'preview' && widget.canFares)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: SvNote(d.previewNote, svAmber, Icons.info_outline_rounded),
            ),
          if (widget.canFares)
            AdminCard(children: [
              Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 10, runSpacing: 8, children: [
                const Icon(Icons.route_rounded, size: 20, color: adminUiBlue),
                const Text('¿Cuánto cuesta un viaje de', style: TextStyle(fontWeight: FontWeight.w800)),
                SizedBox(
                  width: 92,
                  child: TextField(
                    key: const ValueKey('pricing-km'),
                    controller: km,
                    onChanged: (_) => setState(() {}),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    // Menos relleno: con 12 la etiqueta «Kilómetros» sale cortada.
                    decoration: const InputDecoration(
                        labelText: 'Kilómetros', contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 12.5)),
                  ),
                ),
                const Text('km?', style: TextStyle(fontWeight: FontWeight.w800)),
              ]),
              const SizedBox(height: 6),
              const Text('Sin contar lugares u horarios con precio propio, demanda ni lluvia.',
                  style: TextStyle(fontSize: 12, color: adminUiMuted)),
            ]),
          AdminCard(children: [
            LayoutBuilder(builder: (_, box) {
              final wide = box.maxWidth >= (widget.canFares ? 760 : 420);
              Widget head(String t, double w) => SizedBox(
                  width: w,
                  child: Text(t, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: adminUiMuted)));
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (wide)
                  Row(children: [
                    const Expanded(
                        child: Text('Servicio',
                            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: adminUiMuted))),
                    head('En la app', 110),
                    if (widget.canFares) ...[
                      head('Con ofertas', 132),
                      head('Precio fijo', 132),
                      head('${km.text} km cuestan', 120),
                    ],
                    const SizedBox(width: 42),
                  ]),
                // Los títulos, como en las demás tablas: 6 de margen y 10 de hueco.
                if (wide) const SizedBox(height: 16),
                if (d.shown.isEmpty) const Text('No hay servicios.'),
                for (final (i, row) in d.shown.indexed) _row(row, wide, last: i == d.shown.length - 1),
              ]);
            }),
          ]),
          if (widget.onOpenLocalDelivery != null)
            _link(Icons.delivery_dining_rounded, 'Envío de pedidos de locales', 'Se cambia en ${widget.localName}',
                widget.onOpenLocalDelivery!),
          if (widget.canFares)
            _link(Icons.sell_outlined, 'Tarifas de respaldo',
                'Por servicio o generales: se usan si la ciudad no tiene tarifa propia.', () async {
              await showBackupFares(context, d);
              if (mounted) widget.onChanged();
            }),
        ],
      );
}
