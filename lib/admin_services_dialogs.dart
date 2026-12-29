import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import 'admin_marketplace_phase2.dart';
import 'admin_service_photos.dart';
import 'admin_service_track.dart';
import 'admin_services_model.dart';
import 'core/admin_map_tiles.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_money.dart';
import 'core/admin_page_visibility.dart';
import 'core/supabase_client.dart';
import 'core/admin_controls.dart';

// Ventanas de «Pedidos y viajes»: la ficha y cada acción. Sin permisos propios: los decide el servidor.

Future<Map<String, dynamic>> serviceDetailOf(String channel, String id) async => Map<String, dynamic>.from(
    await supabase.rpc('admin_service_detail_v1', params: {'p_channel': channel, 'p_id': id}) as Map);

class SvChip extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;
  const SvChip(this.label, this.color, {super.key, this.icon});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(color: color.withValues(alpha: .11), borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 13, color: color), const SizedBox(width: 5)],
          Flexible(
            child: Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w800)),
          ),
        ]),
      );
}

class SvNote extends StatelessWidget {
  final String text;
  final Color color;
  final IconData icon;
  const SvNote(this.text, this.color, this.icon, {super.key});

  /// Fondo y letra exactos de `.nota`, según el color que pide cada pantalla.
  (Color, Color) get _tones => switch (color) {
        svAmber => (const Color(0xFFFFF7E6), const Color(0xFF93370D)),
        svRed => (const Color(0xFFFEE4E2), const Color(0xFF912018)),
        svGreen => (const Color(0xFFE8F8EF), const Color(0xFF0B5D34)),
        svGray => (const Color(0xFFF2F4F7), const Color(0xFF475467)),
        svBlue => (const Color(0xFFEAF2FF), const Color(0xFF1E3A8A)),
        _ => (color.withValues(alpha: .09), color),
      };

  @override
  Widget build(BuildContext context) {
    final (background, ink) = _tones;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(12)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 19, color: ink),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: TextStyle(color: ink, fontSize: 12.5, fontWeight: FontWeight.w600))),
      ]),
    );
  }
}

class _Shell extends StatelessWidget {
  final String title;
  final String subtitle;
  final double width;
  final List<Widget> children;
  final List<Widget> actions;
  final String? error;
  const _Shell({required this.title, this.subtitle = '', this.width = 480, required this.children, required this.actions, this.error});

  @override
  Widget build(BuildContext context) => Dialog(
        insetPadding: EdgeInsets.symmetric(horizontal: MediaQuery.sizeOf(context).width < 600 ? 12 : 28, vertical: 20),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: width),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 8, 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: svInk)),
                    if (subtitle.isNotEmpty) Text(subtitle, style: const TextStyle(fontSize: 12.5, color: svGray)),
                  ]),
                ),
                IconButton(tooltip: 'Cerrar', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
              ]),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
              ),
            ),
            if (error != null)
              Padding(padding: const EdgeInsets.symmetric(horizontal: 18), child: SvNote(error!, svRed, Icons.error_outline_rounded)),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
              child: Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 8, children: actions),
            ),
          ]),
        ),
      );
}

const _dangerStyle = ButtonStyle(
  backgroundColor: WidgetStateProperty<Color?>.fromMap({
    WidgetState.disabled: Color(0xFFF1F5F9),
    WidgetState.any: svRed,
  }),
);

Widget _busyOr(bool busy, String label) => busy
    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
    : Text(label);

/// Abre la acción elegida. Devuelve true si algo cambió.
Future<bool> runServiceAction(BuildContext context, {
  required String channel,
  required ServiceRow row,
  required String action,
  required bool superAdmin,
}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final message = await showDialog<String>(
    context: context,
    builder: (_) => switch (action) {
      'assign' || 'reassign' => _AssignDialog(channel: channel, row: row, reassign: action == 'reassign'),
      'refund' || 'refund_done' || 'refund_no' => _RefundDialog(channel: channel, row: row, action: action),
      _ => _ReasonDialog(channel: channel, row: row, action: action, superAdmin: superAdmin),
    },
  );
  if (message == null) return false;
  messenger?.showSnackBar(SnackBar(content: Text(message)));
  return true;
}

Future<Map<String, dynamic>> _act(String channel, ServiceRow row, String action,
    {String? driver, String? reason, bool exclude = false, String? refund, num? fare}) async {
  final value = await supabase.rpc('admin_service_action_v1', params: {
    'p_channel': channel,
    'p_id': row['id'],
    'p_action': action,
    'p_driver_id': driver,
    'p_reason': reason,
    'p_exclude': exclude,
    'p_refund': refund,
    if (fare != null) 'p_fare': fare,
  });
  return value is Map ? Map<String, dynamic>.from(value) : const {};
}

/// Pide el dinero a Mercado Pago. Se puede repetir: nunca se devuelve dos veces.
Future<String> _sendRefund(String channel, Object? orderId) async {
  try {
    final res = await supabase.functions.invoke('admin-order-refund', body: {'order_id': orderId, 'channel': channel});
    final data = res.data is Map ? res.data as Map : const {};
    if (data['pending'] == true) return 'Mercado Pago está procesando la devolución. Te avisamos si falla.';
    if (data['ok'] == true) return 'Reembolso hecho. El dinero vuelve por Mercado Pago.';
    return 'No se pudo reembolsar: ${svText(data['error'])}. Puedes repetirlo desde la ficha.';
  } catch (_) {
    return 'El reembolso quedó en proceso. Si no cambia en un minuto, repítelo desde la ficha: no se devuelve dos veces.';
  }
}

class _Reasons extends StatelessWidget {
  final List<String> options;
  final String? value;
  final TextEditingController other;
  final ValueChanged<String> onChanged;
  final VoidCallback onTyped;
  const _Reasons({required this.options, required this.value, required this.other, required this.onChanged, required this.onTyped});

  static String text(String? value, TextEditingController other) => value == 'Otro' ? other.text.trim() : value ?? '';

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Motivo', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final o in options)
              ChoiceChip(label: Text(o), selected: value == o, showCheckmark: false, onSelected: (_) => onChanged(o)),
          ]),
          if (value == 'Otro')
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: TextField(
                controller: other,
                maxLength: 200,
                onChanged: (_) => onTyped(),
                decoration: const InputDecoration(labelText: 'Escribe el motivo', helperText: 'Mínimo 5 letras'),
              ),
            ),
        ]),
      );
}

