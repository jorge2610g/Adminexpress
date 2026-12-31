import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'admin_cut_controls.dart';
import 'admin_module_ui.dart';
import 'admin_people_board.dart';
import 'admin_services_board.dart' show loadServices;
import 'admin_services_dialogs.dart' show SvChip, SvNote;
import 'admin_services_model.dart';
import 'admin_store_access.dart';
import 'admin_stores_list.dart';
import 'business_hours.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_money.dart';
import 'core/admin_zone_clock.dart';
import 'core/supabase_client.dart';

const _portal = 'https://expressviajes.online/restaurantes/';

List<Map<String, dynamic>> _maps(Object? v) =>
    v is List ? [for (final e in v.whereType<Map>()) Map<String, dynamic>.from(e)] : [];

/// Datos de la ficha. Cada parte falla por separado y muestra su aviso.
class StoreDetailData {
  Map<String, dynamic> merchant;
  List<Map<String, dynamic>>? products;
  List<ServiceRow>? today;
  num? commission;

  /// Pedidos y venta de hoy, iguales a los de la lista.
  String orders = '—';
  String sales = '—';

  /// Quién le debe a quién para el corte; `null` si no se pudo cargar.
  List<(String, String)>? cut;

  /// Día del corte de la ciudad; sin él se supone lunes.
  CutSchedule? schedule;
  String? error;
  StoreDetailData(this.merchant, {this.products, this.today, this.commission, this.cut, this.error});
}

Future<StoreDetailData> loadStoreDetail(Map<String, dynamic> merchant, String channel, String? zoneId) async {
  final out = StoreDetailData({...merchant});
  try {
    final detail = await supabase.rpc('admin_marketplace_merchant_detail', params: {'p_merchant_id': merchant['id']});
    if (detail is Map) {
      if (detail['merchant'] is Map) out.merchant = Map<String, dynamic>.from(detail['merchant'] as Map);
      out.products = _maps(detail['products']);
    }
  } catch (e) {
    out.error = friendlyError(e);
  }
  if (zoneId == null) return out;
  try {
    final today = storeToday(await loadStoresToday(channel, zoneId), merchant['name']);
    out.orders = today.$1;
    out.sales = today.$2;
  } catch (_) {}
  try {
    final now = zoneNow();
    final since = DateTime(now.year, now.month, now.day);
    out.today = [
      for (final p in await loadServices(channel, zoneId))
        if (p['merchant_id'] == merchant['id'] && !(zoneParse(p['created_at'])?.isBefore(since) ?? true)) p,
    ];
  } catch (_) {}
  try {
    final c = await supabase.rpc('admin_marketplace_merchant_commission_get', params: {'p_merchant_id': merchant['id']});
    if (c is Map) out.commission = num.tryParse('${c['commission_percent']}');
  } catch (_) {}
  try {
    out.schedule = CutSchedule.parse(await supabase
        .rpc('admin_marketplace_cut_schedule_v1', params: {'p_zone_id': zoneId, 'p_channel': channel}));
  } catch (_) {}
  try {
    out.cut = await loadStoreCut(
        (rpc) => supabase.rpc(rpc, params: {'p_zone_id': zoneId, 'p_channel': channel}), merchant['id'],
        weekday: out.schedule?.weekday ?? 1);
  } catch (_) {}
  return out;
}

/// En Bolivia (`express_pays`) Express le paga al local y lo dice
/// `admin_express_payouts_v1`; en el resto, `open_week` es lo que el local le debe
/// a Express y `payable` lo que Express le debe al local.
Future<List<(String, String)>?> loadStoreCut(Future<dynamic> Function(String rpc) call, Object? merchantId,
    {int weekday = 1}) async {
  final payouts = await call('admin_express_payouts_v1');
  if (payouts is! Map) return null;
  if (payouts['mode'] == 'express_pays') return storeCut(payouts, merchantId);
  final settlements = await call('admin_marketplace_settlements_v1');
  return settlements is Map ? storeCut(settlements, merchantId, weekday: weekday) : null;
}

/// Las cifras del corte de un local, buscado por su id.
List<(String, String)> storeCut(Map data, Object? merchantId, {int weekday = 1}) {
  final currency = '${data['currency'] ?? ''}';
  Iterable<Map<String, dynamic>> mine(String key) => _maps(data[key]).where((r) => r['merchant_id'] == merchantId);
  num sum(Iterable<Map<String, dynamic>> rows) => rows.fold<num>(0, (a, r) => a + (num.tryParse('${r['amount']}') ?? 0));
  if (data['mode'] == 'express_pays') {
    final open = sum(mine('open'));
    return [
      (open < 0 ? 'El local le debe a Express (va sumando)' : 'Express le paga al local (va sumando)',
          adminMoney(open.abs(), currency)),
      ('Express le debe al local (por pagar)', adminMoney(sum(mine('payouts').where((r) => r['status'] == 'pending')), currency)),
    ];
  }
  return [
    ('El local le debe a Express (corte del ${cutDayName(weekday)})', adminMoney(sum(mine('open_week')), currency)),
    ('Express le debe al local', adminMoney(sum(mine('payable')), currency)),
  ];
}

