import 'package:flutter/material.dart';

import 'admin_image_upload_field.dart';
import 'admin_module_ui.dart';
import 'admin_people_board.dart';
import 'admin_services_board.dart' show loadZoneServices;
import 'admin_services_dialogs.dart' show SvNote;
import 'admin_services_model.dart';
import 'banner_date_row.dart';
import 'core/admin_controls.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_ui.dart';
import 'core/admin_zone_clock.dart';
import 'core/supabase_client.dart';

// «Portada y categorías › General»: las secciones que van debajo del mapa en el inicio con
// Restaurante o Súper activo. El servidor las guarda enteras, por ciudad y entorno.

const _services = {'restaurants': 'Restaurante', 'markets': 'Súper'};
const _kinds = {'categories': 'Categorías', 'merchants': 'Locales', 'products': 'Productos'};
const _merchantRules = {
  'rating': 'Mejor calificados',
  'nearest': 'Más cercanos',
  'popular': 'Más pedidos',
  'manual': 'Elegidos a mano',
};
const _productRules = {
  'deals': 'Con descuento',
  'popular': 'Más pedidos',
  'lowest_price': 'Menor precio',
  'manual': 'Elegidos a mano',
};

typedef HomeRpc = Future<dynamic> Function(String name, Map<String, dynamic> params);

List<Map<String, dynamic>> _maps(Object? value) =>
    value is List ? [for (final v in value.whereType<Map>()) Map<String, dynamic>.from(v)] : [];

List<String> _ids(Object? value) => value is List ? [for (final v in value) '$v'] : [];

IconData homeSectionIcon(Map<String, dynamic> s) {
  final markets = s['service_key'] == 'markets';
  return switch (s['kind']) {
    'categories' => markets ? Icons.category_outlined : Icons.restaurant_menu_outlined,
    'merchants' => markets ? Icons.shopping_cart_outlined : Icons.restaurant_rounded,
    'products' => markets ? Icons.local_offer_outlined : Icons.percent,
    _ => Icons.campaign_outlined,
  };
}

/// Qué muestra la sección, en una línea.
String homeSectionDetail(Map<String, dynamic> s, List<Map<String, dynamic>> merchants) {
  if (s['active'] != true) return 'Oculta en la app';
  final rule = '${s['rule']}';
  switch (s['kind']) {
    case 'categories':
      return 'Categorías de ${_services[s['service_key']] ?? ''}';
    case 'merchants':
      return 'Locales · ${rule == 'nearest' ? 'los más cercanos' : (_merchantRules[rule] ?? rule).toLowerCase()}';
    case 'products':
      return 'Productos · ${(_productRules[rule] ?? rule).toLowerCase()}';
  }
  final banners = _maps(s['banners']);
  if (banners.isEmpty) return 'Sin banners: no se ve en la app';
  final shown = [
    for (final b in banners)
      for (final m in merchants)
        if (m['id'] == b['merchant_id']) m,
  ];
  final count = banners.length == 1 ? '1 banner' : '${banners.length} banners';
  if (shown.isEmpty) return '$count · aviso de Express';
  if (banners.length == 1) return '$count · ${shown.first['name']}';
  final kinds = {for (final m in shown) m['category_key']};
  return '$count · ${[for (final e in _services.entries) if (kinds.contains(e.key)) e.value].join(' y ')}';
}

class AdminHomeSections extends StatefulWidget {
  final String channel;
  final String? zoneId;

  /// Locales de la ciudad (los de `admin_marketplace_state_scoped`).
  final List<Map<String, dynamic>> merchants;
  final bool readOnly;

  /// Operador: solo cambia las secciones de Restaurante o Súper.
  final bool storesOnly;

  /// Cambia cuando se actualiza la pantalla: vuelve a cargar las secciones.
  final int revision;

  /// Solo para pruebas.
  final HomeRpc? rpc;
  final Future<Set<String>> Function()? servicesLoader;

  const AdminHomeSections({
    super.key,
    required this.channel,
    required this.zoneId,
    required this.merchants,
    this.readOnly = false,
    this.storesOnly = false,
    this.revision = 0,
    this.rpc,
    this.servicesLoader,
  });

  @override
  State<AdminHomeSections> createState() => _AdminHomeSectionsState();
}