class _AssignDialog extends StatefulWidget {
  final String channel;
  final ServiceRow row;
  final bool reassign;
  const _AssignDialog({required this.channel, required this.row, required this.reassign});

  @override
  State<_AssignDialog> createState() => _AssignDialogState();
}

class _AssignDialogState extends State<_AssignDialog> {
  late Future<List<Map<String, dynamic>>> drivers = _load();
  final other = TextEditingController(), fare = TextEditingController();
  String? driver, name, reason, error;
  bool busy = false;

  /// «Tarifa propuesta por el conductor» sin precio: hay que escribirlo para asignar.
  bool get needsFare => !widget.reassign && serviceNeedsFare(widget.row);
  num get typedFare => parseAdminMoney(fare.text, svText(widget.row['currency'])) ?? 0;

  Future<List<Map<String, dynamic>>> _load() async {
    final value = await supabase.rpc('admin_service_drivers_v1', params: {'p_channel': widget.channel, 'p_id': widget.row['id']});
    return [for (final e in (value as List? ?? const [])) Map<String, dynamic>.from(e as Map)];
  }

  @override
  void dispose() {
    other.dispose();
    fare.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() { busy = true; error = null; });
    try {
      await _act(widget.channel, widget.row, widget.reassign ? 'reassign' : 'assign',
          driver: driver, reason: widget.reassign ? _Reasons.text(reason, other) : null,
          fare: needsFare ? typedFare : null);
      if (!mounted) return;
      final old = svText(widget.row['driver_name']);
      Navigator.pop(context, widget.reassign && old.isNotEmpty
          ? '$name recibió el servicio. $old quedó libre.'
          : '$name recibió el servicio.');
    } catch (e) {
      if (mounted) setState(() { busy = false; error = actionError(e, serviceNoun(widget.row)); drivers = _load(); driver = null; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.row, old = svText(p['driver_name']);
    final ok = driver != null && (!needsFare || typedFare > 0) &&
        (!widget.reassign || _Reasons.text(reason, other).length >= 5);
    return _Shell(
      title: widget.reassign ? 'Reasignar ${serviceWho(p)}' : 'Asignar a mano',
      subtitle: '${serviceKindOf(p).name} #${p['ref']} · ${serviceFrom(p)} → ${serviceTo(p)}',
      width: 560,
      error: error,
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: ok && !busy ? _send : null, child: _busyOr(busy, widget.reassign ? 'Reasignar' : 'Asignar')),
      ],
      children: [
        if (widget.reassign && p['state'] == 'curso')
          SvNote('$old ya retiró el paquete. Debe entregárselo al nuevo repartidor. Los dos reciben el aviso con el teléfono del otro.',
              svAmber, Icons.warning_amber_rounded)
        else if (widget.reassign)
          SvNote('$old queda libre y puede recibir otros servicios.', svBlue, Icons.info_outline_rounded),
        if (needsFare) ...[
          const SvNote('Este viaje todavía no tiene precio: escribe la tarifa.', svBlue, Icons.info_outline_rounded),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('assign-fare'),
            controller: fare,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(labelText: 'Tarifa final', suffixText: svText(p['currency'])),
          ),
        ],
        const SizedBox(height: 6),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: drivers,
          builder: (context, snap) {
            if (snap.hasError) return SvNote(friendlyError(snap.error), svRed, Icons.error_outline_rounded);
            if (!snap.hasData) {
              return const Padding(padding: EdgeInsets.all(26), child: Center(child: CircularProgressIndicator()));
            }
            if (snap.data!.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(24),
                child: Text('No hay ${serviceWho(p) == 'conductor' ? 'conductores' : 'repartidores'} conectados que puedan tomar este servicio.',
                    textAlign: TextAlign.center, style: const TextStyle(color: svGray)),
              );
            }
            return Column(children: [
              for (final d in snap.data!)
                _DriverRow(
                  driver: d,
                  selected: driver == d['id'],
                  onTap: d['busy'] == true ? null : () => setState(() { driver = svText(d['id']); name = svText(d['name']); }),
                ),
            ]);
          },
        ),
        if (widget.reassign)
          _Reasons(
            options: const ['No avanza', 'Problema con el vehículo', 'No responde', 'Otro'],
            value: reason,
            other: other,
            onChanged: (v) => setState(() => reason = v),
            onTyped: () => setState(() {}),
          ),
      ],
    );
  }
}

