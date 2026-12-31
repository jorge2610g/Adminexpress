import 'package:flutter/material.dart';

import 'admin_module_ui.dart';
import 'admin_people_board.dart';
import 'admin_pricing_model.dart';
import 'admin_pricing_page.dart';
import 'admin_pricing_service_dialog.dart';
import 'admin_pricing_fare_dialog.dart';
import 'admin_services_dialogs.dart' show SvChip;
import 'admin_services_model.dart';
import 'admin_zone_access.dart';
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
    this.access = AdminPricingAccess.full,
  });

  final PricingData data;
  final String channel;
  final bool canFares;
  final VoidCallback onChanged;
  final VoidCallback? onOpenLocalDelivery;
  final String localName;
  final AdminPricingAccess access;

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

  bool get _canOpen => widget.access.editServices || (widget.canFares && widget.access.editFares);

  Future<void> _edit(Json row) async {
    if (!_canOpen) return;
    if (await showServiceEditor(context, d,
        row: row, channel: widget.channel, canFares: widget.canFares, access: widget.access)) {
      if (mounted) widget.onChanged();
    }
  }

  /// Qué pasa en la app al confirmar.
  String _effect(Json row, String state) {
    final key = '${row['service_key']}';
    if (key == 'parcel') {
      return state == 'Activo' ? 'Los clientes podrán pedir envíos.' : 'Los clientes ya no podrán pedir envíos.';
    }
    if (parcelVehicleKeys.contains(key)) {
      final kind = {'parcel_moto': 'en moto', 'parcel_auto': 'en auto', 'parcel_carga': 'de carga'}[key];
      if (state != 'Activo') return 'Los clientes ya no podrán pedir un envío $kind.';
      // Sin ninguno encendido la app ofrecía Moto, y deja de hacerlo al encender otro.
      final moto = d.noVehicleEnabled && key != 'parcel_moto' ? ' Moto deja de salir hasta que la actives.' : '';
      return 'Los clientes podrán pedir un envío $kind.$moto';
    }
    final text = '${row['name']} en ${d.zoneName}: ${switch (state) {
      'Activo' => 'se puede pedir.',
      'Muy pronto' => 'no se ve en la app ni se puede pedir.',
      _ => 'nadie lo ve.',
    }}';
    if (state != 'Activo' || d.landingOrder.contains('ride')) return text;
    // Viajes vuelve al inicio: con él salen las categorías que ya estaban encendidas.
    final others = [
      for (final s in d.rideServices)
        if (s['service_key'] != key && appState(s) == 'Activo') '${s['name']}',
    ];
    return '$text Viajes vuelve a salir en el inicio de la app.'
        '${others.isEmpty ? '' : ' También saldrán: ${others.join(', ')}.'}';
  }

  Future<void> _setState(Json row, String state) async {
    // El último vehículo no se apaga: se avisa sin preguntar.
    final block = state == 'Apagado' && parcelVehicleKeys.contains(row['service_key'])
        ? d.vehicleOffBlock('${row['service_key']}')
        : null;
    if (block != null) return showPricingError(context, block);
    if (!await adminConfirm(context,
        title: 'Poner «$state»',
        text: _effect(row, state),
        action: 'Poner «$state»')) {
      return;
    }
    try {
      await saveServiceState(d, row, state, channel: widget.channel);
      if (mounted) widget.onChanged();
    } catch (e) {
      if (mounted) showPricingError(context, e);
    }
  }

  /// Base y precio por km, o «—» si ese modo no se usa o no tiene tarifa.
  (String, String) _rate(Json row, String mode) {
    final key = '${row['service_key']}';
    final used = fareKey(d.fares, d.zoneId, key, mode);
    if (priceMode(row) == (mode == 'offer' ? 'fixed' : 'offer')) return ('—', '');
    if ((d.steps[used] ?? const []).isNotEmpty) return ('Por tramos', '');
    final rule = effectiveFare(d.fares, d.zoneId, used, mode);
    if (rule == null) return ('—', '');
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
    // Un vehículo encendido con Envíos en «Muy pronto» solo se puede apagar.
    final vehicleOn = parcelVehicleKeys.contains(row['service_key']) && state != 'Apagado';
    if (!_canOpen) return const SizedBox.shrink();
    return AdminRowMenu([
      PeopleAction(Icons.edit_outlined, 'Editar', () => _edit(row)),
      for (final (e, icon) in [
        ('Activo', Icons.check_rounded),
        if (!isParcelRow(row)) ('Muy pronto', Icons.schedule_rounded),
        ('Apagado', Icons.visibility_off_outlined),
      ])
        if (widget.access.editServices && e != state && !(vehicleOn && e == 'Activo')) PeopleAction(icon, 'Poner «$e»', () => _setState(row, e)),
    ]);
  }

  Widget _row(Json row, bool wide, {bool last = false}) {
    final state = d.stateOf(row);
    final vehicle = friendlyVehicle('${row['vehicle_type'] ?? ''}');
    final chip = SvChip(state, serviceStateColors[state]!);
    final cost = Text(_cost(row), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: adminUiBlue));
    final head = InkWell(
      onTap: _canOpen ? () => _edit(row) : null,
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
          // Valen para todas las ciudades: solo el principal.
          if (widget.canFares && !widget.access.operator)
            _link(Icons.sell_outlined, 'Tarifas de respaldo',
                'Por servicio o generales: se usan si la ciudad no tiene tarifa propia.', () async {
              await showBackupFares(context, d);
              if (mounted) widget.onChanged();
            }),
        ],
      );
}