class _AdminHomeSectionsState extends State<AdminHomeSections> {
  List<Map<String, dynamic>>? rows;
  Object? error;
  /// Con Restaurante o Súper, más Viajes o Envíos, hay inicio; sin estos la app abre la portada.
  bool shown = false;
  int request = 0;

  /// Los cambios de orden y de encendido se envían de uno en uno, en el orden en que se tocan.
  Future<void> queue = Future.value();

  bool get _hasZone => widget.zoneId?.isNotEmpty ?? false;

  Future<dynamic> _rpc(String name, Map<String, dynamic> params) =>
      widget.rpc?.call(name, params) ?? supabase.rpc(name, params: params);

  Map<String, dynamic> get _scope => {'p_channel': widget.channel, 'p_zone_id': widget.zoneId};

  List<Map<String, dynamic>> get _cityMerchants => [
        for (final m in widget.merchants)
          if (_services.containsKey(m['category_key']) && (m['zone_id'] == null || m['zone_id'] == widget.zoneId)) m,
      ];

  @override
  void initState() {
    super.initState();
    if (!_hasZone) return;
    _load();
    _loadServices();
  }

  @override
  void didUpdateWidget(AdminHomeSections old) {
    super.didUpdateWidget(old);
    if (old.zoneId == widget.zoneId && old.channel == widget.channel) {
      if (old.revision != widget.revision && _hasZone) _load();
      return;
    }
    rows = null;
    error = null;
    shown = false;
    request++;
    if (!_hasZone) return;
    _load();
    _loadServices();
  }

  Future<void> _loadServices() async {
    final zone = widget.zoneId!, channel = widget.channel;
    try {
      final active = await (widget.servicesLoader?.call() ?? loadZoneServices(channel, zone));
      if (mounted && zone == widget.zoneId && channel == widget.channel) {
        setState(() => shown = (active.contains('rest') || active.contains('super')) &&
             (active.contains('viaje') || active.contains('envio')));
      }
    } catch (_) {
      // Sin ese dato se muestra el texto general.
    }
  }

  Future<void> _load() async {
    final mine = ++request;
    try {
      final value = await _rpc('admin_home_sections_list', _scope);
      if (mounted && mine == request) {
        setState(() {
          rows = _maps(value);
          error = null;
        });
      }
    } catch (e) {
      if (mounted && mine == request) setState(() => error = e);
    }
  }

  /// Siempre la sección completa: apagarla no borra sus banners ni sus elegidos.
  Map<String, dynamic> _params(Map<String, dynamic> s) => {
        'p_id': s['id'],
        ..._scope,
        'p_kind': s['kind'],
        'p_service_key': s['service_key'],
        'p_rule': s['rule'],
        'p_title': s['title'],
        'p_subtitle': s['subtitle'],
        'p_item_ids': _ids(s['item_ids']),
        'p_banners': _maps(s['banners']),
        'p_active': s['active'] == true,
      };

  /// Guarda desde una ventana. Devuelve el mensaje de error, o `null` si se guardó.
  Future<String?> _save(Map<String, dynamic> section) async {
    try {
      final id = await _rpc('admin_home_section_save', _params(section));
      section['id'] ??= id;
      await _load();
      return null;
    } catch (e) {
      return friendlyError(e);
    }
  }

  Future<String?> _delete(Map<String, dynamic> section) async {
    try {
      await _rpc('admin_home_section_delete', {..._scope, 'p_id': section['id']});
      await _load();
      return null;
    } catch (e) {
      return friendlyError(e);
    }
  }