class _DriverRow extends StatelessWidget {
  final Map<String, dynamic> driver;
  final bool selected;
  final VoidCallback? onTap;
  const _DriverRow({required this.driver, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final rating = driver['rating'] is num ? ' · ★ ${(driver['rating'] as num).toStringAsFixed(1).replaceAll('.', ',')}' : '';
    final km = driver['distance_km'];
    final distance = km is! num ? 'Sin ubicación' : km < 1 ? '${(km * 1000).round()} m' : '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
    return Opacity(
      opacity: onTap == null ? .55 : 1,
      child: Material(
        color: selected ? const Color(0xFFEAF2FF) : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            child: Row(children: [
              Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                  size: 20, color: selected ? svBlue : const Color(0xFF98A2B3)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${svText(driver['name'])}$rating', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                  if (svText(driver['vehicle']).isNotEmpty)
                    Text(svText(driver['vehicle']), style: const TextStyle(color: svGray, fontSize: 12)),
                ]),
              ),
              const SizedBox(width: 8),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(distance, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
                Text(driver['busy'] == true ? 'Ocupado' : 'Libre', style: const TextStyle(color: svGray, fontSize: 12)),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Aceptar, listo, iniciar o retirar, completar, liberar y cancelar: todas piden un motivo.
class _ReasonDialog extends StatefulWidget {
  final String channel;
  final ServiceRow row;
  final String action;
  final bool superAdmin;
  const _ReasonDialog({required this.channel, required this.row, required this.action, required this.superAdmin});

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final other = TextEditingController();
  String? reason, refund, error;
  bool exclude = true, busy = false;

  ServiceRow get p => widget.row;
  bool get cancel => widget.action == 'cancel';
  bool get release => widget.action == 'release';
  bool get asksRefund => cancel && widget.superAdmin && serviceHasMerchant(p) && servicePaidOnline(p);
  String get driver => svText(p['driver_name']);

  @override
  void dispose() {
    other.dispose();
    super.dispose();
  }

  (String, String) get _text {
    final ride = serviceIsRide(p);
    return switch (widget.action) {
      'accept' => ('Aceptar por el local', 'El pedido pasa a preparación. Avísale al local: puede que no lo haya visto.'),
      'ready' => ('Listo · buscar repartidor', 'El sistema busca repartidor de inmediato.'),
      'start' => ride
          ? ('Iniciar viaje', 'Se inicia el viaje${serviceIsAgreed(p) ? '' : ' sin el PIN de abordaje'}. Úsalo solo si el conductor y el pasajero ya están juntos.')
          : ('Marcar retirado', 'Se marca sin el código de retiro. Úsalo solo si $driver ya tiene ${serviceHasMerchant(p) ? 'el pedido' : 'el paquete'}.'),
      'complete' => ride
          ? ('Completar viaje', 'El viaje se marca como completado.${serviceIsAgreed(p) ? '' : ' Si el pago es en efectivo o QR, queda como pagado.'}')
          : ('Marcar entregado', 'Se marca sin el código de entrega. Úsalo solo si el cliente ya lo recibió. Si paga en efectivo, queda como pagado.'),
      'release' => ('Liberar ${ride ? 'el viaje' : 'el ${serviceNoun(p)}'}',
          '$driver deja este servicio y se busca otro ${serviceWho(p)} de inmediato. El ${serviceNoun(p)} no se cancela.'),
      _ => ('Cancelar ${serviceNoun(p)}', ''),
    };
  }

  Future<void> _send() async {
    setState(() { busy = true; error = null; });
    try {
      final result = await _act(widget.channel, p, widget.action,
          reason: cancel || release ? _Reasons.text(reason, other) : other.text.trim(),
          exclude: release && exclude, refund: asksRefund ? refund : null);
      var message = release
          ? '$driver quedó libre. Buscando otro ${serviceWho(p)}.'
          : cancel ? 'Cancelado. Se avisó a todos.' : '${_text.$1}: hecho.';
      if (cancel && result['refund'] == 'processing') message = 'Cancelado. ${await _sendRefund(widget.channel, p['id'])}';
      if (cancel && result['refund'] == 'manual') message = 'Cancelado. Queda anotado que hay que devolver el dinero a mano.';
      if (cancel && result['refund'] == 'pending') message = 'Cancelado. El administrador principal decide el reembolso.';
      if (mounted) Navigator.pop(context, message);
    } catch (e) {
      if (mounted) setState(() { busy = false; error = actionError(e, serviceNoun(p)); });
    }
  }

  @override
  Widget build(BuildContext context) {
    final (title, text) = _text;
    final chosen = cancel || release ? _Reasons.text(reason, other) : other.text.trim();
    final blocked = widget.action == 'accept' && p['payment_method'] != 'cash' && p['payment_status'] != 'paid';
    final ok = !blocked && chosen.length >= 5 && (!asksRefund || refund != null);
    final money = serviceMoney(p), order = serviceHasMerchant(p), paid = servicePaidOnline(p);
    final paidShop = p['cash_to_merchant'];
    return _Shell(
      title: title,
      subtitle: cancel ? '#${p['ref']} · ${svText(p['customer_name'])} · $money' : '${serviceKindOf(p).name} #${p['ref']}',
      width: cancel ? 540 : release ? 500 : 460,
      error: error,
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(cancel ? 'Volver' : 'Cancelar')),
        FilledButton(
          style: cancel ? _dangerStyle : null,
          onPressed: ok && !busy ? _send : null,
          child: _busyOr(busy, cancel ? title : release ? 'Liberar y buscar otro' : 'Confirmar'),
        ),
      ],
      children: [
        if (text.isNotEmpty) Text(text, style: const TextStyle(fontSize: 13.5, height: 1.4)),
        if (blocked) const SvNote('Primero hay que aprobar el pago.', svRed, Icons.error_outline_rounded),
        if (release) ...[
          SvNote('${serviceIsRide(p) ? 'El pasajero' : 'El cliente'} ve «Buscando otro ${serviceWho(p)}» ${serviceIsAgreed(p) ? '' : ' y conserva su precio y su pago'}.',
              svBlue, Icons.visibility_outlined),
          CheckboxListTile(
            checkboxScaleFactor: 20 / 18,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text('No volver a ofrecérselo a $driver', style: const TextStyle(fontSize: 13.5)),
            value: exclude,
            onChanged: (v) => setState(() => exclude = v ?? true),
          ),
        ],
        if (cancel || release)
          _Reasons(
            options: release
                ? ['El ${serviceWho(p)} lo pidió', 'No avanza', 'No responde', 'Otro']
                : order
                    ? const ['El cliente lo pidió', 'El local no puede atender', 'Sin repartidor', 'Otro']
                    : ['El cliente lo pidió', 'Sin ${serviceWho(p)}', 'Dirección equivocada', 'Otro'],
            value: reason,
            other: other,
            onChanged: (v) => setState(() => reason = v),
            onTyped: () => setState(() {}),
          )
        else
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: TextField(
              controller: other,
              maxLength: 200,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Motivo (obligatorio)', hintText: 'Ej.: el local lo pidió por teléfono'),
            ),
          ),
        if (asksRefund) ...[
          const SizedBox(height: 14),
          const Text('¿Reembolsar al cliente?', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
          for (final (key, label, help) in [
            ('yes', 'Sí, devolver $money', p['payment_method'] == 'mercado_pago'
                ? 'Vuelve al medio con que pagó en Mercado Pago.'
                : 'Pagó con ${servicePay(p)}: se devuelve a mano y queda anotado.'),
            ('no', 'No reembolsar', 'El cliente verá que no hubo reembolso y podrá escribir al local o a Soporte.'),
          ])
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: Icon(refund == key ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                  color: refund == key ? svBlue : const Color(0xFF98A2B3)),
              title: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
              subtitle: Text(help, style: const TextStyle(fontSize: 12, color: svGray)),
              onTap: () => setState(() => refund = key),
            ),
        ] else if (cancel && order && paid)
          const SvNote('El reembolso lo decide el administrador principal. Le llega un aviso en cuanto canceles.', svAmber, Icons.payments_outlined)
        else if (cancel && !serviceIsAgreed(p) && p['payment_method'] == 'wallet')
          const SvNote('El saldo reservado vuelve a estar disponible en la billetera.', svGreen, Icons.account_balance_wallet_outlined)
        else if (cancel && !serviceIsAgreed(p) && p['payment_method'] == 'cash')
          const SvNote('Paga en efectivo: no hay nada que devolver.', svGray, Icons.payments_outlined),
        if (cancel && p['state'] == 'curso' && paidShop is num && paidShop > 0)
          SvNote('$driver ya pagó ${serviceMoney(p, paidShop)} al local. El local le devuelve ese dinero: queda anotado y los dos reciben el aviso.',
              svRed, Icons.warning_amber_rounded),
        if (cancel)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              'Reciben aviso: ${[p['customer_name'], p['merchant_name'], p['driver_name']].map(svText).where((e) => e.isNotEmpty).join(', ')}.',
              style: const TextStyle(fontSize: 12.5, color: svGray),
            ),
          ),
      ],
    );
  }
}

