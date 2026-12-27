import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'admin_module_ui.dart';
import 'admin_services_dialogs.dart' show SvNote;
import 'admin_services_model.dart';
import 'admin_stores_list.dart' show storeIcon;
import 'core/admin_controls.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_money.dart';
import 'core/admin_restaurant_ui.dart';
import 'core/admin_zone_clock.dart';
import 'core/supabase_client.dart';

// Cortes de los locales, igual para los dos países: día del corte, corte a mano y
// desglose por pedido. El desglose es privado de Express.

/// Llamada al servidor. En las pruebas se reemplaza.
typedef CutRpc = Future<dynamic> Function(String name, Map<String, dynamic> params);

Future<dynamic> supabaseCutRpc(String name, Map<String, dynamic> params) =>
    supabase.rpc(name, params: params);

/// El servidor todavía no tiene la función.
bool _missing(Object error) => error is PostgrestException && error.code == 'PGRST202';

List<Map<String, dynamic>> _rows(Object? value) => value is List
    ? [for (final r in value.whereType<Map>()) Map<String, dynamic>.from(r)]
    : <Map<String, dynamic>>[];

num _n(Object? value) => num.tryParse('${value ?? 0}') ?? 0;

/// Distinto de cero, sin contar restos de los decimales.
bool _some(num value) => value.abs() >= .005;

String _two(int v) => '$v'.padLeft(2, '0');

const _dayNames = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];

/// «jueves»: 1 es lunes y 7 domingo.
String cutDayName(int weekday) => _dayNames[(weekday - 1).clamp(0, 6)];

String _capital(String text) => '${text[0].toUpperCase()}${text.substring(1)}';

/// «Todos los lunes», «Todos los sábados».
String cutDayEvery(int weekday) => 'Todos los ${cutDayName(weekday)}${weekday > 5 ? 's' : ''}';

class CutSchedule {
  const CutSchedule({required this.weekday, required this.nextCut, required this.canEdit});

  final int weekday;

  /// Día de la ciudad en que se cierra el próximo corte (sin hora).
  final DateTime nextCut;
  final bool canEdit;

  static CutSchedule? parse(Object? raw) {
    if (raw is! Map) return null;
    final weekday = _n(raw['weekday']).toInt();
    final next = DateTime.tryParse('${raw['next_cut']}');
    if (weekday < 1 || weekday > 7 || next == null) return null;
    return CutSchedule(weekday: weekday, nextCut: next, canEdit: raw['can_edit'] == true);
  }

  /// «28/12».
  String get nextDate => '${_two(nextCut.day)}/${_two(nextCut.month)}';

  /// «lunes 28/12».
  String get nextLabel => '${cutDayName(nextCut.weekday)} $nextDate';
}

/// Lo pendiente de cortar, tal como lo entrega `admin_marketplace_open_orders_v1`.
class CutOpen {
  const CutOpen({required this.asOf, required this.currency, required this.merchants, this.schedule});

  /// Se devuelve al servidor sin convertir.
  final Object? asOf;
  final String currency;
  final List<Map<String, dynamic>> merchants;
  final CutSchedule? schedule;

  static CutOpen parse(Object? raw) {
    if (raw is! Map) throw const FormatException('Respuesta sin datos.');
    return CutOpen(
      asOf: raw['as_of'],
      currency: '${raw['currency'] ?? ''}',
      merchants: _rows(raw['merchants']),
      schedule: CutSchedule.parse(raw['schedule']),
    );
  }
}

/// Lo que la pantalla sabe de los cortes. `null` en la página significa servidor
/// sin las funciones nuevas: se ve como antes.
class CutInfo {
  const CutInfo({this.schedule, this.open, this.scheduleError, this.openError});

  final CutSchedule? schedule;
  final CutOpen? open;

  /// Fallos que no tumban la pantalla.
  final Object? scheduleError, openError;
}

