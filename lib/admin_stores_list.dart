import 'package:flutter/material.dart';

import 'admin_module_ui.dart';
import 'admin_people_board.dart';
import 'admin_services_dialogs.dart' show SvChip, SvNote;
import 'admin_services_model.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_money.dart';
import 'core/admin_zone_clock.dart';
import 'core/supabase_client.dart';

/// Tipo del local, lo que usa de Express y si está recibiendo pedidos.
String storeKind(Map<String, dynamic> m) => m['category_key'] == 'markets' ? 'Súper' : 'Restaurante';
String storeMode(Map<String, dynamic> m) => switch (m['courier_mode']?.toString()) {
      'courier' => 'Solo repartidor',
      'both' => 'Menú + repartidor',
      _ => 'Solo menú',
    };
bool storeOpen(Map<String, dynamic> m) => m['open_override'] != false;
String storeRating(Map<String, dynamic> m) {
  final r = num.tryParse('${m['rating'] ?? ''}') ?? 0;
  return r <= 0 ? '—' : '★ ${r.toStringAsFixed(1).replaceAll('.', ',')}';
}

Widget storeIcon(Map<String, dynamic> m, [double size = 38]) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: const Color(0xFFFDE7D3), borderRadius: BorderRadius.circular(size * .29)),
      child: Icon(m['category_key'] == 'markets' ? Icons.shopping_cart_outlined : Icons.storefront_rounded,
          size: size / 2, color: const Color(0xFFC2410C)),
    );

/// Resumen de hoy en la ciudad (`admin_delivery_dashboard`, del día de la ciudad).
Future<Map<String, dynamic>> loadStoresToday(String channel, String zoneId) async {
  final now = zoneNow();
  final day = '${now.year}-${'${now.month}'.padLeft(2, '0')}-${'${now.day}'.padLeft(2, '0')}';
  final value = await supabase.rpc('admin_delivery_dashboard',
      params: {'p_zone_id': zoneId, 'p_channel': channel, 'p_from': day, 'p_to': day});
  return value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
}

/// Pedidos y venta de hoy de un local. El resumen trae los 8 con más pedidos.
(String, String) storeToday(Map<String, dynamic>? today, Object? name) {
  if (today == null) return ('—', '—');
  final orders = today['orders'] is Map ? today['orders'] as Map : const {};
  final top = orders['top_merchants'] is List ? orders['top_merchants'] as List : const [];
  final currency = '${today['currency'] ?? ''}';
  for (final t in top.whereType<Map>()) {
    if (t['name'] == name) return ('${t['orders']}', adminMoney(t['sales'], currency));
  }
  return top.length < 8 ? ('0', adminMoney(0, currency)) : ('—', '—');
}

/// Pestaña «Locales»: la lista de la ciudad con lo vendido hoy.
class AdminStoresList extends StatefulWidget {
  final String channel;
  final String? zoneId;
  final List<Map<String, dynamic>> merchants;
  final Future<void> Function() onRefresh;
  /// `null`: la cuenta no puede.
  final VoidCallback? onNew;
  final void Function(Map<String, dynamic>) onOpen, onPreview;
  final void Function(Map<String, dynamic>)? onEdit, onServices, onAccess;

  /// `null` en solo lectura: no se entra al panel del local.
  final void Function(Map<String, dynamic>)? onEnter;
  final VoidCallback? onSummary;

  /// Solicitudes de alta por aprobar (pestaña «Pendientes»); `null` mientras cargan.
  final List<Map<String, dynamic>>? applications;
  final Object? applicationsError;
  final VoidCallback? onRetryApplications;

  /// `null`: no se puede (solo lectura o sin ciudad).
  final void Function(Map<String, dynamic>)? onApprove, onReject;
  final void Function(Map<String, dynamic>)? onDocuments;

  /// Solo para pruebas.
  final Future<Map<String, dynamic>> Function()? todayLoader;

  const AdminStoresList({
    super.key,
    required this.channel,
    required this.zoneId,
    required this.merchants,
    required this.onRefresh,
    required this.onNew,
    required this.onOpen,
    required this.onEnter,
    required this.onPreview,
    required this.onEdit,
    required this.onServices,
    required this.onAccess,
    this.onSummary,
    this.applications = const [],
    this.applicationsError,
    this.onRetryApplications,
    this.onApprove,
    this.onReject,
    this.onDocuments,
    this.todayLoader,
  });

  @override
  State<AdminStoresList> createState() => _AdminStoresListState();
}