class _RefundDialog extends StatefulWidget {
  final String channel;
  final ServiceRow row;
  final String action;
  const _RefundDialog({required this.channel, required this.row, required this.action});

  @override
  State<_RefundDialog> createState() => _RefundDialogState();
}

class _RefundDialogState extends State<_RefundDialog> {
  bool busy = false;
  String? error;

  Future<void> _send() async {
    setState(() { busy = true; error = null; });
    try {
      final value = await supabase.rpc('admin_order_refund_v1', params: {
        'p_channel': widget.channel,
        'p_order_id': widget.row['id'],
        'p_step': switch (widget.action) { 'refund_done' => 'done', 'refund_no' => 'no', _ => 'yes' },
      });
      final status = value is Map ? value['status'] : null;
      final message = switch (status) {
        'processing' => await _sendRefund(widget.channel, widget.row['id']),
        'manual' => 'Queda anotado que hay que devolver el dinero a mano.',
        'none' => 'Quedó sin reembolso. Puedes cambiarlo desde la ficha.',
        _ => 'Quedó como devuelto. El cliente recibió el aviso.',
      };
      if (mounted) Navigator.pop(context, message);
    } catch (e) {
      if (mounted) setState(() { busy = false; error = friendlyError(e); });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.row, money = serviceMoney(p), mp = p['payment_method'] == 'mercado_pago';
    final (title, text, button) = switch (widget.action) {
      'refund_done' => ('Ya se devolvió', 'Confirma que el cliente ya recibió $money. Le llega el aviso.', 'Confirmar'),
      'refund_no' => ('No reembolsar', 'El cliente no recibe $money. Puedes cambiarlo después desde esta ficha.', 'No reembolsar'),
      _ => ('Reembolsar ahora', mp
          ? 'Se devuelven $money por Mercado Pago, desde la cuenta de ${svText(p['merchant_name'])}.'
          : 'Pagó con ${servicePay(p)}: los $money se devuelven a mano. Cuando estén devueltos, márcalo aquí.', 'Reembolsar $money'),
    };
    return _Shell(
      title: title,
      subtitle: '${serviceKindOf(p).name} #${p['ref']} · ${svText(p['customer_name'])}',
      width: 460,
      error: error,
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: busy ? null : _send, child: _busyOr(busy, button)),
      ],
      children: [
        Text(text, style: const TextStyle(fontSize: 13.5, height: 1.4)),
        if (widget.action == 'refund' && p['refund'] == 'failed')
          SvNote('El intento anterior falló: ${svText((p['refund_info'] as Map?)?['error']).isEmpty ? 'Mercado Pago no pudo devolver el dinero' : svText((p['refund_info'] as Map)['error'])}. '
              'Si falta saldo, pídele al local que cargue su cuenta antes de repetir.', svAmber, Icons.warning_amber_rounded),
        if (widget.action == 'refund')
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text('Nunca se devuelve dos veces el mismo pago.', style: TextStyle(fontSize: 12.5, color: svGray)),
          ),
      ],
    );
  }
}

/// Chat de Soporte con el cliente o el conductor, o el chat del pedido con el local.
/// Conversación de soporte con una persona, la misma de «Soporte».
Future<void> showPersonSupportChat(BuildContext context, {required String channel, required String userId, required String name}) => showDialog<void>(
      context: context,
      builder: (_) => _ChatDialog(channel: channel, row: const {}, name: name, userId: userId),
    );

class _ChatDialog extends StatefulWidget {
  final String channel;
  final ServiceRow row;
  final String name;
  final String? userId;
  const _ChatDialog({required this.channel, required this.row, required this.name, this.userId});

  @override
  State<_ChatDialog> createState() => _ChatDialogState();
}

class _ChatDialogState extends State<_ChatDialog> {
  final body = TextEditingController();
  final scroll = ScrollController();
  List<Map<String, dynamic>>? messages;
  String? error;
  bool busy = false;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    _load();
    timer = Timer.periodic(const Duration(seconds: 8), (_) => _load());
  }

  @override
  void dispose() {
    timer?.cancel();
    body.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final value = widget.userId == null
          ? await supabase.rpc('admin_order_chat_v1', params: {'p_channel': widget.channel, 'p_order_id': widget.row['id'], 'p_body': null})
          : await supabase.rpc('admin_support_messages_v2', params: {'p_channel': widget.channel, 'p_user_id': widget.userId});
      if (!mounted) return;
      final next = [for (final e in (value as List? ?? const [])) Map<String, dynamic>.from(e as Map)];
      final grew = next.length != messages?.length;
      setState(() { messages = next; error = null; });
      if (grew) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent);
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = friendlyError(e));
    }
  }

  Future<void> _send() async {
    final text = body.text.trim();
    if (text.isEmpty) return;
    setState(() => busy = true);
    try {
      widget.userId == null
          ? await supabase.rpc('admin_order_chat_v1', params: {'p_channel': widget.channel, 'p_order_id': widget.row['id'], 'p_body': text})
          : await supabase.rpc('admin_support_reply_v2', params: {'p_channel': widget.channel, 'p_user_id': widget.userId, 'p_body': text});
      body.clear();
      await _load();
    } catch (e) {
      if (mounted) setState(() => error = friendlyError(e));
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => _Shell(
        title: 'Chat con ${widget.name}',
        subtitle: widget.row.isEmpty ? 'Soporte de Express' : '${serviceKindOf(widget.row).name} #${widget.row['ref']}',
        width: 460,
        error: error,
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar')),
          FilledButton.icon(
            onPressed: busy || body.text.trim().isEmpty ? null : _send,
            icon: const Icon(Icons.send_rounded, size: 17),
            label: const Text('Enviar'),
          ),
        ],
        children: [
          SizedBox(
            height: 260,
            child: messages == null
                ? Center(child: error == null ? const CircularProgressIndicator() : null)
                : messages!.isEmpty
                    ? const Center(child: Text('Todavía no hay mensajes.', style: TextStyle(color: svGray)))
                    : ListView(controller: scroll, children: [for (final m in messages!) _bubble(m)]),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: body,
            minLines: 1,
            maxLines: 3,
            maxLength: 1000,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Mensaje', counterText: ''),
          ),
        ],
      );

  Widget _bubble(Map<String, dynamic> m) {
    final role = svText(m['role'] ?? m['sender_role']), mine = role == 'admin';
    final who = switch (role) { 'admin' => 'Express', 'merchant' => 'Local', 'driver' => 'Repartidor', _ => 'Cliente' };
    final at = serviceDate(m['created_at']);
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.only(bottom: 8, left: mine ? 44 : 0, right: mine ? 0 : 44),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(color: mine ? const Color(0xFFEAF2FF) : const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(svText(m['body']).isEmpty ? 'Foto' : svText(m['body']), style: const TextStyle(fontSize: 13.5)),
          Text([if (widget.userId == null) who, if (at != null) serviceClock(at)].join(' · '),
              style: const TextStyle(fontSize: 11, color: svGray)),
        ]),
      ),
    );
  }
}