  /// Se ve al instante; si el servidor no lo acepta, vuelve atrás y se avisa.
  void _apply(List<Map<String, dynamic>> next, Future<void> Function() send) {
    final before = rows!;
    setState(() {
      rows = next;
      // Una carga en camino traería lo de antes.
      request++;
    });
    queue = queue.then((_) async {
      try {
        await send();
      } catch (e) {
        if (!mounted) return;
        setState(() => rows = before);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('No se pudo guardar: ${friendlyError(e)}')));
        await _load();
      }
    });
  }

  void _move(int i, int delta) {
    final next = [...rows!];
    next.insert(i + delta, next.removeAt(i));
    final ids = [for (final s in next) s['id']];
    _apply(next, () async => _rpc('admin_home_sections_order', {..._scope, 'p_ids': ids}));
  }

  void _toggle(int i, bool value) {
    final next = [...rows!];
    next[i] = {...next[i], 'active': value};
    final params = _params(next[i]);
    _apply(next, () async => _rpc('admin_home_section_save', params));
  }

  Future<void> _dialog(Widget dialog) =>
      showDialog<void>(context: context, barrierDismissible: false, builder: (_) => dialog);

  void _edit(Map<String, dynamic> s) {
    if (s['kind'] == 'banners') {
      _dialog(_BannersDialog(
        section: {...s},
        merchants: _cityMerchants,
        onSave: _save,
        onDelete: _delete,
      ));
    } else {
      _openSection({...s});
    }
  }

  void _openSection(Map<String, dynamic> section) => _dialog(_SectionDialog(
        section: section,
        merchants: _cityMerchants,
        rpc: _rpc,
        onSave: _save,
        onDelete: _delete,
      ));

  void _add(String kind) {
    if (kind == 'banners') {
      _dialog(_BannerDialog(
        banner: null,
        merchants: _cityMerchants,
        onSave: (banner) => _save({
          'id': null,
          'kind': 'banners',
          'service_key': null,
          'rule': 'all',
          'title': 'Banner publicitario',
          'banners': [banner],
          'active': true,
        }),
      ));
      return;
    }
    _openSection({
      'id': null,
      'kind': kind,
      'service_key': 'restaurants',
      'rule': kind == 'merchants' ? 'rating' : kind == 'products' ? 'deals' : 'all',
      'title': '',
      'active': true,
    });
  }

  /// Puede cambiar esta sección (los banners y lo de otros servicios son del principal).
  bool _editable(Map<String, dynamic> s) =>
      !widget.readOnly && (!widget.storesOnly || (s['kind'] != 'banners' && _services.containsKey(s['service_key'])));

  Widget _row(int i, bool narrow) {
    final s = rows![i], on = s['active'] == true, title = '${s['title'] ?? ''}';
    final editable = _editable(s);
    // Una sección que no se puede cambiar tampoco se salta: no se mueve de su puesto.
    final up = i > 0 && _editable(rows![i - 1]), down = i < rows!.length - 1 && _editable(rows![i + 1]);
    Widget button(IconData icon, String tooltip, VoidCallback? onPressed) => IconButton(
        tooltip: tooltip, visualDensity: VisualDensity.compact, icon: Icon(icon, size: 18), onPressed: onPressed);
    return AdminRow(
      key: ValueKey('home-${s['id']}'),
      leading: Opacity(
        opacity: on ? 1 : .45,
        child: AdminIconTile(
            icon: homeSectionIcon(s), color: adminUiBlue, background: adminUiBlue.withValues(alpha: .1), size: 38),
      ),
      title: title,
      subtitle: homeSectionDetail(s, widget.merchants),
      value: Row(mainAxisSize: MainAxisSize.min, children: [
        if (editable)
          if (narrow)
            AdminRowMenu([
              if (up) PeopleAction(Icons.arrow_upward_rounded, 'Subir', () => _move(i, -1)),
              if (down) PeopleAction(Icons.arrow_downward_rounded, 'Bajar', () => _move(i, 1)),
              PeopleAction(Icons.edit_outlined, 'Editar', () => _edit(s)),
            ])
          else ...[
            button(Icons.arrow_upward_rounded, 'Subir $title', up ? () => _move(i, -1) : null),
            button(Icons.arrow_downward_rounded, 'Bajar $title', down ? () => _move(i, 1) : null),
            button(Icons.edit_outlined, 'Editar $title', () => _edit(s)),
          ],
        Semantics(
          label: 'Mostrar $title',
          child: AdminSwitch(
            key: ValueKey('home-on-${s['id']}'),
            value: on,
            onChanged: editable ? (v) => _toggle(i, v) : null,
          ),
        ),
      ]),
      onTap: editable ? () => _edit(s) : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_hasZone) {
      return const AdminCard(children: [Text('Elige una ciudad para ver el inicio de la app.')]);
    }
    final narrow = adminNarrow(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (shown)
        const SvNote(
            'El cliente ve estas secciones al bajar en el inicio: solo las de Restaurante o Súper, según cuál esté activo.',
            svBlue,
            Icons.info_outline_rounded)
      else
        const SvNote(
            'Se ve cuando Restaurante o Súper está activo junto con Viajes o Envíos. Puedes dejarlo listo desde ahora.',
            svAmber,
            Icons.info_outline_rounded),
      const SizedBox(height: 14),
      AdminCard(
        title: 'Inicio de la app',
        subtitle: 'Debajo del mapa, en este orden.',
        trailing: widget.readOnly
            ? null
            : PopupMenuButton<String>(
                tooltip: 'Agregar',
                enabled: rows != null,
                onSelected: _add,
                itemBuilder: (_) => [
                  if (!widget.storesOnly) const PopupMenuItem(value: 'banners', child: Text('Banner')),
                  for (final k in _kinds.entries) PopupMenuItem(value: k.key, child: Text(k.value)),
                ],
                child: IgnorePointer(
                  child: OutlinedButton.icon(
                      onPressed: () {}, icon: const Icon(Icons.add_rounded, size: 18), label: const Text('Agregar')),
                ),
              ),
        children: [
          if (error != null) ...[
            SvNote(friendlyError(error), svRed, Icons.cloud_off_rounded),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                  onPressed: _load, icon: const Icon(Icons.refresh_rounded), label: const Text('Reintentar')),
            ),
          ],
          if (rows == null && error == null) const PeopleSkeleton(),
          if (rows != null)
            for (var i = 0; i < rows!.length; i++) _row(i, narrow),
          if (rows != null && rows!.isEmpty) const Text('Todavía no hay secciones.'),
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: Text(
                'Una sección sin datos no aparece: por ejemplo, «Ofertas del súper» cuando no hay descuentos.',
                style: TextStyle(fontSize: 12, color: adminUiMuted)),
          ),
        ],
      ),
    ]);
  }
}