Future<CutInfo?> loadCutInfo(CutRpc rpc, Map<String, dynamic> params) async {
  CutSchedule? schedule;
  CutOpen? open;
  Object? scheduleError, openError;
  try {
    schedule = CutSchedule.parse(await rpc('admin_marketplace_cut_schedule_v1', params));
    if (schedule == null) scheduleError = const FormatException('Respuesta sin datos.');
  } catch (e) {
    if (_missing(e)) return null;
    scheduleError = e;
  }
  try {
    open = CutOpen.parse(await rpc('admin_marketplace_open_orders_v1', params));
  } catch (e) {
    if (_missing(e)) return null;
    openError = e;
  }
  return CutInfo(
    schedule: schedule ?? open?.schedule,
    open: open,
    scheduleError: schedule == null && open?.schedule == null ? scheduleError : null,
    openError: openError,
  );
}

/// Aviso chico con reintento: el fallo no tapa el resto de la pantalla.
class _Retry extends StatelessWidget {
  const _Retry(this.text, this.onRetry);

  final String text;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
          const Icon(Icons.cloud_off_rounded, size: 17, color: svRed),
          Text(text, style: const TextStyle(fontSize: 12.5, color: RestUi.muted)),
          AdminSmallButtons(child: TextButton(onPressed: onRetry, child: const Text('Reintentar'))),
        ]),
      );
}

/// Tarjeta «Día del corte», con «Cambiar» y «Hacer corte ahora».
class AdminCutHeader extends StatelessWidget {
  const AdminCutHeader({
    super.key,
    required this.info,
    required this.rpc,
    required this.zoneId,
    required this.channel,
    required this.zoneName,
    required this.express,
    required this.onReload,
    required this.onCutDone,
  });

  final CutInfo info;
  final CutRpc rpc;
  final String zoneId, channel, zoneName;

  /// Express le paga al local (Bolivia).
  final bool express;
  final VoidCallback onReload, onCutDone;

  Map<String, dynamic> get _params => {'p_zone_id': zoneId, 'p_channel': channel};

  String get _place =>
      '${zoneName.isEmpty ? 'la ciudad elegida' : zoneName} · ${channel == 'preview' ? 'Pruebas' : 'Producción'}';

  Future<void> _change(BuildContext context, CutSchedule schedule) async {
    final messenger = ScaffoldMessenger.of(context);
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ScheduleDialog(rpc: rpc, params: _params, weekday: schedule.weekday, place: _place),
    );
    if (saved != true) return;
    messenger.showSnackBar(const SnackBar(content: Text('Día del corte guardado.')));
    onReload();
  }

  Future<void> _makeCut(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final created = await showDialog<int>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _MakeCutDialog(rpc: rpc, params: _params, express: express),
    );
    if (created == null) return;
    messenger.showSnackBar(SnackBar(
        content: Text('Corte hecho: ${created == 1 ? '1 local' : '$created locales'}.')));
    onCutDone();
  }

  @override
  Widget build(BuildContext context) {
    final schedule = info.schedule;
    final canCut = schedule?.canEdit == true && (info.open?.merchants.isNotEmpty ?? false);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (schedule != null)
        AdminCard(children: [
          AdminRow(
            icon: Icons.event_repeat_rounded,
            title: 'Día del corte',
            subtitle: '${cutDayEvery(schedule.weekday)} · Próximo corte: ${schedule.nextLabel}',
            value: schedule.canEdit
                ? AdminSmallButtons(
                    child: TextButton(
                        onPressed: () => _change(context, schedule), child: const Text('Cambiar')))
                : null,
            last: true,
          ),
          if (canCut)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(
                  onPressed: () => _makeCut(context),
                  icon: const Icon(Icons.content_cut_rounded, size: 17),
                  label: const Text('Hacer corte ahora'),
                ),
              ),
            ),
        ]),
      if (info.scheduleError != null) _Retry('No se pudo cargar el día del corte.', onReload),
      if (info.openError != null) _Retry('No se pudo cargar lo pendiente de cortar.', onReload),
    ]);
  }
}