Future<void> showServiceDialog(BuildContext context, {
  required String channel,
  required String id,
  required bool superAdmin,
  VoidCallback? onChanged,
}) =>
    showDialog<void>(
      context: context,
      builder: (_) => ServiceDialog(channel: channel, id: id, superAdmin: superAdmin, onChanged: onChanged),
    );

/// Ficha del servicio, igual para viaje, envío, restaurante y súper.
class ServiceDialog extends StatefulWidget {
  final String channel;
  final String id;
  final bool superAdmin;
  final VoidCallback? onChanged;
  const ServiceDialog({super.key, required this.channel, required this.id, required this.superAdmin, this.onChanged});

  @override
  State<ServiceDialog> createState() => _ServiceDialogState();
}

class _ServiceDialogState extends State<ServiceDialog> {
  Map<String, dynamic>? row;
  Map<String, dynamic>? pin;
  Map<String, dynamic>? photos;
  Object? error;
  String? reviewError;
  bool pinFailed = false;
  bool reviewing = false;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    _load();
    timer = Timer.periodic(const Duration(seconds: 12), (_) {
      if (adminPageIsVisible() && (ModalRoute.of(context)?.isCurrent ?? false)) _load();
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final value = await serviceDetailOf(widget.channel, widget.id);
      if (mounted) setState(() { row = value; error = null; });
      await Future.wait([_loadPin(value), _loadPhotos(value)]);
    } catch (e) {
      if (mounted) setState(() => error = e);
    }
  }

  /// PIN del cliente, por si se queda sin internet. El servidor decide quién lo ve y hasta cuándo.
  Future<void> _loadPin(ServiceRow p) async {
    Map<String, dynamic>? value;
    var failed = false;
    if (serviceMayHavePin(p)) {
      try {
        final raw = await supabase.rpc('admin_service_pin_v1', params: {'p_channel': widget.channel, 'p_id': p['id']});
        if (raw is Map) value = Map<String, dynamic>.from(raw);
      } catch (_) {
        value = pin;
        failed = pin == null;
      }
    }
    if (mounted) setState(() { pin = value; pinFailed = failed; });
  }

  /// Fotos del envío o del pedido. Si la función no existe o falla, la ficha sigue igual sin la sección
  /// (o con lo último que se leyó).
  Future<void> _loadPhotos(ServiceRow p) async {
    if (!serviceMayHavePhotos(p)) return;
    try {
      final raw = serviceHasMerchant(p)
          ? await supabase.rpc('admin_order_photos_v1',
              params: {'p_channel': widget.channel, 'p_order_id': p['id']})
          : await supabase.rpc('admin_shipment_photos_v1',
              params: {'p_channel': widget.channel, 'p_ride_request_id': p['id']});
      if (mounted) setState(() => photos = raw is Map ? Map<String, dynamic>.from(raw) : null);
    } catch (_) {}
  }

  Future<void> _run(String action) async {
    final changed = await runServiceAction(context,
        channel: widget.channel, row: row!, action: action, superAdmin: widget.superAdmin);
    if (!changed) return;
    widget.onChanged?.call();
    await _load();
  }

  Future<void> _review(bool approve) async {
    setState(() { reviewing = true; reviewError = null; });
    try {
      await supabase.rpc('admin_order_receipt_v1', params: {
        'p_channel': widget.channel,
        'p_order_id': row!['id'],
        'p_approve': approve,
      });
      widget.onChanged?.call();
      await _load();
    } catch (e) {
      reviewError = friendlyError(e);
    }
    if (mounted) setState(() => reviewing = false);
  }