Widget _error(String? message) =>
    message == null ? const SizedBox.shrink() : SvNote(message, svRed, Icons.error_outline_rounded);

Future<bool> _confirmDelete(BuildContext context, String title, String text) =>
    adminConfirm(context, title: title, text: text, action: 'Eliminar', danger: true);

/// Editar o crear una sección de categorías, locales o productos.
class _SectionDialog extends StatefulWidget {
  final Map<String, dynamic> section;
  final List<Map<String, dynamic>> merchants;
  final HomeRpc rpc;
  final Future<String?> Function(Map<String, dynamic>) onSave, onDelete;
  const _SectionDialog({
    required this.section,
    required this.merchants,
    required this.rpc,
    required this.onSave,
    required this.onDelete,
  });

  @override
  State<_SectionDialog> createState() => _SectionDialogState();
}

class _SectionDialogState extends State<_SectionDialog> {
  late final title = TextEditingController(text: svText(widget.section['title']));
  late final subtitle = TextEditingController(text: svText(widget.section['subtitle']));
  late String kind = '${widget.section['kind']}';
  late String service = '${widget.section['service_key']}';
  late String rule = '${widget.section['rule']}';
  late List<String> items = _ids(widget.section['item_ids']);
  String? message;
  bool busy = false;

  Map<String, String> get _rules => kind == 'merchants' ? _merchantRules : _productRules;

