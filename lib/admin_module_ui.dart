import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'admin_people_board.dart';
import 'admin_services_dialogs.dart' show SvNote;
import 'admin_services_model.dart';
import 'core/admin_controls.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_ui.dart';

// Piezas comunes de los módulos del panel: página, tarjeta, cifras, filas y lista con pestañas.
// El título del módulo ya está en la barra de arriba; aquí van solo el dato y los botones.

bool adminNarrow(BuildContext context) => MediaQuery.sizeOf(context).width < 700;

/// Página de un módulo con el dato que resume y sus botones. Baja entera, con los márgenes del panel.
class AdminModulePage extends StatelessWidget {
  final String summary;
  final List<Widget> actions;
  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  const AdminModulePage({super.key, this.summary = '', this.actions = const [], required this.children, this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final narrow = adminNarrow(context), side = narrow ? 12.0 : 22.0;
    final scope = AdminTabsScope.of(context);
    final bar = scope?.bar;
    final header = summary.isNotEmpty || actions.isNotEmpty;
    final list = ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(side, scope != null ? 14 : narrow ? 12 : 20, side, narrow ? 36 : 44),
      children: [
        if (header && bar == null)
          Container(
            // Cabecera (.cr).
            constraints: const BoxConstraints(minHeight: 42),
            margin: const EdgeInsets.only(bottom: 14),
            alignment: Alignment.centerLeft,
            child: AdminModuleHeader(summary: summary, actions: actions),
          ),
        ...children,
      ],
    );
    final body = onRefresh == null ? list : RefreshIndicator(onRefresh: onRefresh!, child: list);
    if (bar == null) return body;
    // La cabecera va encima de las pestañas.
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (header) AdminHeaderLine(summary: summary, actions: actions) else SizedBox(height: narrow ? 6 : 14),
      bar,
      Expanded(child: body),
    ]);
  }
}

/// Lo que las pestañas de un módulo le dicen a la página: que va debajo de ellas y,
/// si la cabecera va encima, la barra de pestañas para pintarla bajo la cabecera.
class AdminTabsScope extends InheritedWidget {
  final Widget? bar;
  const AdminTabsScope({super.key, this.bar, required super.child});

  static AdminTabsScope? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AdminTabsScope>();

  @override
  bool updateShouldNotify(AdminTabsScope old) => old.bar != bar;
}

/// Dato y botones encima de las pestañas: alto 42 y 14 de hueco hasta ellas (las pestañas traen 6).
class AdminHeaderLine extends StatelessWidget {
  final String summary;
  final List<Widget> actions;
  const AdminHeaderLine({super.key, this.summary = '', this.actions = const []});

  @override
  Widget build(BuildContext context) {
    final narrow = adminNarrow(context), side = narrow ? 12.0 : 22.0;
    return Container(
      constraints: BoxConstraints(minHeight: (narrow ? 12 : 20) + 42 + 8),
      padding: EdgeInsets.fromLTRB(side, narrow ? 12 : 20, side, 8),
      alignment: Alignment.centerLeft,
      child: AdminModuleHeader(summary: summary, actions: actions),
    );
  }
}

/// Tarjetas lado a lado con la misma altura (`.g2`). Sirve aunque dentro haya `LayoutBuilder`.
class AdminEqualRow extends MultiChildRenderObjectWidget {
  final double gap;
  const AdminEqualRow({super.key, this.gap = 14, required super.children});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderEqualRow(gap);

  @override
  void updateRenderObject(BuildContext context, covariant RenderObject renderObject) =>
      (renderObject as _RenderEqualRow).gap = gap;
}

class _EqualData extends ContainerBoxParentData<RenderBox> {}

class _RenderEqualRow extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _EqualData>, RenderBoxContainerDefaultsMixin<RenderBox, _EqualData> {
  _RenderEqualRow(this._gap);

  double _gap;
  set gap(double v) {
    if (v != _gap) {
      _gap = v;
      markNeedsLayout();
    }
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _EqualData) child.parentData = _EqualData();
  }

  @override
  void performLayout() {
    final width = (constraints.maxWidth - _gap * (childCount - 1)) / childCount;
    var height = 0.0;
    for (var c = firstChild; c != null; c = childAfter(c)) {
      c.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
      if (c.size.height > height) height = c.size.height;
    }
    var x = 0.0;
    for (var c = firstChild; c != null; c = childAfter(c)) {
      c.layout(BoxConstraints.tightFor(width: width, height: height), parentUsesSize: true);
      (c.parentData! as _EqualData).offset = Offset(x, 0);
      x += width + _gap;
    }
    size = constraints.constrain(Size(constraints.maxWidth, height));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);
}