class _ScheduleDialog extends StatefulWidget {
  const _ScheduleDialog({required this.rpc, required this.params, required this.weekday, required this.place});

  final CutRpc rpc;
  final Map<String, dynamic> params;
  final int weekday;
  final String place;

  @override
  State<_ScheduleDialog> createState() => _ScheduleDialogState();
}

class _ScheduleDialogState extends State<_ScheduleDialog> {
  late int _day = widget.weekday;
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.rpc('admin_marketplace_cut_schedule_set_v1', {...widget.params, 'p_weekday': _day});
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = friendlyError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_saving,
        child: AlertDialog(
          insetPadding: const EdgeInsets.all(14),
          titlePadding: adminTitlePadding(context),
          title: AdminDialogHeader(busy: _saving, child: const Text('Día del corte')),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (var d = 1; d <= 7; d++)
                    ChoiceChip(
                      label: Text(_capital(cutDayName(d))),
                      selected: _day == d,
                      onSelected: _saving ? null : (_) => setState(() => _day = d),
                    ),
                ]),
                const SizedBox(height: 14),
                const Text(
                    'El corte se cierra solo ese día a las 00:00 e incluye lo entregado hasta '
                    'el día anterior. Cambiar el día no hace un corte ahora.',
                    style: TextStyle(fontSize: 13)),
                const SizedBox(height: 8),
                Text('Se aplica a: ${widget.place}.',
                    style: const TextStyle(fontSize: 13, color: RestUi.muted, fontWeight: FontWeight.w700)),
                if (_error != null) SvNote(_error!, svRed, Icons.error_outline_rounded),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Cancelar')),
            FilledButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'Guardando…' : 'Guardar')),
          ],
        ),
      );
}

/// Cuánto es el monto de un local en un corte, dicho como lo lee el administrador.
String cutAmountText(bool express, num amount, String currency) {
  if (!express) return 'Te debe ${adminMoney(amount, currency)}';
  return amount > 0
      ? 'Le pagas ${adminMoney(amount, currency)}'
      : 'Queda en contra ${adminMoney(amount.abs(), currency)} (se descuenta en el siguiente corte)';
}

String _orderCount(int n) => n == 1 ? '1 pedido' : '$n pedidos';

class _MakeCutDialog extends StatefulWidget {
  const _MakeCutDialog({required this.rpc, required this.params, required this.express});

  final CutRpc rpc;
  final Map<String, dynamic> params;
  final bool express;

  @override
  State<_MakeCutDialog> createState() => _MakeCutDialogState();
}

class _MakeCutDialogState extends State<_MakeCutDialog> {
  CutOpen? _open;
  final _excluded = <Object?>{};
  bool _loading = true, _review = false, _saving = false;

