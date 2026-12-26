import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'admin_map_tiles.dart';
import 'admin_ui.dart';

// Controles con las medidas de la maqueta que el tema de Flutter no permite cambiar.

/// Interruptor `.sw` de 46×27.
class AdminSwitch extends StatelessWidget {
  const AdminSwitch({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    final edge = value ? adminUiBlue : const Color(0xFF7B8597);
    return Semantics(
      container: true,
      toggled: value,
      enabled: enabled,
      onTap: enabled ? () => onChanged!(!value) : null,
      child: Opacity(
        opacity: enabled ? 1 : .45,
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: enabled ? () => onChanged!(!value) : null,
          excludeFromSemantics: true,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 46,
            height: 27,
            decoration: ShapeDecoration(
              color: value ? adminUiBlue : const Color(0xFFE2E6EE),
              shape: StadiumBorder(side: BorderSide(color: edge, width: 2)),
            ),
            child: AnimatedAlign(
              duration: const Duration(milliseconds: 120),
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: value ? 19 : 13,
                height: value ? 19 : 13,
                margin: EdgeInsets.symmetric(horizontal: value ? 4 : 7),
                decoration: BoxDecoration(color: value ? Colors.white : edge, shape: BoxShape.circle),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Como `SwitchListTile`, con el interruptor de la maqueta.
class AdminSwitchTile extends StatelessWidget {
  const AdminSwitchTile({
    super.key,
    required this.value,
    required this.onChanged,
    this.title,
    this.subtitle,
    this.secondary,
    this.contentPadding,
    this.dense,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final Widget? title;
  final Widget? subtitle;
  final Widget? secondary;
  final EdgeInsetsGeometry? contentPadding;
  final bool? dense;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: ListTile(
          contentPadding: contentPadding,
          dense: dense,
          enabled: onChanged != null,
          title: title,
          subtitle: subtitle,
          leading: secondary,
          trailing: AdminSwitch(value: value, onChanged: onChanged),
          onTap: onChanged == null ? null : () => onChanged!(!value),
        ),
      );
}

/// Botón chico `.bt.s` para filas y tarjetas: 34 de alto en computadora, 40 en el teléfono.
class AdminSmallButtons extends StatelessWidget {
  const AdminSmallButtons({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final height = MediaQuery.sizeOf(context).width < 700 ? 40.0 : 34.0;
    ButtonStyle small(ButtonStyle? base) => (base ?? const ButtonStyle()).copyWith(
          minimumSize: WidgetStatePropertyAll(Size(0, height)),
          padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 12, vertical: 4)),
          textStyle: WidgetStatePropertyAll(
              base?.textStyle?.resolve(const {})?.copyWith(fontSize: 12) ?? const TextStyle(fontSize: 12)),
        );
    return Theme(
      data: theme.copyWith(
        filledButtonTheme: FilledButtonThemeData(style: small(theme.filledButtonTheme.style)),
        outlinedButtonTheme: OutlinedButtonThemeData(style: small(theme.outlinedButtonTheme.style)),
        textButtonTheme: TextButtonThemeData(style: small(theme.textButtonTheme.style)),
      ),
      child: child,
    );
  }
}

/// Línea de cabecera `.cr`: como `flex-wrap`, con el texto ocupando lo que sobra de la primera línea.
class AdminHeaderRow extends MultiChildRenderObjectWidget {
  AdminHeaderRow({super.key, required Widget text, required List<Widget> actions, required this.basis, required this.gap})
      : super(children: [text, ...actions]);

  /// Ancho mínimo del texto antes de bajar los botones.
  final double basis;
  final double gap;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderHeaderRow(basis, gap);

  @override
  void updateRenderObject(BuildContext context, covariant RenderObject renderObject) =>
      (renderObject as _RenderHeaderRow)
        ..basis = basis
        ..gap = gap;
}

class _HeaderData extends ContainerBoxParentData<RenderBox> {}

class _RenderHeaderRow extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _HeaderData>, RenderBoxContainerDefaultsMixin<RenderBox, _HeaderData> {
  _RenderHeaderRow(this._basis, this._gap);

  double _basis, _gap;
  set basis(double v) {
    if (v != _basis) {
      _basis = v;
      markNeedsLayout();
    }
  }

  set gap(double v) {
    if (v != _gap) {
      _gap = v;
      markNeedsLayout();
    }
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _HeaderData) child.parentData = _HeaderData();
  }

  @override
  void performLayout() {
    final max = constraints.maxWidth;
    final text = firstChild!;
    final lines = <List<RenderBox>>[[]];
    var used = math.min(_basis, max);
    for (var c = childAfter(text); c != null; c = childAfter(c)) {
      c.layout(BoxConstraints(maxWidth: max), parentUsesSize: true);
      if (used + _gap + c.size.width > max && (lines.length == 1 || lines.last.isNotEmpty)) {
        lines.add([]);
        used = -_gap;
      }
      lines.last.add(c);
      used += _gap + c.size.width;
    }
    final side = lines.first.fold<double>(0, (s, c) => s + _gap + c.size.width);
    text.layout(BoxConstraints.tightFor(width: math.max(0, max - side)), parentUsesSize: true);
    var y = 0.0;
    for (final (i, line) in lines.indexed) {
      final row = [if (i == 0) text, ...line];
      final height = row.fold<double>(0, (h, c) => math.max(h, c.size.height));
      var x = 0.0;
      for (final c in row) {
        (c.parentData! as _HeaderData).offset = Offset(x, y + (height - c.size.height) / 2);
        x += c.size.width + _gap;
      }
      y += height + _gap;
    }
    size = constraints.constrain(Size(max, y - _gap));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);
}

/// Crédito del mapa, en texto y sin logotipos (`.at`).
class AdminMapAttribution extends StatelessWidget {
  const AdminMapAttribution({super.key});

  /// El mismo logo que muestra la app.
  static const _logo = 'https://cdn.prod.website-files.com/6050a76fa6a633d5d54ae714/'
      '657a891ba7274ba4f8b3a168_img-main-logo.png';

  @override
  Widget build(BuildContext context) {
    final mapbox = adminMapUsesMapbox;
    const style = TextStyle(fontSize: 10, color: adminUiInk);
    Widget chip(Widget child) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
          decoration: BoxDecoration(color: const Color(0xCCFFFFFF), borderRadius: BorderRadius.circular(4)),
          child: child,
        );
    final credit = chip(Text(mapbox ? '© Mapbox © OpenStreetMap' : 'OpenStreetMap contributors', style: style));
    return Align(
      alignment: Alignment.bottomRight,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 0, 6, 4),
        child: !mapbox
            ? credit
            : Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                chip(Image.network(_logo,
                    height: 16,
                    semanticLabel: 'Mapbox',
                    errorBuilder: (_, __, ___) => const Text('mapbox', style: style))),
                const Spacer(),
                Flexible(flex: 4, child: Align(alignment: Alignment.bottomRight, child: credit)),
              ]),
      ),
    );
  }
}
