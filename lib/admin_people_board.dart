import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'admin_services_dialogs.dart';
import 'admin_services_model.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_controls.dart';
import 'core/admin_page_visibility.dart';
import 'core/admin_ui.dart';

// Lista de personas (Conductores y Clientes): buscador, listas con cantidad, filas y menú.
// Las listas, las cantidades y los permisos los decide el servidor.

typedef PeopleLoader = Future<Map<String, dynamic>> Function(String search, String tab, int limit, int offset);

class PeopleColumn {
  final String title;

  /// Ancho fijo en escritorio; 0 reparte el espacio que sobra.
  final double width;
  final Widget Function(ServiceRow row, Map<String, dynamic> data) cell;
  const PeopleColumn(this.title, this.width, this.cell);
}

class PeopleAction {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;
  const PeopleAction(this.icon, this.label, this.onTap, {this.danger = false});
}

String personInitials(String name) {
  final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(2);
  return words.isEmpty ? '?' : words.map((w) => w.characters.first.toUpperCase()).join();
}

String personPhoneDigits(Object? phone) => svText(phone).replaceAll(RegExp(r'\D'), '');

Future<void> openPersonWhatsApp(Object? phone) =>
    launchUrl(Uri.parse('https://wa.me/${personPhoneDigits(phone)}'), mode: LaunchMode.externalApplication);

Future<void> callPerson(Object? phone) => launchUrl(Uri.parse('tel:${svText(phone).startsWith('+') ? '+' : ''}${personPhoneDigits(phone)}'));

class PersonAvatar extends StatelessWidget {
  final String name;
  final Color? dot;
  final double size;
  const PersonAvatar(this.name, {super.key, this.dot, this.size = 40});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: Stack(children: [
          Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: Color(0xFFE8EEF8), shape: BoxShape.circle),
            child: Text(personInitials(name),
                style: const TextStyle(color: Color(0xFF33507E), fontWeight: FontWeight.w800, fontSize: 13)),
          ),
          if (dot != null)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: size * .29,
                height: size * .29,
                decoration: BoxDecoration(color: dot, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
              ),
            ),
        ]),
      );
}

class RatingText extends StatelessWidget {
  final Object? value;
  final bool none;
  /// En las fichas y en las tarjetas del teléfono va en negrita.
  final bool strong;

  /// Como cifra de la cabecera de una ficha.
  final bool figure;
  const RatingText(this.value, {super.key, this.none = false, this.strong = false, this.figure = false});

  @override
  Widget build(BuildContext context) {
    final n = num.tryParse(svText(value));
    if (n == null || none) return const Text('—', style: TextStyle(color: svGray));
    return Text('★ ${n.toStringAsFixed(1).replaceAll('.', ',')}',
        style: TextStyle(
            fontSize: figure ? (MediaQuery.sizeOf(context).width < 700 ? 14.5 : 16) : 13, fontWeight: figure || strong ? FontWeight.w800 : FontWeight.w500, color: svInk));
  }
}

/// Cifras de una ficha, en una fila que baja de línea cuando no cabe.
class PersonFigures extends StatelessWidget {
  final List<(String, Widget)> items;
  const PersonFigures(this.items, {super.key});

  static Widget text(String value, [Color color = svInk]) => Builder(
      builder: (context) => Text(value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: MediaQuery.sizeOf(context).width < 700 ? 14.5 : 16, fontWeight: FontWeight.w800, color: color)));

  /// Cifras juntas en una sola franja (`.cif`).
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: adminUiLine)),
        child: LayoutBuilder(builder: (_, box) {
          final per = box.maxWidth < 560 && items.length > 3 ? 3 : items.length;
          const line = BorderSide(color: adminUiLine);
          return Table(
            border: const TableBorder(verticalInside: line, horizontalInside: line),
            children: [
              for (var i = 0; i < items.length; i += per)
                TableRow(children: [
                  for (var j = i; j < i + per; j++)
                    j >= items.length
                        ? const SizedBox()
                        : Padding(
                            padding: EdgeInsets.symmetric(horizontal: MediaQuery.sizeOf(context).width < 700 ? 9 : 12, vertical: 9),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(items[j].$1, style: const TextStyle(fontSize: 11.5, color: svGray, fontWeight: FontWeight.w600)),
                              const SizedBox(height: 2),
                              items[j].$2,
                            ]),
                          ),
                ]),
            ],
          );
        }),
      );
}