  /// Falló al cargar o al cortar.
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _review = false;
      _error = null;
    });
    try {
      final open = CutOpen.parse(await widget.rpc('admin_marketplace_open_orders_v1', widget.params));
      if (mounted) {
        setState(() {
          _open = open;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _open = null;
          _loading = false;
          _error = friendlyError(e);
        });
      }
    }
  }

  List<Map<String, dynamic>> get _chosen =>
      [for (final m in _open?.merchants ?? const <Map<String, dynamic>>[]) if (!_excluded.contains(m['merchant_id'])) m];

  Future<void> _make() async {
    final open = _open;
    if (_saving || open == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final chosen = _chosen;
      final result = await widget.rpc('admin_marketplace_make_cut_v1', {
        ...widget.params,
        'p_as_of': open.asOf,
        'p_expected': [
          for (final m in chosen)
            {'merchant_id': m['merchant_id'], 'orders': _rows(m['orders']).length, 'amount': m['amount']},
        ],
      });
      final created = result is Map ? _n(result['created']).toInt() : chosen.length;
      if (mounted) Navigator.pop(context, created);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = friendlyError(e);
        });
      }
    }
  }

  Widget _totals() {
    final currency = _open!.currency;
    final amounts = [for (final m in _chosen) _n(m['amount'])];
    final positive = amounts.where((a) => a > 0).fold<num>(0, (a, b) => a + b);
    final negative = amounts.where((a) => a < 0).fold<num>(0, (a, b) => a - b);
    const style = TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: RestUi.ink);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (!widget.express)
          Text('Total: te deben ${adminMoney(positive - negative, currency)}', style: style)
        else ...[
          Text('Total a pagar: ${adminMoney(positive, currency)}', style: style),
          if (_some(negative)) Text('Total en contra: ${adminMoney(negative, currency)}', style: style),
        ],
      ]),
    );
  }

  String _line(Map<String, dynamic> m) =>
      '${_orderCount(_rows(m['orders']).length)} · ${cutAmountText(widget.express, _n(m['amount']), _open!.currency)}';

  List<Widget> _choose() => [
        Wrap(spacing: 8, children: [
          TextButton(
              onPressed: () => setState(_excluded.clear), child: const Text('Marcar todos')),
          TextButton(
              onPressed: () => setState(() => _excluded.addAll([for (final m in _open!.merchants) m['merchant_id']])),
              child: const Text('Quitar todos')),
        ]),
        for (final m in _open!.merchants)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: !_excluded.contains(m['merchant_id']),
            title: Text('${m['merchant_name']}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
            subtitle: Text(_line(m), style: const TextStyle(fontSize: 12.5)),
            onChanged: (on) => setState(
                () => on == true ? _excluded.remove(m['merchant_id']) : _excluded.add(m['merchant_id'])),
          ),
        const Divider(),
        _totals(),
      ];

  List<Widget> _summary() {
    final schedule = _open!.schedule;
    final left = _open!.merchants.length - _chosen.length;
    return [
      for (final m in _chosen)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${m['merchant_name']}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
            Text(_line(m), style: const TextStyle(fontSize: 12.5, color: RestUi.muted)),
          ]),
        ),
      const Divider(),
      _totals(),
      const SizedBox(height: 12),
      const Text('Incluye todo lo pendiente hasta ahora. Lo que se venda después entra en el siguiente corte.',
          style: TextStyle(fontSize: 13)),
      if (left > 0 && schedule != null) ...[
        const SizedBox(height: 8),
        Text('Los que no elegiste quedan para el corte automático del ${schedule.nextLabel}.',
            style: const TextStyle(fontSize: 13)),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final open = _open;
    final empty = open != null && open.merchants.isEmpty;
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        insetPadding: const EdgeInsets.all(14),
        titlePadding: adminTitlePadding(context),
        title: AdminDialogHeader(busy: _saving, child: Text(_review ? 'Revisar el corte' : 'Hacer corte ahora')),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              if (_loading)
                const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
              else if (empty)
                const Text('Ya no hay nada pendiente de cortar.')
              else if (open != null)
                ...(_review ? _summary() : _choose()),
              if (_error != null) SvNote(_error!, svRed, Icons.error_outline_rounded),
              if (_error != null && !_loading)
                TextButton.icon(
                  onPressed: _saving ? null : _load,
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  label: const Text('Actualizar resumen'),
                ),
            ]),
          ),
        ),
        actions: [
          if (_review)
            TextButton(
                onPressed: _saving
                    ? null
                    : () => setState(() {
                          _review = false;
                          _error = null;
                        }),
                child: const Text('Volver'))
          else
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          if (_review)
            FilledButton(onPressed: _saving ? null : _make, child: Text(_saving ? 'Guardando…' : 'Hacer corte'))
          else
            FilledButton(
                onPressed: open == null || _chosen.isEmpty ? null : () => setState(() => _review = true),
                child: const Text('Revisar')),
        ],
      ),
    );
  }
}

// ───────── Desglose por pedido

String cutPayment(Object? method) => switch ('$method') {
      'cash' => 'Efectivo',
      'transfer' => 'Transferencia',
      'deposit' => 'Depósito',
      'mercado_pago' => 'Mercado Pago',
      'global_qr' => 'QR de Express',
      'wallet' => 'Billetera',
      _ => '',
    };