  Future<void> _receipt() async {
    try {
      final raw = svText(row!['receipt_url']);
      final url = raw.startsWith('http') ? raw : await supabase.storage.from('marketplace-order-chat').createSignedUrl(raw, 600);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => _Shell(
          title: 'Comprobante',
          subtitle: '#${row!['ref']} · ${serviceMoney(row!)}',
          width: 560,
          actions: [
            TextButton(onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication), child: const Text('Abrir aparte')),
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar')),
          ],
          children: [
            Image.network(url, errorBuilder: (_, __, ___) => const Padding(
                padding: EdgeInsets.all(24), child: Text('No se pudo mostrar la imagen. Usa «Abrir aparte».', textAlign: TextAlign.center))),
          ],
        ),
      );
    } catch (e) {
      if (mounted) setState(() => reviewError = friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = row;
    final close = [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar'))];
    if (p == null) {
      return _Shell(title: 'Ficha', width: 960, actions: close, children: [
        SizedBox(
          height: 220,
          child: Center(
            child: error == null
                ? const CircularProgressIndicator()
                : Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(friendlyError(error), textAlign: TextAlign.center),
                    TextButton(onPressed: () { setState(() => error = null); _load(); }, child: const Text('Reintentar')),
                  ]),
          ),
        ),
      ]);
    }
    final kind = serviceKindOf(p), refund = serviceRefund(p), buttons = serviceButtons(p);
    final (label, color) = serviceState(p);
    final undecided = serviceCan(p, 'refund') && p['refund'] == 'pending';
    return _Shell(
      title: '${kind.name} #${p['ref']}',
      subtitle: [label, serviceWhen(p)].where((e) => e.isNotEmpty).join(' · '),
      width: 960,
      actions: close,
      error: error == null ? null : 'No se pudo actualizar. Lo que ves puede haber cambiado.',
      children: [
        Wrap(spacing: 6, runSpacing: 6, children: [
          SvChip(kind.name, kind.color, icon: kind.icon),
          SvChip(label, color),
          if (!serviceIsAgreed(p)) SvChip('${servicePay(p)} · ${servicePayStatus(p)}', svGray),
          if (refund != null) SvChip(refund.$1, refund.$2),
        ]),
        _Steps(row: p),
        if (p['state'] == 'canc')
          SvNote(_cancelText(p), p['refund'] == 'refunded' ? svGreen : svRed, Icons.cancel_outlined)
        else if (svText(p['alert']).isNotEmpty)
          SvNote(svText(p['alert']), svAmber, Icons.warning_amber_rounded),
        if (buttons.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFE2E8F0))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final b in buttons)
                  b.primary
                      ? FilledButton.icon(onPressed: () => _run(b.action), icon: Icon(b.icon, size: 18), label: Text(b.label))
                      : OutlinedButton.icon(
                          style: b.danger ? OutlinedButton.styleFrom(foregroundColor: svRed, side: const BorderSide(color: Color(0xFFFDA29B))) : null,
                          onPressed: () => _run(b.action), icon: Icon(b.icon, size: 18), label: Text(b.label)),
                if (undecided) OutlinedButton(onPressed: () => _run('refund_no'), child: const Text('No reembolsar')),
              ]),
              const SizedBox(height: 8),
              const Text('Cada acción queda en el historial con tu nombre.', style: TextStyle(fontSize: 12, color: svGray)),
            ]),
          ),
        const SizedBox(height: 12),
        if (pin != null) ServicePinCard(row: p, pin: pin!),
        if (pinFailed)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: SvNote('No se pudo cargar el PIN del cliente. Se vuelve a intentar solo.', svRed, Icons.error_outline_rounded),
          ),
        LayoutBuilder(builder: (context, box) {
          final left = [
            if (const {'busca', 'asig', 'curso'}.contains(p['state'])) _ServiceMap(key: ValueKey('map-${p['id']}-${p['state']}'), row: p),
            if (const {'fin', 'canc'}.contains(p['state']))
              _section('Mapa del ${serviceNoun(p)}', Icons.map_rounded, [
                ServiceTrackCard(key: ValueKey('track-${p['id']}'), row: p, channel: widget.channel, onExpand: (child) => showDialog<void>(
                  context: context,
                  builder: (context) => _Shell(
                    title: 'Mapa del ${serviceNoun(p)}',
                    subtitle: '${kind.name} #${p['ref']} · ${serviceDetailOrigin(p)} → ${serviceTo(p)}',
                    width: 1040,
                    actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar'))],
                    children: [child],
                  ),
                )),
              ]),
            _route(p),
            if (photos != null)
              _section(serviceHasMerchant(p) ? 'Fotos del pedido' : 'Fotos del envío', Icons.photo_camera_outlined,
                  [ServicePhotos(row: p, photos: photos!)]),
            if (p['items'] is List && (p['items'] as List).isNotEmpty) _items(p),
          ];
          final right = [_people(p), _payment(p)];
          Widget column(List<Widget> xs) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: xs);
          if (box.maxWidth < 700) return column([...left, ...right]);
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: column(left)), const SizedBox(width: 12), Expanded(child: column(right)),
          ]);
        }),
        _history(p),
      ],
    );
  }

  String _cancelText(ServiceRow p) {
    final by = serviceCancelledBy(p), why = svText(p['reason']), money = serviceMoney(p);
    final info = p['refund_info'] is Map ? svText((p['refund_info'] as Map)['error']) : '';
    return [
      if (by.isNotEmpty) 'Canceló $by.',
      'Motivo: ${why.isEmpty ? '—' : why}.',
      switch (p['refund']) {
        'none' => 'Se eligió no reembolsar.',
        'failed' => 'Mercado Pago no pudo devolver el dinero${info.isEmpty ? '' : ': $info'}.',
        'refunded' => 'Se devolvieron $money.',
        'manual' => 'Hay que devolver $money a mano.',
        'processing' => 'El reembolso está en proceso.',
        'pending' => 'Falta decidir si se devuelven $money.',
        _ => '',
      },
    ].where((e) => e.isNotEmpty).join(' ');
  }

  Widget _section(String title, IconData icon, List<Widget> children) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFE2E8F0))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(icon, size: 18, color: svBlue),
            const SizedBox(width: 8),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
          ]),
          const SizedBox(height: 10),
          ...children,
        ]),
      );

  Widget _grid(List<(String, String)> cells) => LayoutBuilder(
        builder: (context, box) => Wrap(spacing: 12, runSpacing: 10, children: [
          for (final (label, value) in cells)
            SizedBox(
              width: (box.maxWidth - 12) / 2,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: const TextStyle(fontSize: 12, color: svGray)),
                Text(value.isEmpty ? '—' : value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              ]),
            ),
        ]),
      );

  Widget _route(ServiceRow p) => _section('Recorrido', Icons.route_rounded, [
        _grid([
          (serviceHasMerchant(p) ? 'Retiro en ${svText(p['merchant_name'])}' : 'Origen', serviceDetailOrigin(p)),
          ('Destino', serviceTo(p)),
          if (svText(p['detail']).isNotEmpty) (serviceIsRide(p) ? 'Categoría' : 'Paquete', serviceDetail(p)),
          if (svText(p['recipient']).isNotEmpty)
            ('Recibe', [p['recipient'], p['recipient_phone']].map(svText).where((e) => e.isNotEmpty).join(' · ')),
          if (p['state'] == 'prog') ('Programado', serviceWhen(p)),
        ]),
      ]);

  Widget _items(ServiceRow p) => _section('Productos', Icons.receipt_long_outlined, [
        for (final raw in p['items'] as List)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Text('${svText(raw['quantity'])} × ${svText(raw['name'])}${svText(raw['note']).isEmpty ? '' : '\n${svText(raw['note'])}'}',
                    style: const TextStyle(fontSize: 13)),
              ),
              const SizedBox(width: 10),
              Text(serviceMoney(p, raw['total']), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
            ]),
          ),
      ]);

  Widget _contact(ServiceRow p, String role, Object? name, Object? phone, {Object? userId, bool chat = true}) {
    final n = svText(name).isEmpty ? role : svText(name), tel = svText(phone), digits = tel.replaceAll(RegExp(r'\D'), '');
    void open(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        CircleAvatar(radius: 17, backgroundColor: const Color(0xFFEAF2FF),
            child: Text(n.characters.first.toUpperCase(), style: const TextStyle(color: svBlue, fontWeight: FontWeight.w800, fontSize: 13))),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(role, style: const TextStyle(fontSize: 12, color: svGray)),
            Text(n, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
            if (tel.isNotEmpty) Text(tel, style: const TextStyle(fontSize: 12.5, color: svGray)),
          ]),
        ),
        if (digits.isNotEmpty) ...[
          _icon('Llamar a $n', Icons.call_outlined, svBlue, () => open('tel:${tel.startsWith('+') ? '+' : ''}$digits')),
          _icon('WhatsApp a $n', Icons.chat_outlined, svGreen, () => open('https://wa.me/$digits')),
        ],
        if (chat && widget.superAdmin)
          _icon('Chat con $n', Icons.chat_bubble_outline_rounded, svBlue, () => showDialog<void>(
                context: context,
                builder: (_) => _ChatDialog(channel: widget.channel, row: p, name: n, userId: userId == null ? null : svText(userId)),
              )),
      ]),
    );
  }

  Widget _icon(String tip, IconData icon, Color color, VoidCallback onTap) => IconButton(
      tooltip: tip, visualDensity: VisualDensity.compact, constraints: const BoxConstraints(minWidth: 36, minHeight: 40),
      padding: EdgeInsets.zero, onPressed: onTap, icon: Icon(icon, size: 20, color: color));

  Widget _people(ServiceRow p) {
    final merchant = p['merchant'] is Map ? p['merchant'] as Map : const {};
    final driver = p['driver'] is Map ? p['driver'] as Map : const {};
    final vehicle = svText(driver['vehicle']);
    const line = Divider(height: 1, color: Color(0xFFEDF1F6));
    return _section('Personas', Icons.people_alt_rounded, [
      line,
      _contact(p, serviceIsRide(p) ? 'Pasajero' : 'Cliente', p['customer_name'], p['customer_phone'],
          userId: p['customer_id'], chat: p['customer_id'] != null),
      line,
      if (serviceHasMerchant(p)) ...[_contact(p, 'Local', merchant['name'] ?? p['merchant_name'], merchant['phone']), line],
      if (p['driver_id'] != null)
        _contact(p, vehicle.isEmpty ? serviceWhoTitle(p) : '${serviceWhoTitle(p)} · $vehicle', p['driver_name'], p['driver_phone'], userId: p['driver_id'])
      else
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            const CircleAvatar(radius: 17, backgroundColor: Color(0xFFEAF2FF), child: Icon(Icons.person_search_rounded, size: 18, color: svBlue)),
            const SizedBox(width: 10),
            Expanded(child: Text('Sin ${serviceWho(p)}${p['state'] == 'canc' || p['state'] == 'fin' ? '' : ' todavía'}',
                style: const TextStyle(color: svGray, fontSize: 13))),
          ]),
        ),
    ]);
  }

  Widget _payment(ServiceRow p) {
    final total = p['total'] is num ? p['total'] as num : 0, fee = p['delivery_fee'] is num ? p['delivery_fee'] as num : 0;
    final cash = p['cash_to_merchant'] is num ? p['cash_to_merchant'] as num : 0;
    final review = p['payment_status'] == 'under_review' && p['payment_method'] == 'transfer';
    return _section('Pago', Icons.payments_rounded, [
      _grid(serviceHasMerchant(p)
          ? [
              ('Productos', serviceMoney(p, total - fee)),
              ('Envío', serviceMoney(p, fee)),
              ('Total del cliente', serviceMoney(p)),
              ('Forma de pago', servicePay(p)),
              ('Estado del pago', servicePayStatus(p)),
              if (cash > 0) ...[
                ('El repartidor paga al local', serviceMoney(p, cash)),
                ('El repartidor cobra al cliente', serviceMoney(p)),
              ] else if (p['payment_method'] != 'cash' && p['driver_payout'] is num)
                (p['payment_method'] == 'global_qr' ? 'Express paga al repartidor' : 'El local paga al repartidor', serviceMoney(p, p['driver_payout'])),
            ]
          : [
              ('Precio', serviceMoney(p)),
              if (!serviceIsAgreed(p)) ...[('Forma de pago', servicePay(p)), ('Estado del pago', servicePayStatus(p))],
            ]),
      if (review)
        const SvNote('El cliente subió un comprobante. El local puede aprobarlo o lo apruebas tú.', svAmber, Icons.receipt_long_outlined),
      if (reviewError != null) SvNote(reviewError!, svRed, Icons.error_outline_rounded),
      if (svText(p['receipt_url']).isNotEmpty && widget.superAdmin)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton.icon(onPressed: _receipt, icon: const Icon(Icons.visibility_outlined, size: 18), label: const Text('Ver comprobante')),
            if (review) ...[
              OutlinedButton.icon(onPressed: reviewing ? null : () => _review(false), icon: const Icon(Icons.close_rounded, size: 18), label: const Text('Rechazar')),
              FilledButton.icon(onPressed: reviewing ? null : () => _review(true), icon: const Icon(Icons.check_rounded, size: 18), label: const Text('Aprobar')),
            ],
          ]),
        ),
      if (serviceHasMerchant(p) && widget.superAdmin)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => AdminMarketplacePhase2Page(ordersOnly: true, channel: widget.channel, zoneId: svText(p['zone_id']), openOrderId: svText(p['id'])),
            )),
            icon: const Icon(Icons.account_balance_wallet_outlined, size: 18),
            label: const Text('Comisiones y liquidación'),
          ),
        ),
    ]);
  }

  Widget _history(ServiceRow p) => _section('Historial', Icons.history_rounded, [
        for (final h in (p['log'] as List? ?? const []))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Padding(padding: EdgeInsets.only(top: 5), child: CircleAvatar(radius: 4, backgroundColor: svBlue)),
              const SizedBox(width: 10),
              SizedBox(width: 78, child: Text(serviceDate(h['at']) == null ? '' : serviceClock(serviceDate(h['at'])!),
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800))),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(svText(h['text']), style: const TextStyle(fontSize: 13)),
                  Text(svText(h['who']).isEmpty ? 'Sistema' : svText(h['who']), style: const TextStyle(fontSize: 12, color: svGray)),
                ]),
              ),
            ]),
          ),
      ]);
}