/// Pestañas con cantidad que se deslizan cuando no caben.
class CountTabs extends StatelessWidget {
  final List<(String, String, int?)> tabs;
  final String value;
  final ValueChanged<String> onChanged;
  const CountTabs({super.key, required this.tabs, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: adminUiLine))),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final (i, (key, label, count)) in tabs.indexed)
              Padding(
                padding: EdgeInsets.only(left: i == 0 ? 0 : 4),
                child: Semantics(
                  button: true,
                  selected: key == value,
                  child: InkWell(
                    onTap: () => onChanged(key),
                    overlayColor: const WidgetStatePropertyAll(Colors.transparent),
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                          border: Border(bottom: BorderSide(color: key == value ? svBlue : Colors.transparent, width: 2.5))),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(label,
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: key == value ? FontWeight.w800 : FontWeight.w700,
                                color: key == value ? svBlue : svGray)),
                        if (count != null) ...[
                          const SizedBox(width: 7),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                            decoration: BoxDecoration(
                                color: key == value ? adminUiBlueSoft : const Color(0xFFF2F4F7),
                                borderRadius: BorderRadius.circular(999)),
                            child: Text('$count',
                                style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: key == value ? svBlue : const Color(0xFF475467))),
                          ),
                        ],
                      ]),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      );
}

/// Cabecera de módulo: título, resumen y botones.
class PeopleHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> actions;
  const PeopleHeader({super.key, required this.title, required this.subtitle, this.actions = const []});

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 700;
    return Container(
      constraints: const BoxConstraints(minHeight: 42),
      alignment: Alignment.centerLeft,
      child: AdminHeaderRow(
        basis: narrow ? 150 : 260,
        gap: narrow ? 6 : 10,
        text: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          if (title.isEmpty)
            Text(subtitle, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF475569)))
          else ...[
            Text(title, style: TextStyle(fontSize: narrow ? 19 : 23, fontWeight: FontWeight.w800, letterSpacing: -.3, color: svInk)),
            Text(subtitle, style: const TextStyle(fontSize: 12.5, color: svGray)),
          ],
        ]),
        actions: actions,
      ),
    );
  }
}

class AdminPeopleBoard extends StatefulWidget {
  final String title;
  final String Function(Map<String, dynamic> data) subtitle;
  final List<Widget> headerActions;

  /// El dato en gris y los botones debajo, a la izquierda.
  final bool summaryBelow;
  final String searchHint;
  final List<(String, String)> tabs;

  /// Listas que solo se muestran cuando tienen a alguien.
  final Set<String> hiddenWhenEmpty;
  final Map<String, String> tabNotes;
  final String empty;
  final IconData emptyIcon;
  final PeopleLoader loader;
  final List<PeopleColumn> columns;
  final Widget Function(ServiceRow row, Map<String, dynamic> data) narrowRow;
  final ValueChanged<ServiceRow>? onOpen;
  final List<PeopleAction> Function(ServiceRow row)? actions;
  final Future<void> Function()? onExport;

  /// Cambia cuando algo se guardó fuera de la lista: vuelve a cargar sin perder la pestaña.
  final int revision;
  final String? initialTab;

  /// Pestaña a la que se pasa al empezar a escribir en el buscador (para encontrar a
  /// cualquiera). Al borrar se vuelve a la anterior. `null` = buscar en la pestaña abierta.
  final String? searchTab;

  const AdminPeopleBoard({
    super.key,
    required this.title,
    required this.subtitle,
    this.headerActions = const [],
    this.summaryBelow = false,
    required this.searchHint,
    required this.tabs,
    this.hiddenWhenEmpty = const {},
    this.tabNotes = const {},
    required this.empty,
    this.emptyIcon = Icons.people_outline_rounded,
    required this.loader,
    required this.columns,
    required this.narrowRow,
    this.onOpen,
    this.actions,
    this.onExport,
    this.revision = 0,
    this.initialTab,
    this.searchTab,
  });

  @override
  State<AdminPeopleBoard> createState() => _AdminPeopleBoardState();
}

class _AdminPeopleBoardState extends State<AdminPeopleBoard> {
  static const _page = 50;
  final search = TextEditingController();
  late String tab = widget.initialTab ?? widget.tabs.first.$1;
  Map<String, dynamic>? data;
  List<ServiceRow> rows = const [];
  Object? error;
  int shown = _page, request = 0;
  bool loading = true, exporting = false;
  Timer? timer, wait;
  bool searching = false;
  String? beforeSearch;

