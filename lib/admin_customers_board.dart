import 'package:flutter/material.dart';

import 'admin_module_ui.dart';
import 'admin_people_board.dart';
import 'admin_services_dialogs.dart';
import 'admin_services_model.dart';
import 'core/admin_money.dart';
import 'core/admin_zone_clock.dart';
import 'core/supabase_client.dart';

// Clientes: quién pide, cuánto y si le llegan los avisos. Las listas y cantidades las calcula el servidor.

const customerTabs = [
  ('todos', 'Todos'),
  ('frecuentes', 'Frecuentes'),
  ('nuevos', 'Nuevos'),
  ('sin_pedir', 'Sin pedir'),
  ('sin_avisos', 'Sin avisos'),
  ('con_deuda', 'Con deuda'),
  ('por_activar', 'Por activar'),
  ('suspendidos', 'Suspendidos'),
  ('bloqueados', 'Bloqueados'),
];

(String, Color) customerStatus(Object? status) => switch (svText(status)) {
      'suspended' => ('Suspendida', svRed),
      'blocked' => ('Bloqueada', svRed),
      'pending' => ('Por activar', svAmber),
      'rejected' => ('Rechazada', svRed),
      _ => ('Activa', svGreen),
    };

/// «Hoy», «Ayer», la fecha o «Nunca».
String customerLastOrder(Object? raw, [DateTime? now]) {
  final at = serviceDate(raw);
  if (at == null) return 'Nunca';
  final n = now ?? zoneNow();
  final days = DateTime.utc(n.year, n.month, n.day).difference(DateTime.utc(at.year, at.month, at.day)).inDays;
  String two(int v) => v.toString().padLeft(2, '0');
  return days == 0 ? 'Hoy' : days == 1 ? 'Ayer' : '${two(at.day)}/${two(at.month)}/${at.year}';
}

/// Suspender o bloquear pide confirmar.
Future<void> confirmCustomerStatus(BuildContext context, String name, String status, Future<void> Function() run) async {
  final block = status == 'blocked';
  if (await adminConfirm(context,
      title: '${block ? 'Bloquear' : 'Suspender'} a $name',
      text: 'La cuenta queda ${block ? 'bloqueada' : 'suspendida'} hasta que la vuelvas a activar.',
      action: block ? 'Bloquear' : 'Suspender',
      danger: true)) {
    await run();
  }
}

class AdminCustomersBoard extends StatelessWidget {
  final String channel;
  final String zoneId;
  final String zoneName;
  final int revision;
  final bool showMoney;
  final Future<void> Function(String id)? onOpen;
  final Future<void> Function(String id, String status)? onStatus;
  final VoidCallback? onSettings;
  final VoidCallback? onCreate;
  final Future<void> Function()? onExport;
  final PeopleLoader? loader;

  const AdminCustomersBoard({
    super.key,
    required this.channel,
    required this.zoneId,
    required this.zoneName,
    this.revision = 0,
    required this.showMoney,
    this.onOpen,
    this.onStatus,
    this.onSettings,
    this.onCreate,
    this.onExport,
    this.loader,
  });

  Future<Map<String, dynamic>> _load(String search, String tab, int limit, int offset) async {
    // Sin ciudad no se pide nada.
    if (zoneId.isEmpty) return const {'rows': [], 'counts': {}};
    return Map<String, dynamic>.from(await supabase.rpc('admin_customers_board_v1', params: {
      'p_channel': channel, 'p_zone_id': zoneId, 'p_search': search.isEmpty ? null : search, 'p_tab': tab, 'p_limit': limit, 'p_offset': offset,
    }) as Map);
  }

  static String _name(Map r) => svText(r['full_name']).isNotEmpty
      ? svText(r['full_name'])
      : svText(r['email']).isNotEmpty ? svText(r['email']) : 'Sin nombre';

  static String _phone(Map r) => svText(r['phone']).isEmpty ? 'Sin teléfono' : svText(r['phone']);

