import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FileOptions;

import 'admin_cut_controls.dart';
import 'core/admin_friendly_error.dart';
import 'admin_module_ui.dart';
import 'core/admin_money.dart';
import 'core/admin_restaurant_ui.dart';
import 'core/supabase_client.dart';

/// Liquidaciones en Bolivia: Express recibió los pagos por QR y le paga a cada local a su
/// propio QR. El corte se cierra solo el día elegido, o a mano.
class AdminExpressPayouts extends StatefulWidget {
  const AdminExpressPayouts({
    super.key,
    required this.data,
    required this.onReload,
    this.header,
    this.rpc = supabaseCutRpc,
  });

  final Map<String, dynamic> data;
  final VoidCallback onReload;

  /// Tarjeta del día del corte; nula si el servidor aún no la tiene.
  final Widget? header;
  final CutRpc rpc;

  @override
  State<AdminExpressPayouts> createState() => _AdminExpressPayoutsState();
}

class _AdminExpressPayoutsState extends State<AdminExpressPayouts> {
  static const _bucket = 'merchant-payouts';
  final _urls = <String, Future<String>>{};
  String _filter = 'pending';

  static List<Map<String, dynamic>> _rows(Object? value) => value is List
      ? [for (final r in value.whereType<Map>()) Map<String, dynamic>.from(r)]
      : <Map<String, dynamic>>[];

  static num _n(Object? value) => num.tryParse('${value ?? 0}') ?? 0;

  static String _day(Object? value) {
    final d = DateTime.tryParse('$value');
    if (d == null) return '—';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
  }

  String get _currency => widget.data['currency']?.toString() ?? '';

  CutInfo? get _cut => widget.data['cut'] as CutInfo?;