  @override
  void dispose() {
    title.dispose();
    subtitle.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> get _serviceMerchants =>
      [for (final m in widget.merchants) if (m['category_key'] == service) m];

  Future<List<(String, String, String)>> _options() async {
    if (kind == 'merchants') {
      return [for (final m in _serviceMerchants) ('${m['id']}', svText(m['name']), '')];
    }
    // Los productos solo se piden al abrir el selector: el menú de cada local del servicio.
    final menus = await Future.wait([
      for (final m in _serviceMerchants) widget.rpc('admin_marketplace_merchant_detail', {'p_merchant_id': m['id']}),
    ]);
    return [
      for (final (i, menu) in menus.indexed)
        for (final p in _maps(menu is Map ? menu['products'] : null))
          if (p['active'] != false || items.contains('${p['id']}'))
            ('${p['id']}', svText(p['name']), svText(_serviceMerchants[i]['name'])),
    ];
  }

  Future<void> _pick() async {
    final chosen = await showDialog<List<String>>(
      context: context,
      builder: (_) => _PickerDialog(
        title: kind == 'merchants' ? 'Elegir locales' : 'Elegir productos',
        load: _options,
        chosen: items,
      ),
    );
    if (chosen != null && mounted) setState(() => items = chosen);
  }

  Future<void> _run(Future<String?> Function() action) async {
    setState(() {
      busy = true;
      message = null;
    });
    final failed = await action();
    if (!mounted) return;
    if (failed == null) {
      Navigator.pop(context);
    } else {
      setState(() {
        busy = false;
        message = failed;
      });
    }
  }

  void _submit() {
    final manual = kind != 'categories' && rule == 'manual';
    if (title.text.trim().isEmpty) {
      setState(() => message = 'Escribe el título.');
    } else if (manual && items.isEmpty) {
      setState(() => message = kind == 'merchants' ? 'Elige al menos un local.' : 'Elige al menos un producto.');
    } else {
      _run(() => widget.onSave({
            ...widget.section,
            'kind': kind,
            'service_key': service,
            'rule': kind == 'categories' ? 'all' : rule,
            'title': title.text.trim(),
            'subtitle': subtitle.text.trim(),
            'item_ids': manual ? items : <String>[],
            'banners': const [],
          }));
    }
  }

  Future<void> _remove() async {
    if (!await _confirmDelete(context, 'Eliminar sección', '«${widget.section['title']}» deja de verse en el inicio.')) {
      return;
    }
    if (mounted) await _run(() => widget.onDelete(widget.section));
  }

  Widget _choice(String label, String value, Map<String, String> options, ValueChanged<String> onChanged) =>
      DropdownButtonFormField<String>(
        key: ValueKey('$label-$kind'),
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [for (final o in options.entries) DropdownMenuItem(value: o.key, child: Text(o.value))],
        onChanged: (v) => setState(() {
          if (v != null) onChanged(v);
        }),
      );

  @override
  Widget build(BuildContext context) {
    final isNew = widget.section['id'] == null;
    return AlertDialog(
      titlePadding: adminTitlePadding(context),
      title: AdminDialogHeader(busy: busy, child: Text(isNew ? 'Nueva sección' : 'Editar sección')),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            AdminFields([
              TextField(controller: title, decoration: const InputDecoration(labelText: 'Título')),
              TextField(controller: subtitle, decoration: const InputDecoration(labelText: 'Texto pequeño')),
              _choice('Servicio', service, _services, (v) {
                if (v != service) items = [];
                service = v;
              }),
              _choice('Qué muestra', kind, _kinds, (v) {
                if (v == kind) return;
                kind = v;
                items = [];
                rule = v == 'merchants' ? 'rating' : v == 'products' ? 'deals' : 'all';
              }),
              if (kind != 'categories') _choice('Cuáles', rule, _rules, (v) => rule = v),
            ]),
            if (kind != 'categories' && rule == 'manual') ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: busy ? null : _pick,
                icon: const Icon(Icons.checklist_rounded, size: 18),
                label: Text('${kind == 'merchants' ? 'Elegir locales' : 'Elegir productos'} (${items.length})'),
              ),
            ],
            const SvNote('«Ver todo» lleva a la portada de ese servicio.', svGray, Icons.info_outline_rounded),
            _error(message),
          ]),
        ),
      ),
      actions: [
        if (!isNew) TextButton(onPressed: busy ? null : _remove, child: const Text('Eliminar')),
        TextButton(onPressed: busy ? null : () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: busy ? null : _submit, child: const Text('Guardar')),
      ],
    );
  }
}

/// Lista con buscador y casillas. Devuelve los elegidos en el orden en que se marcaron.
class _PickerDialog extends StatefulWidget {
  final String title;
  final Future<List<(String, String, String)>> Function() load;
  final List<String> chosen;
  const _PickerDialog({required this.title, required this.load, required this.chosen});

  @override
  State<_PickerDialog> createState() => _PickerDialogState();
}

class _PickerDialogState extends State<_PickerDialog> {
  late final Future<List<(String, String, String)>> options = widget.load();
  late final chosen = [...widget.chosen];
  String query = '';