/// Texto y botones de la cabecera (.cr): los botones van a la derecha mientras quepan.
class AdminModuleHeader extends StatelessWidget {
  final String summary;
  final List<Widget> actions;
  const AdminModuleHeader({super.key, required this.summary, this.actions = const []});

  @override
  Widget build(BuildContext context) {
    final narrow = adminNarrow(context);
    return AdminHeaderRow(
      basis: summary.isEmpty ? 0 : narrow ? 150 : 260,
      gap: narrow ? 6 : 10,
      text: Text(summary, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
      actions: actions,
    );
  }
}

/// Tarjeta blanca; con título y botón opcionales.
class AdminCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget? trailing;
  final List<Widget> children;

  /// Contorno de color para lo urgente.
  final Color? outline;
  const AdminCard({super.key, this.title = '', this.subtitle = '', this.trailing, required this.children, this.outline});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: EdgeInsets.all(adminNarrow(context) ? 13 : 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(adminNarrow(context) ? 16 : 18),
          border: Border.all(color: outline ?? const Color(0xFFDDE6F0), width: outline == null ? 1 : 2),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (title.isNotEmpty || trailing != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                // Sin subtítulo, título y botón van centrados entre sí.
                child: Row(crossAxisAlignment: subtitle.isEmpty ? CrossAxisAlignment.center : CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: adminUiInk)),
                      if (subtitle.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(subtitle, style: const TextStyle(fontSize: 12.5, color: adminUiMuted)),
                        ),
                    ]),
                  ),
                  if (trailing != null) ...[const SizedBox(width: 10), AdminSmallButtons(child: trailing!)],
                ]),
              ),
            for (final (i, child) in children.indexed)
              i == children.length - 1 && child is AdminRow ? child._asLast() : child,
          ]),
        ),
      );
}

/// Franja de cifras (.cif) con líneas entre ellas; en el teléfono, de dos en dos.
class AdminFigures extends StatelessWidget {
  final List<(String, String, Color?)> items;

  /// Dentro de una tarjeta va sin borde y con fondo gris.
  final bool inCard;

  /// Menos relleno y cifra más chica: tarjeta que comparte el ancho con otra.
  final bool compact;
  final EdgeInsetsGeometry margin;
  const AdminFigures(this.items,
      {super.key, this.inCard = false, this.compact = false, this.margin = const EdgeInsets.only(bottom: 14)});

  @override
  Widget build(BuildContext context) => Container(
        margin: margin,
        decoration: BoxDecoration(
          color: inCard ? const Color(0xFFF8FAFC) : Colors.white,
          borderRadius: BorderRadius.circular(inCard ? 12 : 14),
          border: inCard ? null : Border.all(color: adminUiLine),
        ),
        child: LayoutBuilder(builder: (_, box) {
          // Dentro de una tarjeta las cifras siguen en una fila mientras quepan 430.
          final columns = box.maxWidth < (inCard ? 430 : 560) && items.length > 3 ? 2 : items.length;
          const line = BorderSide(color: adminUiLine);
          return Table(
            border: const TableBorder(verticalInside: line, horizontalInside: line),
            children: [
              for (var i = 0; i < items.length; i += columns)
                TableRow(children: [
                  for (var j = i; j < i + columns; j++)
                    j >= items.length ? const SizedBox() : _figure(items[j]),
                ]),
            ],
          );
        }),
      );

  Widget _figure((String, String, Color?) item) => Padding(
        padding: compact
            ? const EdgeInsets.symmetric(horizontal: 9, vertical: 10)
            : const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(item.$1, style: const TextStyle(fontSize: 11.5, color: adminUiMuted, fontWeight: FontWeight.w600)),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(item.$2,
                style: TextStyle(
                    fontSize: compact ? 15 : 17,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: item.$3 ?? adminUiInk)),
          ),
        ]),
      );
}

