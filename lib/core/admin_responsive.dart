import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Ancho desde el que el panel deja de tratarse como teléfono.
const double adminPhoneWidth = 700;

/// Encabezado con botones. En pantallas anchas es una fila normal; en el teléfono el texto usa
/// todo el ancho y los botones bajan a su propia línea, para que nunca lo aplasten.
class AdminBar extends StatelessWidget {
  final List<Widget> children;
  final CrossAxisAlignment crossAxisAlignment;

  const AdminBar({
    super.key,
    required this.children,
    this.crossAxisAlignment = CrossAxisAlignment.center,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          final main = children.indexWhere((child) => child is Flexible);
          if (box.maxWidth >= adminPhoneWidth || main < 0) {
            return Row(crossAxisAlignment: crossAxisAlignment, children: children);
          }
          final after = children.skip(main + 1).where((child) => !_isGap(child));
          // Un icono suelto (actualizar, menú) cabe junto al título.
          final icons = after.where((child) => child is IconButton || child is PopupMenuButton).toList();
          final actions = after.where((child) => !icons.contains(child)).toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [...children.take(main + 1), ...icons],
              ),
              if (actions.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: actions),
              ],
            ],
          );
        },
      );

  static bool _isGap(Widget child) => child is SizedBox && child.child == null;
}

/// Tarjetas de cifras. En pantallas anchas cada una conserva su ancho; en el teléfono van
/// de dos en dos ocupando toda la línea (o una por línea con [phoneColumns] = 1).
class AdminTileWrap extends StatelessWidget {
  final List<Widget> children;
  final double spacing;
  final double runSpacing;
  final int phoneColumns;

  const AdminTileWrap({
    super.key,
    required this.children,
    this.spacing = 10,
    this.runSpacing = 10,
    this.phoneColumns = 2,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          final gap = math.min(spacing, 10.0);
          if (box.maxWidth >= 600) {
            return Wrap(spacing: spacing, runSpacing: runSpacing, children: children);
          }
          final width = ((box.maxWidth - gap * (phoneColumns - 1)) / phoneColumns).floorToDouble();
          return Wrap(
            spacing: gap,
            runSpacing: math.min(runSpacing, 10.0),
            children: [for (final child in children) SizedBox(width: width, child: child)],
          );
        },
      );
}

/// Fila de lista con botones propios: en el teléfono los botones van debajo del texto.
class AdminRowWithActions extends StatelessWidget {
  final Widget? leading;
  final Widget body;
  final List<Widget> actions;
  final VoidCallback? onTap;
  final bool selected;
  final EdgeInsets padding;

  const AdminRowWithActions({
    super.key,
    this.leading,
    required this.body,
    required this.actions,
    this.onTap,
    this.selected = false,
    this.padding = const EdgeInsets.all(12),
  });

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? const Color(0xFFEFF6FF) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: padding,
            child: LayoutBuilder(builder: (context, box) {
              final main = Row(
                crossAxisAlignment: box.maxWidth < 600 ? CrossAxisAlignment.start : CrossAxisAlignment.center,
                children: [
                  if (leading != null) ...[leading!, const SizedBox(width: 12)],
                  Expanded(child: body),
                  if (box.maxWidth >= 600) ...actions,
                ],
              );
              if (box.maxWidth >= 600) return main;
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                main,
                const SizedBox(height: 8),
                Wrap(spacing: 4, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: actions),
              ]);
            }),
          ),
        ),
      );
}