  @override
  Widget build(BuildContext context) => AlertDialog(
        titlePadding: adminTitlePadding(context),
        title: AdminDialogHeader(child: Text(widget.title)),
        content: SizedBox(
          width: 480,
          height: 420,
          child: FutureBuilder<List<(String, String, String)>>(
            future: options,
            builder: (context, snapshot) {
              if (snapshot.hasError) return SingleChildScrollView(child: _error(friendlyError(snapshot.error)));
              final all = snapshot.data;
              if (all == null) return const Center(child: CircularProgressIndicator());
              final q = query.trim().toLowerCase();
              final found = [for (final o in all) if ('${o.$2} ${o.$3}'.toLowerCase().contains(q)) o];
              return Column(children: [
                TextField(
                  decoration: const InputDecoration(labelText: 'Buscar'),
                  onChanged: (v) => setState(() => query = v),
                ),
                Expanded(
                  child: found.isEmpty
                      ? const Center(child: Text('No hay nada para elegir.'))
                      : ListView.builder(
                          itemCount: found.length,
                          itemBuilder: (_, i) {
                            final (id, name, detail) = found[i];
                            return CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              controlAffinity: ListTileControlAffinity.leading,
                              title: Text(name),
                              subtitle: detail.isEmpty ? null : Text(detail),
                              value: chosen.contains(id),
                              onChanged: (v) => setState(() => v == true ? chosen.add(id) : chosen.remove(id)),
                            );
                          },
                        ),
                ),
              ]);
            },
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, chosen), child: const Text('Listo')),
        ],
      );
}

/// Los banners de una sección: cada cambio se guarda al momento.
class _BannersDialog extends StatefulWidget {
  final Map<String, dynamic> section;
  final List<Map<String, dynamic>> merchants;
  final Future<String?> Function(Map<String, dynamic>) onSave, onDelete;
  const _BannersDialog({required this.section, required this.merchants, required this.onSave, required this.onDelete});

  @override
  State<_BannersDialog> createState() => _BannersDialogState();
}

class _BannersDialogState extends State<_BannersDialog> {
  late var section = widget.section;
  String? message;

  List<Map<String, dynamic>> get banners => _maps(section['banners']);

  Future<String?> _keep(List<Map<String, dynamic>> next) async {
    final changed = {...section, 'banners': next};
    final failed = await widget.onSave(changed);
    if (failed == null && mounted) setState(() => section = changed);
    return failed;
  }

  void _open(int? i) => showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _BannerDialog(
          banner: i == null ? null : banners[i],
          merchants: widget.merchants,
          onSave: (banner) {
            final next = banners;
            i == null ? next.add(banner) : next[i] = banner;
            return _keep(next);
          },
          onDelete: i == null ? null : () => _keep(banners..removeAt(i)),
        ),
      );

  Future<void> _remove() async {
    if (!await _confirmDelete(context, 'Eliminar sección', '«${section['title']}» y sus banners dejan de verse.')) {
      return;
    }
    final failed = await widget.onDelete(section);
    if (!mounted) return;
    failed == null ? Navigator.pop(context) : setState(() => message = failed);
  }

  String _opens(Map<String, dynamic> b) {
    if (b['merchant_id'] == null) return 'Aviso de Express';
    for (final m in widget.merchants) {
      if (m['id'] == b['merchant_id']) return 'Abre ${m['name']}';
    }
    return 'Abre un local de otra zona';
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        titlePadding: adminTitlePadding(context),
        title: AdminDialogHeader(child: Text('${section['title']}')),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final (i, b) in banners.indexed)
                AdminRow(
                  icon: Icons.campaign_outlined,
                  title: svText(b['title']),
                  subtitle: _opens(b),
                  value: IconButton(
                      tooltip: 'Editar ${svText(b['title'])}',
                      icon: const Icon(Icons.edit_outlined, size: 20),
                      onPressed: () => _open(i)),
                  onTap: () => _open(i),
                ),
              const SizedBox(height: 10),
              if (banners.length < 10)
                OutlinedButton.icon(
                  onPressed: () => _open(null),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Agregar banner'),
                ),
              const SvNote('Con varios banners, el cliente los desliza hacia el lado.', svGray, Icons.info_outline_rounded),
              _error(message),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: _remove, child: const Text('Eliminar sección')),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar')),
        ],
      );
}