String cutOrderCode(Object? id) {
  final text = '${id ?? ''}';
  return (text.length > 6 ? text.substring(0, 6) : text).toUpperCase();
}

/// «21/12 14:30», con el reloj de la ciudad.
String _when(Object? value) {
  final at = zoneParse(value);
  return at == null ? '—' : '${_two(at.day)}/${_two(at.month)} ${_two(at.hour)}:${_two(at.minute)}';
}

String _percent(Object? value) {
  final p = num.tryParse('${value ?? ''}');
  if (p == null) return '';
  final text = p == p.roundToDouble() ? '${p.round()}' : '$p'.replaceAll('.', ',');
  return ' ($text %)';
}

Widget _amountLine(String label, String value, {String note = '', bool strong = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label,
                style: TextStyle(
                    fontSize: 12.5,
                    color: strong ? RestUi.ink : RestUi.muted,
                    fontWeight: strong ? FontWeight.w800 : FontWeight.w500)),
            if (note.isNotEmpty) Text(note, style: const TextStyle(fontSize: 11.5, color: RestUi.muted)),
          ]),
        ),
        const SizedBox(width: 10),
        Text(value,
            style: TextStyle(fontSize: 12.5, color: RestUi.ink, fontWeight: strong ? FontWeight.w800 : FontWeight.w600)),
      ]),
    );

/// Las líneas con valor de un pedido o de la suma de varios.
List<Widget> _concepts(Map<String, dynamic> o, String currency) {
  String money(num v) => adminMoney(v, currency);
  final extras = _n(o['extras']), other = _n(o['other']);
  return [
    for (final (label, value, note, strong) in [
      ('Productos', _n(o['products']), _some(extras) ? 'incluye extras ${money(extras)}' : '', false),
      ('Comisión${_percent(o['commission_percent'])}', _n(o['commission']), '', false),
      ('Uso de la aplicación', _n(o['service_fee']), '', false),
      ('Donación del cliente', _n(o['donation']), '', false),
      ('Diferencia del envío', _n(o['delivery']), '', false),
      (other < 0 ? 'Descuentos y ajustes' : 'Otros cobros', other, '', false),
      ('Total cobrado', _n(o['charged']), '', true),
    ])
      if (_some(value)) _amountLine(label, money(value), note: note, strong: strong),
  ];
}

/// Suma por concepto. El porcentaje solo se muestra si es el mismo en todos.
Map<String, dynamic> cutTotals(List<Map<String, dynamic>> orders) {
  final percents = {for (final o in orders) if (_some(_n(o['commission']))) o['commission_percent']};
  return {
    for (final key in const [
      'products', 'extras', 'commission', 'service_fee', 'donation', 'delivery', 'other', 'charged', 'due', //
    ])
      key: orders.fold<num>(0, (a, o) => a + _n(o[key])),
    'commission_percent': percents.length == 1 ? percents.first : null,
  };
}

/// Resumen de sumas y, debajo, cada pedido.
class AdminCutBreakdown extends StatelessWidget {
  const AdminCutBreakdown({
    super.key,
    required this.orders,
    required this.express,
    required this.currency,
    this.carriedIn = 0,
    this.amount,
  });

  final List<Map<String, dynamic>> orders;
  final bool express;
  final String currency;

  /// Saldo en contra anterior (cero o negativo, solo Bolivia).
  final num carriedIn;

  /// Neto del corte; si falta, se suma.
  final num? amount;