/// Datos con su etiqueta encima (.ig): columnas de 150 como mínimo; en el teléfono, dos.
class AdminInfoGrid extends StatelessWidget {
  final List<(String, String)> items;
  const AdminInfoGrid(this.items, {super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final per = adminNarrow(context) ? 2 : ((box.maxWidth + 14) / (150 + 14)).floor().clamp(1, 12);
        final width = ((box.maxWidth - 14 * (per - 1)) / per).floorToDouble();
        return Wrap(spacing: 14, runSpacing: 11, children: [
          for (final (label, value) in items)
            SizedBox(
              width: width,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: const TextStyle(fontSize: 11, color: adminUiMuted, fontWeight: FontWeight.w500)),
                Text(value.isEmpty ? '—' : value,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: adminUiInk)),
              ]),
            ),
        ]);
      });
}

/// Menú de tres puntos con las acciones de una fila.
class AdminRowMenu extends StatelessWidget {
  final List<PeopleAction> actions;
  const AdminRowMenu(this.actions, {super.key});

  @override
  Widget build(BuildContext context) => actions.isEmpty
      ? const SizedBox.shrink()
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
                  Flexible(child: Text(a.label, style: TextStyle(color: a.danger ? svRed : svInk, fontSize: 13.5))),
                ]),
              ),
          ],
        );
}

/// Fila de una tarjeta: ícono, dos líneas y lo que va a la derecha.
/// En el teléfono los [chips] y los [buttons] bajan debajo del texto.
class AdminRow extends StatelessWidget {
  final IconData? icon;
  final Color color;

  /// Reemplaza al ícono (foto o iniciales).
  final Widget? leading;
  final String title;
  final String subtitle;
  final Widget? badge;
  final List<Widget> chips;
  final List<Widget> buttons;
  final Widget? value;
  final List<PeopleAction> actions;
  final VoidCallback? onTap;
  final bool last;
  const AdminRow({
    super.key,
    this.icon,
    this.color = adminUiBlue,
    this.leading,
    required this.title,
    this.subtitle = '',
    this.badge,
    this.chips = const [],
    this.buttons = const [],
    this.value,
    this.actions = const [],
    this.onTap,
    this.last = false,
  });

  AdminRow _asLast() => AdminRow(
        key: key, icon: icon, color: color, leading: leading, title: title, subtitle: subtitle, badge: badge,
        chips: chips, buttons: buttons, value: value, actions: actions, onTap: onTap, last: true,
      );

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, box) {
        final narrow = box.maxWidth < 560;
        final extra = <Widget>[...chips, for (final b in buttons) AdminSmallButtons(child: b)];
        return InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(
                border: last || AdminLastRow.of(context) ? null : const Border(bottom: BorderSide(color: adminUiLine))),
            child: Row(crossAxisAlignment: narrow && extra.isNotEmpty ? CrossAxisAlignment.start : CrossAxisAlignment.center, children: [
              if (leading != null || icon != null) ...[
                leading ?? AdminIconTile(icon: icon!, color: color, background: color.withValues(alpha: .1), size: 38),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Wrap(spacing: 7, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Text(title, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: adminUiInk)),
                    if (badge != null) badge!,
                  ]),
                  if (subtitle.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Text(subtitle, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: adminUiMuted, height: 1.35)),
                    ),
                  if (narrow && extra.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: extra),
                    ),
                ]),
              ),
              if (value != null) ...[const SizedBox(width: 10), value!],
              if (!narrow)
                for (final w in extra) ...[const SizedBox(width: 8), w],
              if (actions.isNotEmpty) AdminRowMenu(actions),
              if (actions.isEmpty && onTap != null && extra.isEmpty && value == null)
                const Icon(Icons.chevron_right_rounded, size: 20, color: adminUiMuted),
            ]),
          ),
        );
      });
}

class AdminBoardTab<T> {
  final String key;
  final String label;
  final bool Function(T row) test;
  final bool hideWhenEmpty;

  /// Mensaje propio cuando la lista está vacía.
  final String? empty;

  /// Reemplaza a la lista (cargando o error de esta pestaña) y deja la cantidad en blanco.
  final Widget? placeholder;

  /// Si la pestaña lleva la cabecera de columnas de la tabla.
  final bool showHeader;
  const AdminBoardTab(this.key, this.label, this.test,
      {this.hideWhenEmpty = false, this.empty, this.placeholder, this.showHeader = true});
}

/// Marca la última fila a la vista de una tabla: no lleva línea debajo.
class AdminLastRow extends InheritedWidget {
  const AdminLastRow({super.key, required super.child});

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AdminLastRow>() != null;