class _AdminStoresListState extends State<AdminStoresList> {
  Map<String, dynamic>? today;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.todayLoader == null && widget.zoneId == null) return;
    try {
      final v = await (widget.todayLoader?.call() ?? loadStoresToday(widget.channel, widget.zoneId!));
      if (mounted) setState(() => today = v);
    } catch (_) {
      // Sin el resumen la lista sigue: las cifras de hoy quedan en «—».
    }
  }

  Map get _orders => today?['orders'] is Map ? today!['orders'] as Map : const {};

  List<PeopleAction> _actions(Map<String, dynamic> m) => [
        if (widget.onEnter != null) PeopleAction(Icons.open_in_new_rounded, 'Entrar a su panel', () => widget.onEnter!(m)),
        if (widget.onEdit != null) PeopleAction(Icons.edit_outlined, 'Editar local', () => widget.onEdit!(m)),
        if (widget.onServices != null)
          PeopleAction(Icons.tune_rounded, 'Qué usa y tarifas', () => widget.onServices!(m)),
        if (widget.onAccess != null)
          PeopleAction(Icons.key_outlined, 'Correo y contraseña', () => widget.onAccess!(m)),
        PeopleAction(Icons.visibility_outlined, 'Vista del local (como la ve el cliente)', () => widget.onPreview(m)),
      ];

  Widget _cells(Widget name, List<Widget> cells, Widget menu) => Row(children: [
        Expanded(child: name),
        for (final (i, w) in cells.indexed)
          SizedBox(width: const [92.0, 56.0, 84.0, 116.0, 136.0][i], child: Align(alignment: Alignment.centerLeft, child: w)),
        SizedBox(width: 40, child: menu),
      ]);

  /// Fila de una solicitud: quién quiere entrar y sus botones.
  Widget _application(Map<String, dynamic> a) {
    final name = svText(a['restaurant_name']);
    final at = zoneParse(a['created_at']);
    String two(int n) => n.toString().padLeft(2, '0');
    final data = [
      'Restaurante',
      svText(a['contact_name']).isNotEmpty ? svText(a['contact_name']) : svText(a['email']),
      svText(a['phone']),
      if (at != null) '${two(at.day)}/${two(at.month)}/${at.year}',
    ].where((v) => v.isNotEmpty).join(' · ');
    final address = svText(a['address']);
    final documents = a['requirements'] is List ? (a['requirements'] as List).length : 0;
    return AdminRow(
      leading: storeIcon(const {'category_key': 'restaurants'}),
      title: name.isEmpty ? 'Local' : name,
      subtitle: address.isEmpty ? data : '$data\n$address',
      buttons: [
        if (documents > 0 && widget.onDocuments != null)
          OutlinedButton.icon(
            onPressed: () => widget.onDocuments!(a),
            icon: const Icon(Icons.description_outlined, size: 17),
            label: Text('Documentos · $documents'),
          ),
        if (widget.onReject != null)
          OutlinedButton.icon(
            onPressed: () => widget.onReject!(a),
            icon: const Icon(Icons.close_rounded, size: 17),
            label: const Text('Rechazar'),
            style: OutlinedButton.styleFrom(foregroundColor: svRed, side: const BorderSide(color: svRed)),
          ),
        if (widget.onApprove != null)
          FilledButton.icon(
            onPressed: () => widget.onApprove!(a),
            icon: const Icon(Icons.check_rounded, size: 17),
            label: const Text('Aprobar'),
          ),
      ],
    );
  }

  Widget? get _pendingPlaceholder {
    if (widget.applicationsError != null) {
      return Column(children: [
        SvNote(friendlyError(widget.applicationsError), svRed, Icons.cloud_off_rounded),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: widget.onRetryApplications,
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: const Text('Reintentar'),
        ),
      ]);
    }
    return widget.applications == null ? const PeopleSkeleton() : null;
  }

  Widget _row(BuildContext context, Map<String, dynamic> m) {
    final (orders, sales) = storeToday(today, m['name']);
    final open = storeOpen(m);
    final chip = SvChip(open ? 'Abierto' : 'Cerrado', open ? svGreen : svGray);
    final name = '${m['name'] ?? 'Local'}';
    const strong = TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: svInk);
    const soft = TextStyle(fontSize: 12, color: Color(0xFF64748B));
    return LayoutBuilder(builder: (context, box) {
      const cell = TextStyle(fontSize: 13, color: svInk);
      if (box.maxWidth < 760) {
        // `.fr.t`: nombre arriba y los datos en línea debajo.
        Widget data(String label, String value, {bool bold = false}) => Text.rich(TextSpan(children: [
              TextSpan(text: '$label ', style: soft.copyWith(fontSize: 11)),
              TextSpan(text: value, style: TextStyle(fontSize: 12.5, fontWeight: bold ? FontWeight.w800 : FontWeight.w700, color: svInk)),
            ]));
        return InkWell(
          onTap: () => widget.onOpen(m),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 11),
            // Línea entre un local y otro; el último no la lleva.
            decoration: BoxDecoration(border: AdminLastRow.of(context) ? null : const Border(bottom: BorderSide(color: Color(0xFFEDF1F6)))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                storeIcon(m),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name, style: strong),
                    Text(storeKind(m), style: soft),
                  ]),
                ),
                AdminRowMenu(_actions(m)),
              ]),
              Padding(
                padding: const EdgeInsets.only(left: 49, top: 6),
                child: Wrap(spacing: 14, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  chip,
                  data('Nota', storeRating(m)),
                  data('Hoy', '$orders pedidos'),
                  data('Vendido', sales, bold: true),
                ]),
              ),
            ]),
          ),
        );
      }
      return InkWell(
        onTap: () => widget.onOpen(m),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
              border: AdminLastRow.of(context) ? null : const Border(bottom: BorderSide(color: Color(0xFFEDF1F6)))),
          child: _cells(
            Row(children: [
              storeIcon(m),
              const SizedBox(width: 11),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name, overflow: TextOverflow.ellipsis, style: strong),
                  Text(storeKind(m), style: soft),
                ]),
              ),
            ]),
            [chip, Text(storeRating(m), style: cell), Text('$orders pedidos', style: cell), Text(sales, style: strong), Text(storeMode(m), style: soft)],
            AdminRowMenu(_actions(m)),
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final rows = widget.merchants;
    final currency = '${today?['currency'] ?? ''}';
    final kinds = {for (final m in rows) storeKind(m)};
    bool pending(Map<String, dynamic> m) => m['_application'] == true;
    bool store(Map<String, dynamic> m) => !pending(m);
    return AdminModulePage(
      summary: '${rows.length} ${rows.length == 1 ? 'local' : 'locales'}'
          '${today == null ? '' : ' · ${_orders['total'] ?? 0} pedidos hoy · ${adminMoney(_orders['sales'], currency)} vendidos'}',
      actions: [
        if (widget.onNew != null)
          FilledButton.icon(onPressed: widget.onNew, icon: const Icon(Icons.add_rounded, size: 18), label: const Text('Nuevo local')),
      ],
      onRefresh: () async {
        await widget.onRefresh();
        await _load();
      },
      children: [
        AdminBoard<Map<String, dynamic>>(
          rows: [
            for (final a in widget.applications ?? const <Map<String, dynamic>>[]) {...a, '_application': true},
            ...rows,
          ],
          searchHint: 'Buscar local',
          searchText: (m) => '${m['name'] ?? m['restaurant_name']} ${m['address']}',
          searchTab: 'all',
          tabs: [
            AdminBoardTab('pending', 'Pendientes', pending,
                empty: 'No hay locales por aprobar.', placeholder: _pendingPlaceholder, showHeader: false),
            if (kinds.contains('Restaurante'))
              AdminBoardTab('rest', 'Restaurantes', (m) => store(m) && storeKind(m) == 'Restaurante'),
            if (kinds.contains('Súper')) AdminBoardTab('super', 'Súper', (m) => store(m) && storeKind(m) == 'Súper'),
            AdminBoardTab('open', 'Abiertos', (m) => store(m) && storeOpen(m)),
            AdminBoardTab('closed', 'Cerrados', (m) => store(m) && !storeOpen(m)),
            AdminBoardTab('all', 'Todos', store),
          ],
          header: LayoutBuilder(builder: (_, box) {
            if (box.maxWidth < 760) return const SizedBox.shrink();
            const head = TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF64748B));
            return Padding(
              padding: const EdgeInsets.only(top: 14, bottom: 6),
              child: _cells(
                const Text('Local', style: head),
                [for (final t in const ['Ahora', 'Nota', 'Hoy', 'Vendido hoy', 'Qué usa']) Text(t, style: head)],
                const SizedBox(),
              ),
            );
          }),
          row: (context, m) => pending(m) ? _application(m) : _row(context, m),
          empty: 'No hay locales en esta lista.',
          emptyIcon: Icons.storefront_rounded,
        ),
        if (widget.onSummary != null)
          AdminCard(children: [
            AdminRow(
              icon: Icons.bar_chart_rounded,
              title: 'Resumen de ventas',
              subtitle: 'Ventas por día, los que más venden, envíos y cortes',
              onTap: widget.onSummary,
              last: true,
            ),
          ]),
      ],
    );
  }
}