  /// Ventana de un corte cerrado con el desglose por pedido.
  void _orderList(Map<String, dynamic> row) => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          insetPadding: const EdgeInsets.all(14),
          titlePadding: adminTitlePadding(context),
          title: AdminDialogHeader(child: Text('${row['merchant_name'] ?? 'Local'}')),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: AdminCutCharges(
                rpc: widget.rpc,
                cutId: row['id'],
                express: true,
                currency: _currency,
                carriedIn: _n(row['carried_in']),
                amount: _n(row['amount']),
                fallback: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final order in _rows(row['orders']))
                    _line(
                        '#${cutOrderCode(order['id'])}',
                        order['due'] == null ? '' : adminMoney(order['due'], _currency)),
                ]),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar')),
          ],
        ),
      );

  Map<String, dynamic>? _qr(Object? merchantId) {
    final all = widget.data['qr'];
    final raw = all is Map ? all['$merchantId'] : null;
    return raw is Map ? Map<String, dynamic>.from(raw) : null;
  }

  Widget _image(String path, double height) => FutureBuilder<String>(
        future: _urls[path] ??=
            supabase.storage.from(_bucket).createSignedUrl(path, 3600),
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return SizedBox(height: height);
          }
          if (!snapshot.hasData) return const Text('No se pudo abrir la imagen.');
          return ConstrainedBox(
            constraints: BoxConstraints(maxHeight: height),
            child: Image.network(snapshot.data!,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) =>
                    const Text('No se pudo abrir la imagen.')),
          );
        },
      );

  void _open(String path, String title) => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: SizedBox(width: 440, child: _image(path, 460)),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cerrar')),
          ],
        ),
      );

  Future<void> _pay(Map<String, dynamic> payout) async {
    final qr = _qr(payout['merchant_id']);
    final reference = TextEditingController();
    Uint8List? bytes;
    String ext = 'jpg';
    var saving = false;
    String? error;
    final done = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text('Pagar a ${payout['merchant_name']}'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(adminMoney(payout['amount'], _currency),
                        style: const TextStyle(
                            fontSize: 26, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 12),
                    const Text('1. Paga a este QR',
                        style: TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    if (qr == null)
                      const Text('El local todavía no subió su QR. Pídele que lo '
                          'suba en «Balance» o págale por otro medio.',
                          style: TextStyle(color: RestUi.muted))
                    else ...[
                      Center(child: _image('${qr['path']}', 240)),
                      Text('Subido por el local el ${_day(qr['updated_at'])}',
                          style: const TextStyle(
                              fontSize: 12, color: RestUi.muted)),
                    ],
                    const SizedBox(height: 14),
                    const Text('2. Adjunta el comprobante',
                        style: TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      onPressed: saving
                          ? null
                          : () async {
                              final image = await ImagePicker().pickImage(
                                  source: ImageSource.gallery,
                                  maxWidth: 1600,
                                  imageQuality: 86);
                              if (image == null) return;
                              final data = await image.readAsBytes();
                              final name = image.name.toLowerCase();
                              if (!dialogContext.mounted) return;
                              setLocal(() {
                                if (data.lengthInBytes > 5 * 1024 * 1024) {
                                  error = 'La imagen debe pesar menos de 5 MB.';
                                  return;
                                }
                                error = null;
                                bytes = data;
                                ext = name.endsWith('.png')
                                    ? 'png'
                                    : name.endsWith('.webp')
                                        ? 'webp'
                                        : 'jpg';
                              });
                            },
                      icon: Icon(bytes == null
                          ? Icons.add_photo_alternate_outlined
                          : Icons.check_circle_outline),
                      label: Text(bytes == null
                          ? 'Elegir comprobante'
                          : 'Comprobante listo'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: reference,
                      enabled: !saving,
                      decoration: const InputDecoration(
                          labelText: 'Número de operación (opcional)'),
                    ),
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(error!,
                            style: const TextStyle(color: Color(0xFFB91C1C))),
                      ),
                  ]),
            ),
          ),
          actions: [
            TextButton(
                onPressed:
                    saving ? null : () => Navigator.pop(dialogContext, false),
                child: const Text('Cancelar')),
            FilledButton(
              onPressed: saving || bytes == null
                  ? null
                  : () async {
                      setLocal(() {
                        saving = true;
                        error = null;
                      });
                      try {
                        final path = 'pago/${payout['id']}/'
                            '${DateTime.now().microsecondsSinceEpoch}.$ext';
                        await supabase.storage.from(_bucket).uploadBinary(
                            path, bytes!,
                            fileOptions: FileOptions(
                                contentType:
                                    ext == 'jpg' ? 'image/jpeg' : 'image/$ext'));
                        await supabase
                            .rpc('admin_express_payout_paid_v1', params: {
                          'p_payout_id': payout['id'],
                          'p_receipt_path': path,
                          'p_reference': reference.text.trim(),
                        });
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext, true);
                        }
                      } catch (e) {
                        if (dialogContext.mounted) {
                          setLocal(() {
                            saving = false;
                            error = friendlyError(e);
                          });
                        }
                      }
                    },
              child: Text(saving ? 'Guardando…' : 'Marcar como pagado'),
            ),
          ],
        ),
      ),
    );
    if (done == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Pago registrado. El local ya ve el comprobante.')));
      widget.onReload();
    }
  }

  Widget _line(String label, String value, {bool strong = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(
              child: Text(label,
                  style: const TextStyle(color: RestUi.muted, fontSize: 13))),
          const SizedBox(width: 12),
          Text(value,
              style: TextStyle(
                  fontSize: 13,
                  color: RestUi.ink,
                  fontWeight: strong ? FontWeight.w800 : FontWeight.w600)),
        ]),
      );

  Widget _card(Map<String, dynamic> row, {bool open = false}) {
    final amount = _n(row['amount']);
    final carried = _n(row['carried_in']);
    final status = open ? 'open' : '${row['status']}';
    final receipt = row['receipt_path']?.toString() ?? '';
    final orders = open ? const <Map<String, dynamic>>[] : _rows(row['orders']);
    final count = open ? _n(row['orders']) : orders.length;
    return RestCard(
      title: row['merchant_name']?.toString() ?? 'Local',
      icon: Icons.storefront_outlined,
      subtitle: [
        if (!open) '${_day(row['week_start'])} al ${_day(row['week_end'])}',
        count == 1 ? '1 pedido' : '$count pedidos',
        if (_qr(row['merchant_id']) == null) 'sin QR cargado',
      ].join(' · '),
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _line('Cobrado por QR para el local',
            adminMoney(row['collected'], _currency)),
        _line('Comisión de pedidos en efectivo',
            '- ${adminMoney(row['commission'], _currency)}'),
        if (carried < 0)
          _line('Saldo en contra anterior',
              '- ${adminMoney(-carried, _currency)}'),
        const Divider(height: 16),
        _line(
            switch (status) {
              'paid' => 'Pagado',
              'carried' => 'Se descuenta en el siguiente corte',
              'open' => amount < 0 ? 'En contra por ahora' : 'Va sumando',
              _ => 'Le debes',
            },
            adminMoney(amount.abs(), _currency),
            strong: true),
        if (status == 'pending' && widget.data['can_pay'] == true) ...[
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
                onPressed: () => _pay(row),
                icon: const Icon(Icons.qr_code_2_rounded),
                label: const Text('Pagar al QR del local')),
          ),
        ],
        if (!open && _cut != null)
          TextButton.icon(
              onPressed: () => _orderList(row),
              icon: const Icon(Icons.list_alt_rounded, size: 18),
              label: const Text('Ver pedidos')),
        if (receipt.isNotEmpty)
          TextButton.icon(
              onPressed: () => _open(receipt, 'Comprobante'),
              icon: const Icon(Icons.receipt_long_outlined, size: 18),
              label: const Text('Ver comprobante')),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final all = _rows(widget.data['payouts']);
    final pendingOrders = _cut?.open;
    final open = pendingOrders?.merchants ?? _rows(widget.data['open']);
    final schedule = _cut?.schedule;
    final closes = schedule == null ? 'Se cierra el lunes.' : 'Se cierra el ${schedule.nextLabel}.';
    final by = {
      for (final status in const ['pending', 'paid', 'carried'])
        status: all.where((p) => p['status'] == status).toList(),
    };
    final pending = by['pending']!;
    final due = pending.fold<num>(0, (a, p) => a + _n(p['amount']));
    final shown = _filter == 'open' ? open : by[_filter]!;
    final filters = [
      ('pending', 'Por pagar', pending.length),
      ('open', 'Semana en curso', open.length),
      ('paid', 'Pagados', by['paid']!.length),
      ('carried', 'En contra', by['carried']!.length),
    ];
    final empty = {
      'pending': 'No le debes a ningún local. Los cortes se crean solos cada '
          '${cutDayName(schedule?.weekday ?? 1)}.',
      'open': 'Esta semana todavía no hay entregas por liquidar.',
      'paid': 'Todavía no hay pagos registrados.',
      'carried': 'Ningún local quedó con saldo en contra.',
    };
    return ListView(padding: const EdgeInsets.all(16), children: [
      Row(children: [
        const Expanded(
          child: Text('Liquidaciones',
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: RestUi.ink)),
        ),
        IconButton(
            tooltip: 'Actualizar',
            onPressed: widget.onReload,
            icon: const Icon(Icons.refresh_rounded)),
      ]),
      const SizedBox(height: 8),
      if (widget.header != null) widget.header!,
      RestKpi(
          label: 'Debes a los locales',
          value: adminMoney(due, _currency),
          caption: 'Cobros por QR menos la comisión del efectivo'),
      const SizedBox(height: 12),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final (key, label, count) in filters)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(count == 0 ? label : '$label ($count)'),
                selected: _filter == key,
                onSelected: (_) => setState(() => _filter = key),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 12),
      if (shown.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 12),
          child: Text(empty[_filter]!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: RestUi.muted, height: 1.4)),
        ),
      if (_filter == 'open' && pendingOrders != null)
        for (final row in shown)
          AdminCutWeekRow(
            key: ValueKey(row['merchant_id']),
            merchant: row,
            express: true,
            currency: pendingOrders.currency,
            closes: closes,
            note: _qr(row['merchant_id']) == null ? 'sin QR cargado' : '',
          )
      else
        for (final row in shown) _card(row, open: _filter == 'open'),
    ]);
  }
}