  @override
  bool updateShouldNotify(AdminLastRow oldWidget) => false;
}

/// Lista ya cargada con buscador, pestañas con cantidad y «Ver 50 más».
/// Para listas que pagina el servidor está [AdminPeopleBoard].
class AdminBoard<T> extends StatefulWidget {
  /// `null` mientras carga.
  final List<T>? rows;
  final Object? error;
  final String searchHint;
  final String Function(T row) searchText;
  final List<AdminBoardTab<T>> tabs;
  final String initialTab;
  final Widget Function(BuildContext context, T row) row;
  final String empty;
  final IconData emptyIcon;
  final List<Widget> trailing;
  final Widget? header;

  /// Título de la tarjeta, si lo lleva.
  final String title;

  /// Pestaña a la que se pasa al empezar a escribir en el buscador. Al borrar se vuelve
  /// a la anterior. `null` = buscar en la pestaña abierta.
  final String? searchTab;
  const AdminBoard({
    super.key,
    this.title = '',
    required this.rows,
    this.error,
    required this.searchHint,
    required this.searchText,
    required this.tabs,
    this.initialTab = '',
    required this.row,
    required this.empty,
    this.emptyIcon = Icons.inbox_outlined,
    this.trailing = const [],
    this.header,
    this.searchTab,
  });

  @override
  State<AdminBoard<T>> createState() => _AdminBoardState<T>();
}

class _AdminBoardState<T> extends State<AdminBoard<T>> {
  final search = TextEditingController();
  late String tab = widget.initialTab.isEmpty ? widget.tabs.first.key : widget.initialTab;
  int shown = 50;
  bool searching = false;
  String? beforeSearch;

  void _typed() => setState(() {
        shown = 50;
        final now = search.text.trim().isNotEmpty;
        if (widget.searchTab == null || now == searching) return;
        searching = now;
        final next = now ? widget.searchTab : beforeSearch;
        beforeSearch = now ? tab : null;
        if (next != null) tab = next;
      });

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = search.text.trim().toLowerCase();
    final found = [
      for (final r in widget.rows ?? <T>[])
        if (q.isEmpty || widget.searchText(r).toLowerCase().contains(q)) r,
    ];
    final current = widget.tabs.firstWhere((t) => t.key == tab, orElse: () => widget.tabs.first);
    final list = found.where(current.test).toList();
    return AdminCard(title: widget.title, children: [
      LayoutBuilder(builder: (_, box) {
        final field = TextField(
          controller: search,
          onChanged: (_) => _typed(),
          decoration: InputDecoration(
            labelText: widget.searchHint,
            suffixIcon: search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Borrar',
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () {
                      search.clear();
                      _typed();
                    }),
          ),
        );
        if (widget.trailing.isEmpty) return field;
        // Si al lado solo hay íconos, caben junto al buscador también en el teléfono.
        if (box.maxWidth < 560 && !widget.trailing.every((w) => w is IconButton)) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            field,
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: widget.trailing),
          ]);
        }
        return Row(children: [
          Expanded(child: field),
          for (final w in widget.trailing) ...[const SizedBox(width: 8), w],
        ]);
      }),
      const SizedBox(height: 8),
      CountTabs(
        tabs: [
          for (final t in widget.tabs)
            if (t.key == current.key || !t.hideWhenEmpty || found.any(t.test))
              (t.key, t.label, widget.rows == null || t.placeholder != null ? null : found.where(t.test).length),
        ],
        value: current.key,
        onChanged: (v) => setState(() { tab = v; shown = 50; beforeSearch = null; }),
      ),
      if (widget.header != null && current.showHeader) widget.header!,
      if (widget.error != null)
        SvNote(friendlyError(widget.error), svRed, Icons.cloud_off_rounded)
      else if (widget.rows == null)
        const PeopleSkeleton()
      else if (current.placeholder != null)
        current.placeholder!
      else if (list.isEmpty)
        PeopleEmpty(q.isEmpty ? current.empty ?? widget.empty : 'No hay resultados para tu búsqueda.', icon: widget.emptyIcon),
      // Hueco entre las pestañas (o los títulos) y la primera fila.
      if (widget.error == null && current.placeholder == null && list.isNotEmpty) const SizedBox(height: 10),
      for (final (i, r) in (current.placeholder == null ? list : <T>[]).take(shown).indexed)
        i == list.take(shown).length - 1 ? AdminLastRow(child: widget.row(context, r)) : widget.row(context, r),
      if (list.length > shown)
        Center(child: TextButton(onPressed: () => setState(() => shown += 50), child: const Text('Ver 50 más'))),
    ]);
  }
}