  @override
  void initState() {
    super.initState();
    _load();
    timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (adminPageIsVisible()) _load();
    });
  }

  @override
  void didUpdateWidget(AdminPeopleBoard old) {
    super.didUpdateWidget(old);
    if (old.revision != widget.revision) _load();
  }

  @override
  void dispose() {
    timer?.cancel();
    wait?.cancel();
    search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final mine = ++request;
    try {
      final value = await widget.loader(search.text.trim(), tab, shown, 0);
      if (!mounted || mine != request) return;
      setState(() {
        data = value;
        rows = [for (final r in (value['rows'] as List? ?? const [])) ServiceRow.from(r as Map)];
        error = null;
        loading = false;
      });
    } catch (e) {
      if (mounted && mine == request) setState(() { error = e; loading = false; });
    }
  }

  void _reset(VoidCallback change) {
    setState(() { change(); shown = _page; loading = true; });
    _load();
  }

  void _typed(String _) {
    setState(() {
      final now = search.text.trim().isNotEmpty;
      if (widget.searchTab == null || now == searching) return;
      searching = now;
      final next = now ? widget.searchTab! : beforeSearch;
      beforeSearch = now ? tab : null;
      if (next == null || next == tab) return;
      tab = next;
      shown = _page;
      loading = true;
      // La respuesta que venga en camino es de la otra pestaña.
      request++;
    });
    wait?.cancel();
    wait = Timer(const Duration(milliseconds: 350), () { if (mounted) _reset(() {}); });
  }

  int? _count(String key) => (data?['counts'] is Map ? data!['counts'][key] as num? : null)?.toInt();

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 700;
    final side = narrow ? 12.0 : 22.0;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: EdgeInsets.fromLTRB(side, narrow ? 12 : 20, side, narrow ? 36 : 44), children: [
        if (widget.summaryBelow) ...[
          Text(data == null ? 'Cargando…' : widget.subtitle(data!), style: const TextStyle(fontSize: 12, color: svGray)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: widget.headerActions),
        ] else
          PeopleHeader(title: widget.title, subtitle: data == null ? 'Cargando…' : widget.subtitle(data!), actions: widget.headerActions),
        const SizedBox(height: 14),
        Container(
          padding: EdgeInsets.all(narrow ? 13 : 16),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(narrow ? 16 : 18), border: Border.all(color: const Color(0xFFDDE6F0))),
          child: LayoutBuilder(builder: (_, box) => _card(box.maxWidth < 860)),
        ),
      ]),
    );
  }

  Widget _card(bool narrow) {
    final field = TextField(
      controller: search,
      onChanged: _typed,
      decoration: InputDecoration(
        labelText: widget.searchHint,
        suffixIcon: search.text.isEmpty
            ? null
            : IconButton(tooltip: 'Borrar', icon: const Icon(Icons.close_rounded, size: 18), onPressed: () { search.clear(); _typed(''); }),
      ),
    );
    final phone = MediaQuery.sizeOf(context).width < 700;
    Future<void> run() async {
      setState(() => exporting = true);
      await widget.onExport!();
      if (mounted) setState(() => exporting = false);
    }

    final export = widget.onExport == null
        ? null
        : phone
            ? IconButton(
                tooltip: exporting ? 'Exportando…' : 'Exportar',
                onPressed: exporting ? null : run,
                icon: const Icon(Icons.download_rounded, size: 20),
              )
            : OutlinedButton.icon(
                onPressed: exporting ? null : run,
                icon: const Icon(Icons.download_rounded, size: 18),
                label: Text(exporting ? 'Exportando…' : 'Exportar'),
              );
    final total = _count(tab) ?? rows.length, note = widget.tabNotes[tab];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [Expanded(child: field), if (export != null) ...[const SizedBox(width: 8), export]]),
      const SizedBox(height: 14),
      CountTabs(
        tabs: [
          for (final (key, label) in widget.tabs)
            if (key == tab || !widget.hiddenWhenEmpty.contains(key) || (_count(key) ?? 0) > 0) (key, label, _count(key)),
        ],
        value: tab,
        // Si se elige pestaña mientras se busca, al borrar se queda ahí.
        onChanged: (v) => _reset(() { tab = v; beforeSearch = null; }),
      ),
      if (note != null) SvNote(note, svAmber, Icons.info_outline_rounded),
      if (error != null)
        SvNote(data == null ? friendlyError(error) : 'No se pudo actualizar. Se reintenta solo en unos segundos.', svRed, Icons.cloud_off_rounded),
      if (loading && error == null)
        const PeopleSkeleton()
      else if (data != null && rows.isEmpty)
        PeopleEmpty(search.text.trim().isNotEmpty ? 'No hay resultados para tu búsqueda.' : widget.empty, icon: widget.emptyIcon)
      else ...[
        if (!narrow && rows.isNotEmpty && widget.columns.any((c) => c.title.isNotEmpty)) ...[_titles(), const SizedBox(height: 10)],
        if (narrow && rows.isNotEmpty) const SizedBox(height: 10),
        for (final (i, r) in rows.indexed) _row(r, narrow, first: i == 0),
        if (total > rows.length)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
              Text('Mostrando ${rows.length} de $total', style: const TextStyle(color: svGray, fontSize: 12.5)),
              if (shown < 500) TextButton(onPressed: () { setState(() => shown += _page); _load(); }, child: const Text('Ver 50 más')),
            ]),
          ),
      ],
    ]);
  }

  Widget _sized(PeopleColumn c, Widget child) => c.width == 0
      ? Expanded(flex: c == widget.columns.first ? 13 : 10, child: child)
      : SizedBox(width: c.width, child: child);

  Widget _titles() => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 6),
        child: Row(children: [
          for (final c in widget.columns)
            _sized(c, Text(c.title, style: const TextStyle(fontSize: 11.5, color: svGray, fontWeight: FontWeight.w700))),
          if (widget.actions != null) const SizedBox(width: 42),
        ]),
      );

  Widget _row(ServiceRow r, bool narrow, {bool first = false}) {
    final actions = widget.actions?.call(r) ?? const <PeopleAction>[];
    final menu = actions.isEmpty
        ? null
        : PopupMenuButton<int>(
            tooltip: 'Acciones',
            icon: const Icon(Icons.more_vert_rounded, size: 20),
            onSelected: (i) => actions[i].onTap(),
            itemBuilder: (_) => [
              for (final (i, a) in actions.indexed)
                PopupMenuItem(
                  value: i,
                  child: Row(children: [
                    Icon(a.icon, size: 19, color: a.danger ? svRed : svInk),
                    const SizedBox(width: 10),
                    Text(a.label, style: TextStyle(color: a.danger ? svRed : svInk, fontSize: 13.5)),
                  ]),
                ),
            ],
          );
    return InkWell(
      onTap: widget.onOpen == null ? null : () => widget.onOpen!(r),
      child: Container(
        // Filas de 58 con la línea entre ellas; la primera no la lleva.
        constraints: BoxConstraints(minHeight: narrow ? 0 : 58),
        padding: EdgeInsets.symmetric(vertical: narrow ? 11 : 9),
        decoration: BoxDecoration(border: first ? null : const Border(top: BorderSide(color: adminUiLine))),
        child: narrow
            // En el teléfono el menú va arriba a la derecha y los datos usan todo el ancho.
            ? Stack(children: [
                SizedBox(width: double.infinity, child: widget.narrowRow(r, data!)),
                if (menu != null) Positioned(right: -8, top: -2, child: menu),
              ])
            : Row(children: [
                for (final c in widget.columns)
                  _sized(c, Padding(padding: const EdgeInsets.only(right: 12), child: Align(alignment: Alignment.centerLeft, child: c.cell(r, data!)))),
                if (widget.actions != null) SizedBox(width: 42, child: menu),
              ]),
      ),
    );
  }
}