class _BannerDialog extends StatefulWidget {
  final Map<String, dynamic>? banner;
  final List<Map<String, dynamic>> merchants;
  final Future<String?> Function(Map<String, dynamic>) onSave;
  final Future<String?> Function()? onDelete;
  const _BannerDialog({required this.banner, required this.merchants, required this.onSave, this.onDelete});

  @override
  State<_BannerDialog> createState() => _BannerDialogState();
}

class _BannerDialogState extends State<_BannerDialog> {
  late final title = TextEditingController(text: svText(widget.banner?['title']));
  late final cta = TextEditingController(text: svText(widget.banner?['cta_label']));
  late final image = TextEditingController(text: svText(widget.banner?['image_url']));
  late String? merchantId = widget.banner?['merchant_id']?.toString();
  late DateTime? startsAt = zoneParse(widget.banner?['starts_at']);
  late DateTime? endsAt = zoneParse(widget.banner?['ends_at']);
  String? message;
  bool busy = false;

  @override
  void dispose() {
    title.dispose();
    cta.dispose();
    image.dispose();
    super.dispose();
  }

  Future<void> _run(Future<String?> Function() action) async {
    setState(() {
      busy = true;
      message = null;
    });
    final failed = await action();
    if (!mounted) return;
    if (failed == null) {
      Navigator.pop(context);
    } else {
      setState(() {
        busy = false;
        message = failed;
      });
    }
  }

  void _submit() {
    if (title.text.trim().isEmpty) {
      setState(() => message = 'Escribe la frase del banner.');
      return;
    }
    _run(() => widget.onSave({
          'title': title.text.trim(),
          'cta_label': cta.text.trim(),
          'image_url': image.text.trim(),
          'merchant_id': merchantId,
          'starts_at': startsAt == null ? null : zoneInstant(startsAt!).toIso8601String(),
          'ends_at': endsAt == null ? null : zoneInstant(endsAt!).toIso8601String(),
        }));
  }

  Future<void> _remove() async {
    if (!await _confirmDelete(context, 'Eliminar banner', '«${widget.banner?['title']}» deja de verse en el inicio.')) {
      return;
    }
    if (mounted) await _run(widget.onDelete!);
  }

  @override
  Widget build(BuildContext context) {
    final known = merchantId == null || widget.merchants.any((m) => '${m['id']}' == merchantId);
    return AlertDialog(
      titlePadding: adminTitlePadding(context),
      title: AdminDialogHeader(busy: busy, child: Text(widget.banner == null ? 'Nuevo banner' : 'Editar banner')),
      content: SizedBox(
        width: 530,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            AdminFields([
              AdminWide(DropdownButtonFormField<String?>(
                key: const ValueKey('home-banner-merchant'),
                initialValue: merchantId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Local del anuncio',
                  helperText: 'Al tocar el anuncio se abre este local. Sin foto propia se usa la del local.',
                  helperMaxLines: 2,
                ),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('Ninguno (aviso de Express)')),
                  if (!known) DropdownMenuItem<String?>(value: merchantId, child: const Text('Local de otra zona')),
                  for (final m in widget.merchants)
                    DropdownMenuItem<String?>(
                      value: '${m['id']}',
                      child: Text('${m['name']} · ${_services[m['category_key']]}', overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => setState(() => merchantId = v),
              )),
              AdminBannerDateRow(
                label: 'Desde',
                empty: 'Desde ahora',
                value: startsAt,
                onChanged: (v) => setState(() => startsAt = v),
              ),
              AdminBannerDateRow(
                label: 'Hasta',
                empty: 'Sin fecha final',
                value: endsAt,
                endOfDay: true,
                onChanged: (v) => setState(() => endsAt = v),
              ),
              TextField(controller: title, decoration: const InputDecoration(labelText: 'Frase')),
              TextField(controller: cta, decoration: const InputDecoration(labelText: 'Texto del botón')),
              AdminWide(AdminImageUploadField(controller: image, label: 'Subir foto', compact: true)),
            ]),
            _error(message),
          ]),
        ),
      ),
      actions: [
        if (widget.onDelete != null) TextButton(onPressed: busy ? null : _remove, child: const Text('Eliminar')),
        TextButton(onPressed: busy ? null : () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: busy ? null : _submit, child: const Text('Guardar')),
      ],
    );
  }
}