/// Pide confirmar antes de algo que no se deshace.
Future<bool> adminConfirm(BuildContext context,
        {required String title, required String text, required String action, bool danger = false}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: Text(text)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: danger ? FilledButton.styleFrom(backgroundColor: svRed) : null,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    ) ==
    true;

/// Márgenes del título de una ficha: dejan la «X» donde la tiene la maqueta.
/// Va como `titlePadding` de todo `AlertDialog` que use [AdminDialogHeader].
EdgeInsets adminTitlePadding(BuildContext context) =>
    adminNarrow(context) ? const EdgeInsets.fromLTRB(24, 15, 15, 0) : const EdgeInsets.fromLTRB(24, 18, 20, 0);

/// Título de ficha con la «X» de cerrar de la maqueta.
class AdminDialogHeader extends StatelessWidget {
  final Widget child;

  /// Guardando: la «X» se apaga igual que «Cancelar».
  final bool busy;
  const AdminDialogHeader({super.key, required this.child, this.busy = false});

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: child),
        AdminCloseButton(tooltip: 'Cerrar ficha', onPressed: busy ? null : () => Navigator.pop(context)),
      ]);
}

/// Pantalla completa abierta como ventana en la computadora (en el teléfono, entera).
Future<void> showAdminPageWindow(BuildContext context, Widget page, {double width = 920}) {
  if (MediaQuery.sizeOf(context).width < 700) {
    return Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => Dialog(
      insetPadding: const EdgeInsets.all(28),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(constraints: BoxConstraints(maxWidth: width, maxHeight: 900), child: page),
    ),
  );
}

/// Campo que ocupa toda la fila dentro de [AdminFields].
class AdminWide extends StatelessWidget {
  final Widget child;
  const AdminWide(this.child, {super.key});

  @override
  Widget build(BuildContext context) => child;
}

/// Campos de las ventanas (.fs de la maqueta): columnas de 170 o más, iguales.
class AdminFields extends StatelessWidget {
  final List<Widget> children;
  final double min;
  const AdminFields(this.children, {super.key, this.min = 170});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, box) {
        // Como «auto-fit»: no quedan columnas vacías.
        var longest = 0, run = 0;
        for (final c in children) {
          run = c is AdminWide ? 0 : run + 1;
          if (run > longest) longest = run;
        }
        final fit = ((box.maxWidth + 12) / (min + 12)).floor();
        final columns = fit < longest ? fit : longest;
        final width = columns < 2 ? box.maxWidth : ((box.maxWidth - 12 * (columns - 1)) / columns).floorToDouble();
        return Wrap(spacing: 12, runSpacing: 14, children: [
          for (final c in children) SizedBox(width: c is AdminWide ? box.maxWidth : width, child: c),
        ]);
      });
}

/// Lo que la maqueta no dibuja, plegado al final de la ventana.
class AdminMoreOptions extends StatefulWidget {
  final List<Widget> children;
  const AdminMoreOptions(this.children, {super.key});

  @override
  State<AdminMoreOptions> createState() => _AdminMoreOptionsState();
}

class _AdminMoreOptionsState extends State<AdminMoreOptions> {
  bool open = false;

  @override
  Widget build(BuildContext context) => widget.children.isEmpty
      ? const SizedBox.shrink()
      : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          InkWell(
            onTap: () => setState(() => open = !open),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(children: [
                const Expanded(
                  child: Text('Más opciones',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: adminUiInk)),
                ),
                Icon(open ? Icons.expand_more_rounded : Icons.chevron_right_rounded, size: 20, color: adminUiMuted),
              ]),
            ),
          ),
          if (open)
            Padding(padding: const EdgeInsets.only(top: 6), child: AdminFields(widget.children)),
        ]);
}

/// Bloque con borde dentro de una ventana (.sec de la maqueta).
class AdminDialogSection extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<Widget> children;
  const AdminDialogSection({super.key, required this.icon, required this.title, required this.children});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: adminUiLine),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, size: 18, color: adminUiBlue),
            const SizedBox(width: 8),
            Expanded(child: Text(title, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: adminUiInk))),
          ]),
          const SizedBox(height: 10),
          ...children,
        ]),
      );
}