/// Dato del teléfono en una línea: «Etiqueta valor».
class PeoplePair extends StatelessWidget {
  final String label;
  final Widget value;
  const PeoplePair(this.label, this.value, {super.key});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Text(label, style: const TextStyle(fontSize: 11.5, color: svGray, fontWeight: FontWeight.w600)),
        const SizedBox(width: 5),
        value,
      ]);
}

class PersonName extends StatelessWidget {
  final String name;
  final String detail;
  final Color? dot;
  final Widget? badge;
  final List<Widget> below;
  const PersonName({super.key, required this.name, required this.detail, this.dot, this.badge, this.below = const []});

  @override
  Widget build(BuildContext context) {
    final head = Row(children: [
      PersonAvatar(name, dot: dot),
      const SizedBox(width: 11),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Flexible(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: svInk))),
            if (badge != null) ...[const SizedBox(width: 6), badge!],
          ]),
          if (detail.isNotEmpty) Text(detail, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: svGray)),
        ]),
      ),
      if (below.isNotEmpty) const SizedBox(width: 36),
    ]);
    if (below.isEmpty) return head;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      head,
      Padding(
        padding: const EdgeInsets.only(left: 51, top: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: below),
      ),
    ]);
  }
}

class PeopleEmpty extends StatelessWidget {
  final String text;
  final IconData icon;
  const PeopleEmpty(this.text, {super.key, this.icon = Icons.inbox_outlined});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 10),
        child: Column(children: [
          Icon(icon, size: 34, color: const Color(0xFF98A2B3)),
          const SizedBox(height: 8),
          Text(text, textAlign: TextAlign.center, style: const TextStyle(color: svGray)),
        ]),
      );
}

