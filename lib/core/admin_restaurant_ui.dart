import 'package:flutter/material.dart';
import 'admin_controls.dart';

/// Piezas visuales compartidas del rediseño de las pantallas de restaurantes del panel
/// (editor, ficha rápida, vista del local y requisitos). Solo presentación.
class RestUi {
  static const navy = Color(0xFF0A3AA0);
  static const blue = Color(0xFF2563EB);
  static const ink = Color(0xFF0F172A);
  static const muted = Color(0xFF64748B);
  static const line = Color(0xFFE5E7EB);
  static const bg = Color(0xFFF4F6FB);
  static const soft = Color(0xFFE8EEFB);
}

enum RestChipTone { green, blue, amber, red, slate, glass }

/// Etiqueta redonda de estado.
class RestChip extends StatelessWidget {
  const RestChip(this.label, {super.key, this.tone = RestChipTone.slate, this.icon});

  final String label;
  final RestChipTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      RestChipTone.green => (const Color(0xFFDCFCE7), const Color(0xFF166534)),
      RestChipTone.blue => (const Color(0xFFE8EEFB), RestUi.navy),
      RestChipTone.amber => (const Color(0xFFFEF3C7), const Color(0xFF92400E)),
      RestChipTone.red => (const Color(0xFFFEE2E2), const Color(0xFFB91C1C)),
      RestChipTone.slate => (const Color(0xFFE2E8F0), const Color(0xFF334155)),
      RestChipTone.glass => (Colors.white.withValues(alpha: .18), Colors.white),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 13, color: fg), const SizedBox(width: 4)],
        Flexible(
          child: Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg)),
        ),
      ]),
    );
  }
}

/// Logo cuadrado; si no hay imagen o no carga, muestra un icono de local.
class RestLogo extends StatelessWidget {
  const RestLogo({super.key, this.url, this.size = 64});

  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallback = Icon(Icons.storefront_rounded, size: size * .5, color: RestUi.navy);
    final u = (url ?? '').trim();
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(size * .24),
      ),
      alignment: Alignment.center,
      child: u.isEmpty
          ? fallback
          : Image.network(u,
              width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback),
    );
  }
}

/// Cabecera azul con logo, nombre, subtítulo, etiquetas de estado y acciones opcionales.
class RestHero extends StatelessWidget {
  const RestHero({
    super.key,
    required this.name,
    this.subtitle = '',
    this.logoUrl,
    this.chips = const [],
    this.actions = const [],
    this.onClose,
    this.radius = 20,
  });

  final String name;
  final String subtitle;
  final String? logoUrl;
  final List<Widget> chips;
  final List<Widget> actions;
  final VoidCallback? onClose;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final narrow = box.maxWidth < 560;
      final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                color: Colors.white, fontSize: narrow ? 19 : 24, fontWeight: FontWeight.w800)),
        if (subtitle.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xDDFFFFFF), fontSize: 13)),
          ),
        if (chips.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Wrap(spacing: 8, runSpacing: 6, children: chips),
          ),
      ]);
      final logo = RestLogo(url: logoUrl, size: narrow ? 52 : 76);
      return Container(
        padding: EdgeInsets.all(narrow ? 14 : 22),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
              colors: [RestUi.navy, RestUi.blue],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(radius),
        ),
        child: narrow
            ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  logo,
                  const SizedBox(width: 12),
                  Expanded(child: text),
                  if (onClose != null)
                    IconButton(
                        onPressed: onClose,
                        tooltip: 'Cerrar',
                        icon: const Icon(Icons.close, color: Colors.white)),
                ]),
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: actions),
                ],
              ])
            : Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                logo,
                const SizedBox(width: 18),
                Expanded(child: text),
                if (actions.isNotEmpty) ...[
                  const SizedBox(width: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: actions),
                ],
                if (onClose != null)
                  IconButton(
                      onPressed: onClose,
                      tooltip: 'Cerrar',
                      icon: const Icon(Icons.close, color: Colors.white)),
              ]),
      );
    });
  }
}

/// Tarjeta blanca con icono, título y subtítulo.
class RestCard extends StatelessWidget {
  const RestCard({
    super.key,
    required this.title,
    required this.child,
    this.icon,
    this.subtitle,
    this.trailing,
    this.margin = const EdgeInsets.only(bottom: 16),
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget child;
  final Widget? trailing;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    // Material (no DecoratedBox) para que los ListTile de dentro pinten bien su fondo.
    return Padding(
      padding: margin,
      child: Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: RestUi.line),
        borderRadius: BorderRadius.circular(16),
      ),
      child: SizedBox(width: double.infinity, child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (icon != null) ...[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                  color: RestUi.soft, borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, size: 18, color: RestUi.navy),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Text(title,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w800, color: RestUi.ink)),
          ),
          if (trailing != null) trailing!,
        ]),
        if (subtitle != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(subtitle!,
                style: const TextStyle(fontSize: 12.5, color: RestUi.muted)),
          ),
        const SizedBox(height: 14),
        child,
      ]),
    ))));
  }
}

/// Fila de interruptor con título y descripción.
class RestSwitchRow extends StatelessWidget {
  const RestSwitchRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.first = false,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool first;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
          border: first ? null : const Border(top: BorderSide(color: Color(0xFFF1F5F9)))),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            const SizedBox(height: 2),
            Text(subtitle, style: const TextStyle(color: RestUi.muted, fontSize: 12)),
          ]),
        ),
        const SizedBox(width: 12),
        AdminSwitch(value: value, onChanged: onChanged),
      ]),
    );
  }
}

/// Tarjeta de cifra: etiqueta, valor grande y nota opcional.
class RestKpi extends StatelessWidget {
  const RestKpi({super.key, required this.label, required this.value, this.caption, this.icon});

  final String label;
  final String value;
  final String? caption;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: RestUi.line),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (icon != null) ...[Icon(icon, size: 15, color: RestUi.muted), const SizedBox(width: 5)],
          Expanded(
              child: Text(label,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: RestUi.muted, fontSize: 12.5))),
        ]),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: RestUi.ink)),
        ),
        if (caption != null)
          Text(caption!, style: const TextStyle(color: RestUi.muted, fontSize: 12)),
      ]),
    );
  }
}

/// Reparte [children] en una fila de columnas iguales si hay ancho; si no, en vertical.
class RestResponsiveRow extends StatelessWidget {
  const RestResponsiveRow({
    super.key,
    required this.children,
    this.breakpoint = 640,
    this.gap = 12,
    this.columns,
  });

  final List<Widget> children;
  final double breakpoint;
  final double gap;
  final int? columns;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth >= breakpoint) {
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) SizedBox(width: gap),
            Expanded(child: children[i]),
          ],
        ]);
      }
      return Column(children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) SizedBox(height: gap),
          children[i],
        ],
      ]);
    });
  }
}