/// PIN que el cliente le dicta al conductor o repartidor.
class ServicePinCard extends StatelessWidget {
  final ServiceRow row;
  final Map<String, dynamic> pin;
  const ServicePinCard({super.key, required this.row, required this.pin});

  @override
  Widget build(BuildContext context) {
    final code = svText(pin['code']), boarding = pin['kind'] == 'boarding';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFBFDBFE))),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(boarding ? 'PIN del pasajero' : 'PIN de entrega del cliente',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: SelectableText(code, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: 5, color: svInk)),
            ),
            const SizedBox(height: 4),
            Text(
                'Si el cliente no puede verlo, confirma que está con el ${serviceWho(row)} antes de dárselo.',
                style: const TextStyle(fontSize: 12, color: svGray)),
          ]),
        ),
        IconButton(
          tooltip: 'Copiar PIN',
          onPressed: () async {
            final messenger = ScaffoldMessenger.maybeOf(context);
            await Clipboard.setData(ClipboardData(text: code));
            messenger?.showSnackBar(const SnackBar(content: Text('PIN copiado.')));
          },
          icon: const Icon(Icons.copy_rounded, size: 20, color: svBlue),
        ),
      ]),
    );
  }
}

String serviceDetailOrigin(ServiceRow p) {
  final merchant = p['merchant'] is Map ? svText((p['merchant'] as Map)['address']) : '';
  return serviceHasMerchant(p) && merchant.isNotEmpty ? merchant : svText(p['origin']).split(' · -').first;
}