class PeopleSkeleton extends StatelessWidget {
  const PeopleSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Column(children: [
        for (var i = 0; i < 5; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(children: [
              _bar(38, 38),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_bar(150, 13), const SizedBox(height: 7), _bar(220, 11)])),
            ]),
          ),
      ]);

  static Widget _bar(double w, double h) =>
      Container(width: w, height: h, decoration: BoxDecoration(color: const Color(0xFFEDF1F6), borderRadius: BorderRadius.circular(8)));
}

/// Barra de proporción con su etiqueta, para rendimiento y servicios más pedidos.
class PersonBar extends StatelessWidget {
  final String label;
  final String value;
  final double fraction;
  const PersonBar(this.label, this.value, this.fraction, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(flex: 36, child: Text(label, style: const TextStyle(fontSize: 12.5, color: svInk, fontWeight: FontWeight.w600))),
          const SizedBox(width: 8),
          Expanded(
            flex: 54,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: LinearProgressIndicator(value: fraction.clamp(0, 1).toDouble(), minHeight: 9, color: svBlue, backgroundColor: const Color(0xFFE8EEF6)),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(flex: 10, child: Text(value, textAlign: TextAlign.right, softWrap: false, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: svInk))),
        ]),
      );
}

/// Un servicio en el historial de una persona; al tocarlo se abre su ficha.
class PersonServiceTile extends StatelessWidget {
  final ServiceRow row;
  final VoidCallback? onOpen;
  /// La última fila no lleva línea debajo.
  final bool last;
  const PersonServiceTile(this.row, {super.key, this.onOpen, this.last = false});

  /// Las filas dentro de su sección blanca con borde (`.sec`).
  static Widget box(List<Widget> rows) => Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFE2E8F0))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
      );

  @override
  Widget build(BuildContext context) {
    final kind = serviceKindOf(row), at = serviceDate(row['created_at']);
    final (state, color) = switch (row['state']) {
      'fin' => (serviceIsRide(row) ? 'Completado' : 'Entregado', svGreen),
      'canc' => ('Cancelado', svRed),
      _ => ('En curso', svBlue),
    };
    return InkWell(
      onTap: onOpen,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: last ? null : const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFEDF1F6)))),
        child: Row(children: [
          AdminIconTile(icon: kind.icon, color: kind.color, background: kind.color.withValues(alpha: .1), size: 38),
          const SizedBox(width: 11),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${serviceFrom({...row, 'merchant_name': row['origin']})} → ${serviceTo(row)}', maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: svInk)),
              Text([svText(row['ref']).isEmpty ? kind.name : '#${svText(row['ref'])}', if (at != null) serviceDayClock(at)].join(' · '), style: const TextStyle(fontSize: 12, color: svGray)),
            ]),
          ),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            SvChip(state, color),
            const SizedBox(height: 3),
            Text(serviceMoney(row), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
          ]),
        ]),
      ),
    );
  }
}

String walletMovementName(Object? type) => switch (svText(type)) {
      'topup' => 'Recarga',
      'earning' => 'Ganancia',
      'payment' => 'Pago',
      'adjustment' => 'Ajuste',
      'withdrawal' => 'Retiro',
      'commission' => 'Comisión',
      _ => 'Movimiento',
    };

class PersonMovementTile extends StatelessWidget {
  final Map row;
  final String money;
  /// La última fila no lleva línea debajo.
  final bool last;
  const PersonMovementTile(this.row, this.money, {super.key, this.last = false});

  @override
  Widget build(BuildContext context) {
    final at = serviceDate(row['created_at']);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: last ? null : const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFEDF1F6)))),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(walletMovementName(row['type']), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            if (at != null) Text(serviceClock(at), style: const TextStyle(fontSize: 12, color: svGray)),
          ]),
        ),
        Text(money, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
      ]),
    );
  }
}
