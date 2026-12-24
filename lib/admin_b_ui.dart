import 'package:flutter/material.dart';

import 'core/admin_theme.dart';

// Piezas de la maqueta que usan varios módulos: botón pequeño (.bt.s) y línea de cabecera (.cr).

/// Botón pequeño: alto 34 (40 en el teléfono) y letra 12. Se aplica sobre cualquier botón.
ButtonStyle adminSmallButton(BuildContext context, {Color? foreground, Color? border}) => ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size(0, MediaQuery.sizeOf(context).width < 700 ? 40 : 34)),
      padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 12, vertical: 4)),
      textStyle: const WidgetStatePropertyAll(
          TextStyle(fontFamily: adminFontFamily, fontSize: 12, fontWeight: FontWeight.w800, height: 1.2)),
      foregroundColor: foreground == null ? null : WidgetStatePropertyAll(foreground),
      side: border == null ? null : WidgetStatePropertyAll(BorderSide(color: border)),
    );

/// Dato y botones encima de las pestañas: alto 42 y 14 de hueco hasta ellas
/// (las pestañas ya traen 6).
class AdminHeaderLine extends StatelessWidget {
  const AdminHeaderLine({super.key, this.summary = '', this.actions = const []});

  final String summary;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 700;
    return Container(
      constraints: BoxConstraints(minHeight: (narrow ? 12 : 20) + 42 + 8),
      padding: EdgeInsets.fromLTRB(narrow ? 12 : 22, narrow ? 12 : 20, narrow ? 12 : 22, 8),
      alignment: Alignment.center,
      child: Row(children: [
        Expanded(
          child: Text(summary,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
        ),
        for (final (i, a) in actions.indexed) ...[SizedBox(width: i == 0 ? (narrow ? 6 : 10) : 8), a],
      ]),
    );
  }
}