  @override
  Widget build(BuildContext context) {
    final totals = cutTotals(orders);
    final net = amount ?? (_n(totals['due']) + carriedIn);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Resumen · ${_orderCount(orders.length)}',
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: RestUi.ink)),
          const SizedBox(height: 4),
          ..._concepts(totals, currency),
          if (express) ...[
            if (_some(carriedIn))
              _amountLine('Saldo en contra anterior', adminMoney(-carriedIn.abs(), currency)),
            _amountLine(net < 0 ? 'Queda en contra' : 'Pago al local', adminMoney(net.abs(), currency), strong: true),
          ],
        ]),
      ),
      for (final o in orders)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('#${cutOrderCode(o['id'])} · ${_when(o['at'])}',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: RestUi.ink)),
            Text(
                ['Total ${adminMoney(o['total'], currency)}', cutPayment(o['payment_method'])]
                    .where((e) => e.isNotEmpty)
                    .join(' · '),
                style: const TextStyle(fontSize: 12, color: RestUi.muted)),
            const SizedBox(height: 3),
            ..._concepts(o, currency),
            if (express && _some(_n(o['due'])))
              _amountLine(_n(o['due']) < 0 ? 'Se le descuenta' : 'Se le paga',
                  adminMoney(_n(o['due']).abs(), currency),
                  strong: true),
            const Divider(height: 12),
          ]),
        ),
    ]);
  }
}

/// Un local de «Semana en curso»: se abre y muestra el desglose.
class AdminCutWeekRow extends StatefulWidget {
  const AdminCutWeekRow({
    super.key,
    required this.merchant,
    required this.express,
    required this.currency,
    required this.closes,
    this.note = '',
  });

  /// Un elemento de `merchants` de `admin_marketplace_open_orders_v1`.
  final Map<String, dynamic> merchant;
  final bool express;
  final String currency;

  /// «Se cierra el jueves 31/12.»
  final String closes;
  final String note;

  @override
  State<AdminCutWeekRow> createState() => _AdminCutWeekRowState();
}

class _AdminCutWeekRowState extends State<AdminCutWeekRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final m = widget.merchant;
    final orders = _rows(m['orders']);
    final amount = _n(m['amount']);
    return Container(
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFDDE6F0)))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AdminRow(
          leading: storeIcon(const {}),
          title: '${m['merchant_name']}',
          subtitle: [
            _orderCount(orders.length),
            if (widget.express) amount < 0 ? 'En contra por ahora' : 'Va sumando',
            if (widget.note.isNotEmpty) widget.note,
            widget.closes,
          ].join(' · '),
          value: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(adminMoney(widget.express ? amount.abs() : amount, widget.currency),
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
            Icon(_open ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: RestUi.muted),
          ]),
          onTap: () => setState(() => _open = !_open),
          last: true,
        ),
        if (_open)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: AdminCutBreakdown(
              orders: orders,
              express: widget.express,
              currency: widget.currency,
              carriedIn: _n(m['carried_in']),
              amount: amount,
            ),
          ),
      ]),
    );
  }
}

/// El desglose de un corte ya cerrado; se pide al abrirlo. Si no llega, queda [fallback].
class AdminCutCharges extends StatefulWidget {
  const AdminCutCharges({
    super.key,
    required this.rpc,
    required this.cutId,
    required this.express,
    required this.currency,
    required this.fallback,
    this.carriedIn = 0,
    this.amount,
  });

  final CutRpc rpc;
  final Object? cutId;
  final bool express;
  final String currency;
  final Widget fallback;
  final num carriedIn;
  final num? amount;

  @override
  State<AdminCutCharges> createState() => _AdminCutChargesState();
}

class _AdminCutChargesState extends State<AdminCutCharges> {
  List<Map<String, dynamic>>? _orders;
  bool _loading = true, _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final raw = await widget.rpc('admin_marketplace_cut_charges_v1', {'p_cut_id': widget.cutId});
      if (raw is! Map || raw['orders'] is! List) throw const FormatException('Respuesta sin datos.');
      if (mounted) {
        setState(() {
          _orders = _rows(raw['orders']);
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = !_missing(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LinearProgressIndicator();
    final orders = _orders;
    if (orders != null && orders.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: AdminCutBreakdown(
          orders: orders,
          express: widget.express,
          currency: widget.currency,
          carriedIn: widget.carriedIn,
          amount: widget.amount,
        ),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      widget.fallback,
      if (_failed) _Retry('No se pudo cargar el desglose.', _load),
    ]);
  }
}