/// El próximo día de corte: el que diga el servidor o, si no, el lunes siguiente.
String nextCutDay(DateTime now, [CutSchedule? schedule]) {
  final d = schedule?.nextCut ?? DateTime(now.year, now.month, now.day + 8 - now.weekday);
  final name = cutDayName(d.weekday);
  return '${name[0].toUpperCase()}${name.substring(1)} ${'${d.day}'.padLeft(2, '0')}/${'${d.month}'.padLeft(2, '0')}';
}

/// Ficha de un local. Las acciones que abren otra pantalla cierran primero la ficha.
class AdminStoreDetail extends StatefulWidget {
  final Map<String, dynamic> merchant;
  final String channel;
  final bool readOnly;
  final AdminStoreAccess access;
  final Future<StoreDetailData> Function() loader;
  final VoidCallback onEnter, onEdit, onServices, onAccess, onBanner, onPreview;
  final void Function(String orderId)? onOpenOrder;

  const AdminStoreDetail({
    super.key,
    required this.merchant,
    required this.channel,
    this.readOnly = false,
    this.access = AdminStoreAccess.full,
    required this.loader,
    required this.onEnter,
    required this.onEdit,
    required this.onServices,
    required this.onAccess,
    required this.onBanner,
    required this.onPreview,
    this.onOpenOrder,
  });

  @override
  State<AdminStoreDetail> createState() => _AdminStoreDetailState();
}

class _AdminStoreDetailState extends State<AdminStoreDetail> {
  StoreDetailData? data;
  String tab = 'today';
  bool busy = false;

  Map<String, dynamic> get m => data?.merchant ?? widget.merchant;