class _Steps extends StatelessWidget {
  final ServiceRow row;
  const _Steps({required this.row});

  @override
  Widget build(BuildContext context) {
    final (labels, current) = serviceSteps(row);
    if (labels.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: LayoutBuilder(builder: (context, box) {
        // En el teléfono solo se nombra el paso actual: los demás no caben.
        final all = box.maxWidth >= 560;
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Column(children: [
                SizedBox(height: 16, child: Row(children: [
                  Expanded(child: Container(height: 3, color: i == 0 ? Colors.transparent : i <= current ? svBlue : const Color(0xFFE2E8F0))),
                  Container(
                    width: i == current ? 16 : 12,
                    height: i == current ? 16 : 12,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i <= current ? svBlue : const Color(0xFFD0D9E6),
                      border: i == current ? Border.all(color: const Color(0xFFBFD3F9), width: 3) : null,
                    ),
                  ),
                  Expanded(child: Container(height: 3, color: i == labels.length - 1 ? Colors.transparent : i < current ? svBlue : const Color(0xFFE2E8F0))),
                ])),
                const SizedBox(height: 5),
                SizedBox(
                  height: 18,
                  child: all || i == current
                      ? OverflowBox(
                          maxWidth: 120,
                          child: Text(labels[i], maxLines: 1, textAlign: TextAlign.center, style: TextStyle(
                              fontSize: 11.5, fontWeight: FontWeight.w800, color: i == current ? svBlue : i < current ? svInk : svGray)))
                      : null,
                ),
              ]),
            ),
        ]);
      }),
    );
  }
}

class _ServiceMap extends StatefulWidget {
  final ServiceRow row;
  const _ServiceMap({super.key, required this.row});

  @override
  State<_ServiceMap> createState() => _ServiceMapState();
}

class _ServiceMapState extends State<_ServiceMap> {
  List<LatLng>? road;

  Map get points => widget.row['points'] is Map ? widget.row['points'] as Map : const {};
  LatLng? get pickup => servicePoint(points['pickup_lat'], points['pickup_lng']);
  LatLng? get drop => servicePoint(points['drop_lat'], points['drop_lng']);

  @override
  void initState() {
    super.initState();
    _loadRoad();
  }

  /// Misma ruta por calles que usa «Operación en vivo»; si no responde queda la línea recta.
  Future<void> _loadRoad() async {
    final a = pickup, b = drop;
    if (a == null || b == null) return;
    try {
      final res = await http.get(Uri.parse('https://router.project-osrm.org/route/v1/driving/'
          '${a.longitude},${a.latitude};${b.longitude},${b.latitude}?overview=full&geometries=geojson')).timeout(const Duration(seconds: 5));
      final coords = (((jsonDecode(res.body) as Map)['routes'] as List).first as Map)['geometry']['coordinates'] as List;
      final next = [for (final c in coords) LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble())];
      if (mounted && next.length > 1) setState(() => road = next);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.row, a = pickup, b = drop, driver = p['driver'] is Map ? p['driver'] as Map : const {};
    final d = p['driver_id'] == null ? null : servicePoint(driver['lat'], driver['lng']);
    final all = [if (a != null) a, if (b != null) b, if (d != null) d];
    if (all.isEmpty) return const SizedBox.shrink();
    Marker pin(LatLng at, IconData icon, Color color) => Marker(
          point: at, width: 34, height: 34,
          child: DecoratedBox(
            decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2.5),
                boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 6, offset: Offset(0, 2))]),
            child: Icon(icon, color: Colors.white, size: 17),
          ),
        );
    return Container(
      height: 210,
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(14)),
      child: FlutterMap(
        options: MapOptions(
          initialCenter: all.first,
          initialZoom: 14,
          initialCameraFit: all.length < 2 ? null
              : CameraFit.coordinates(coordinates: all, padding: const EdgeInsets.all(38), maxZoom: 16),
        ),
        children: [
          const AdminMapTiles(),
          if (a != null && b != null) PolylineLayer(polylines: [Polyline(points: road ?? [a, b], strokeWidth: 4, color: svBlue)]),
          MarkerLayer(markers: [
            if (a != null) pin(a, serviceHasMerchant(p) ? Icons.storefront_rounded : Icons.trip_origin_rounded, serviceKindOf(p).color),
            if (b != null) pin(b, Icons.location_on_rounded, svRed),
            if (d != null) pin(d, Icons.two_wheeler_rounded, svInk),
          ]),
          const AdminMapAttribution(),
        ],
      ),
    );
  }
}