  static Widget _bold(String text, [Color color = svInk]) =>
      Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: color));

  Widget _person(ServiceRow r, [List<Widget> below = const []]) => PersonName(
        name: _name(r),
        detail: _phone(r),
        below: below,
        badge: r['push_active'] == true
            ? null
            : const Tooltip(message: 'Sin avisos', child: Icon(Icons.notifications_off_outlined, size: 15, color: svAmber)),
      );

  Widget _balance(ServiceRow r, Map<String, dynamic> data) => _bold(adminMoney(r['balance'], svText(data['currency_code'])),
      (num.tryParse(svText(r['balance'])) ?? 0) < 0 ? svRed : svInk);

  Widget _rating(ServiceRow r) => RatingText(r['rating'], none: (r['rating_count'] ?? 0) == 0);

  Widget _status(ServiceRow r) {
    final (label, color) = customerStatus(r['account_status']);
    return SvChip(label, color);
  }

  Widget _narrow(ServiceRow r, Map<String, dynamic> data) {
    Widget pair(String label, Widget value) => Row(mainAxisSize: MainAxisSize.min, children: [
          Text('$label ', style: const TextStyle(fontSize: 12, color: svGray)),
          value,
        ]);
    return _person(r, [
      const SizedBox(height: 6),
      Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        pair('Pedidos', _bold('${r['orders'] ?? 0}')),
        pair('Nota', _rating(r)),
        if (data['money'] == true) pair('Saldo', _balance(r, data)),
        pair('Último', _bold(customerLastOrder(r['last_order_at']))),
        _status(r),
      ]),
    ]);
  }

  List<PeopleAction> _actions(BuildContext context, ServiceRow r) {
    final id = svText(r['user_id']), status = svText(r['account_status']);
    void danger(String to) => confirmCustomerStatus(context, _name(r), to, () => onStatus!(id, to));
    return [
      if (onOpen != null) PeopleAction(Icons.open_in_new_rounded, 'Abrir ficha', () => onOpen!(id)),
      if (personPhoneDigits(r['phone']).isNotEmpty) PeopleAction(Icons.chat_outlined, 'WhatsApp', () => openPersonWhatsApp(r['phone'])),
      if (onStatus != null) ...[
        if (status != 'active') PeopleAction(Icons.check_rounded, 'Activar', () => onStatus!(id, 'active')),
        if (status == 'active') PeopleAction(Icons.schedule_rounded, 'Suspender', () => danger('suspended')),
        if (status != 'blocked') PeopleAction(Icons.block_rounded, 'Bloquear', () => danger('blocked'), danger: true),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) => AdminPeopleBoard(
        title: '',
        subtitle: (d) => '${d['counts']?['todos'] ?? 0} en $zoneName · ${d['counts']?['nuevos'] ?? 0} nuevos en 30 días',
        headerActions: [
          if (onSettings != null) OutlinedButton.icon(onPressed: onSettings, icon: const Icon(Icons.tune_rounded, size: 18), label: const Text('Ajustes')),
          if (onCreate != null) FilledButton.icon(onPressed: onCreate, icon: const Icon(Icons.person_add_alt_1, size: 18), label: const Text('Crear cuenta')),
        ],
        searchHint: 'Buscar por nombre, teléfono o correo',
        tabs: [for (final t in customerTabs) if (showMoney || t.$1 != 'con_deuda') t],
        hiddenWhenEmpty: const {'por_activar'},
        tabNotes: const {'sin_avisos': 'No les llegan notificaciones: no abrieron la app o no dieron permiso.'},
        empty: 'No hay clientes en esta lista.',
        loader: loader ?? _load,
        revision: revision,
        onOpen: onOpen == null ? null : (r) => onOpen!(svText(r['user_id'])),
        onExport: onExport,
        actions: (r) => _actions(context, r),
        narrowRow: _narrow,
        columns: [
          PeopleColumn('Cliente', 0, (r, _) => _person(r)),
          PeopleColumn('Pedidos', 86, (r, _) => _bold('${r['orders'] ?? 0}')),
          PeopleColumn('Nota', 76, (r, _) => _rating(r)),
          if (showMoney) PeopleColumn('Saldo', 110, _balance),
          PeopleColumn('Último', 100, (r, _) => Text(customerLastOrder(r['last_order_at']), style: const TextStyle(fontSize: 13, color: svInk))),
          PeopleColumn('Cuenta', 110, (r, _) => _status(r)),
        ],
      );
}