  bool get _canEdit => !widget.readOnly && widget.access.edit;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await widget.loader();
    if (mounted) setState(() => data = v);
  }

  Future<void> _write(String rpc, Map<String, dynamic> params) async {
    if (!_canEdit || busy) return;
    setState(() => busy = true);
    try {
      await supabase.rpc(rpc, params: params);
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _sponsored(bool value) => _write('admin_marketplace_update_merchant_v2', {
        'p_merchant_id': m['id'],
        'p_business_hours': m['business_hours'] ?? {},
        'p_open_override': m['open_override'],
        'p_minimum_order': m['minimum_order'] ?? 0,
        'p_is_sponsored': value,
        'p_tags': m['tags'] ?? const [],
      });

  void _featured(Map<String, dynamic> p, bool value) => _write('admin_marketplace_update_product_v2', {
        'p_product_id': p['id'],
        'p_menu_section_id': p['menu_section_id'],
        'p_compare_at_price': p['compare_at_price'],
        'p_promo_price': p['promo_price'],
        'p_promo_label': p['promo_label'] ?? '',
        'p_promo_start_at': p['promo_start_at'],
        'p_promo_end_at': p['promo_end_at'],
        'p_is_sponsored': p['is_sponsored'] == true,
        'p_is_featured': value,
        'p_tags': p['tags'] ?? const [],
      });

  Widget _today() {
    final rows = data!.today;
    if (rows == null) return const PeopleEmpty('No se pudieron cargar los pedidos de hoy.');
    if (rows.isEmpty) return const PeopleEmpty('Sin pedidos hoy.');
    return Column(children: [
      for (final p in rows)
        AdminRow(
          icon: Icons.receipt_long_outlined,
          title: '#${svText(p['ref'])} · ${svText(p['customer_name'])}',
          subtitle: serviceTo(p),
          badge: SvChip(serviceState(p).$1, serviceState(p).$2),
          value: Text(adminMoney(p['total'], svText(p['currency'])), style: const TextStyle(fontWeight: FontWeight.w800)),
          onTap: widget.onOpenOrder == null ? null : () => widget.onOpenOrder!(svText(p['id'])),
        ),
    ]);
  }

  Widget _menu() {
    final products = data!.products;
    if (products == null) return const PeopleEmpty('No se pudo cargar el menú.');
    final noPhoto = products.where((p) => svText(p['image_url']).isEmpty).length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AdminFigures([
        ('Productos', '${products.length}', null),
        ('Destacados', '${products.where((p) => p['is_featured'] == true).length}', null),
        ('Sin foto', '$noPhoto', noPhoto > 0 ? svAmber : null),
      ], inCard: true),
      for (final p in products)
        AdminRow(
          icon: Icons.restaurant_menu_outlined,
          title: svText(p['name']),
          subtitle: adminMoney(p['price'], svText(p['currency_code'])),
          chips: [SvChip(p['active'] == false ? 'No disponible' : 'Disponible', p['active'] == false ? svGray : svGreen)],
          buttons: [
            IconButton(
              tooltip: p['is_featured'] == true ? 'Quitar de destacados' : 'Destacar producto',
              icon: Icon(p['is_featured'] == true ? Icons.star_rounded : Icons.star_border_rounded, color: svAmber),
              onPressed: !_canEdit || busy ? null : () => _featured(p, p['is_featured'] != true),
            ),
          ],
        ),
      const SizedBox(height: 10),
      const SvNote('El menú se cambia desde el panel del local.', svGray, Icons.info_outline_rounded),
    ]);
  }

  Widget _money() => AdminInfoGrid([
        ('Comisión', data!.commission == null ? '—' : '${data!.commission} %'),
        ('Próximo corte', nextCutDay(zoneNow(), data!.schedule)),
        ...data!.cut ?? [('Corte del ${cutDayName(data!.schedule?.weekday ?? 1)}', '—')],
      ]);

  Widget _hours() {
    final hours = parseBusinessHours(m['business_hours']);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (businessHoursEmpty(m['business_hours']))
        const PeopleEmpty('El local no cargó su horario.')
      else
        for (final day in businessHourDayKeys)
          AdminRow(
            icon: Icons.schedule_rounded,
            title: businessHourDayNames[day]!,
            subtitle: hours[day]!.isEmpty ? 'Cerrado' : hours[day]!.map((r) => '${r.from} – ${r.to}').join(' · '),
          ),
      const SizedBox(height: 8),
      TextButton.icon(
        onPressed: () => launchUrl(Uri.parse(_portal), webOnlyWindowName: '_blank'),
        icon: const Icon(Icons.open_in_new_rounded, size: 17),
        label: const Text('Abrir el portal de propietarios'),
      ),
    ]);
  }

  Widget _button(IconData icon, String label, VoidCallback? onTap) =>
      OutlinedButton.icon(onPressed: onTap, icon: Icon(icon, size: 17), label: Text(label));

  @override
  Widget build(BuildContext context) {
    final d = data;
    final open = storeOpen(m);
    return AlertDialog(
      insetPadding: const EdgeInsets.all(14),
      titlePadding: adminTitlePadding(context), title: AdminDialogHeader(child: Row(children: [
        storeIcon(m),
        const SizedBox(width: 11),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(svText(m['name']), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            Text(storeKind(m), style: const TextStyle(fontSize: 13, color: Color(0xFF64748B))),
          ]),
        ),
      ])),
      content: SizedBox(
        width: 820,
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              SvChip(open ? 'Abierto' : 'Cerrado', open ? svGreen : svGray),
              SvChip(storeMode(m), svBlue),
              FilterChip(
                label: const Text('Destacado en la app'),
                selected: m['is_sponsored'] == true,
                onSelected: !_canEdit || busy || d == null ? null : _sponsored,
              ),
              AdminRowMenu([PeopleAction(Icons.visibility_outlined, 'Vista del local (como la ve el cliente)', widget.onPreview)]),
            ]),
            const SizedBox(height: 12),
            AdminFigures([
              ('Hoy', d?.orders ?? '—', null),
              ('Vendido hoy', d?.sales ?? '—', null),
              ('Nota', storeRating(m).replaceFirst('★ ', ''), null),
            ], inCard: true),
            CountTabs(
              tabs: const [('today', 'Hoy', null), ('menu', 'Menú', null), ('money', 'Dinero', null), ('hours', 'Horario', null)],
              value: tab,
              onChanged: (v) => setState(() => tab = v),
            ),
            const SizedBox(height: 10),
            if (d == null)
              const PeopleSkeleton()
            else ...[
              if (d.error != null) SvNote(d.error!, svRed, Icons.cloud_off_rounded),
              switch (tab) { 'menu' => _menu(), 'money' => _money(), 'hours' => _hours(), _ => _today() },
            ],
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (widget.access.edit) ...[
                _button(Icons.edit_outlined, 'Editar local', widget.onEdit),
                _button(Icons.tune_rounded, 'Qué usa y tarifas', widget.onServices),
              ],
              if (!widget.access.operator) _button(Icons.key_outlined, 'Correo y contraseña', widget.onAccess),
              if (widget.access.edit)
                _button(Icons.campaign_outlined, 'Crear banner', widget.readOnly ? null : widget.onBanner),
            ]),
            if (widget.readOnly)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Solo lectura: no puedes entrar al panel ni cambiar destacados o banners.', style: TextStyle(fontSize: 12.5)),
              ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar')),
        if (!widget.access.operator) ...[
          const Text('Acceso temporal de 30 min · queda registrado', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
          FilledButton.icon(
            onPressed: widget.readOnly ? null : widget.onEnter,
            icon: const Icon(Icons.open_in_new_rounded, size: 17),
            label: const Text('Entrar a su panel'),
          ),
        ],
      ],
    );
  }
}
