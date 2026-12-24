import 'package:flutter/material.dart';

import 'admin_ui.dart';

/// Tema único del panel, con las medidas de la maqueta
/// (docs/maquetas/flujo-panel/generador/estilos.css).
///
/// Todo estilo de componente lleva la familia: un `TextStyle` sin ella dentro de un
/// tema o de un `ButtonStyle` reemplaza al del tema y la letra sale en Roboto.
const adminFontFamily = 'Plus Jakarta Sans';

const _border = Color(0xFFD0D5DD);
const _outline = Color(0xFF7B8597);
const _offBg = Color(0xFFE9ECF1);
const _offInk = Color(0xFF8A94A6);

TextStyle _text(double size, FontWeight weight, [Color color = adminUiInk, double height = 1.4]) => TextStyle(
      inherit: false,
      textBaseline: TextBaseline.alphabetic,
      fontFamily: adminFontFamily,
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      letterSpacing: 0,
    );

ThemeData adminTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: adminUiBlue, surface: Colors.white)
      .copyWith(primary: adminUiBlue, onSurface: adminUiInk, onSurfaceVariant: adminUiMuted);
  final base = ThemeData(useMaterial3: true, colorScheme: scheme, fontFamily: adminFontFamily);

  TextStyle? of(TextStyle? s, {double? size, FontWeight? weight}) => s?.copyWith(
        fontFamily: adminFontFamily,
        fontSize: size,
        fontWeight: weight,
        letterSpacing: 0,
        height: 1.4,
      );
  final t = base.textTheme.apply(bodyColor: adminUiInk, displayColor: adminUiInk);
  final textTheme = t.copyWith(
    displayLarge: of(t.displayLarge),
    displayMedium: of(t.displayMedium),
    displaySmall: of(t.displaySmall),
    headlineLarge: of(t.headlineLarge),
    headlineMedium: of(t.headlineMedium),
    headlineSmall: of(t.headlineSmall, weight: FontWeight.w800),
    titleLarge: of(t.titleLarge, size: 18, weight: FontWeight.w800),
    // Desplegables.
    titleMedium: of(t.titleMedium, size: 13.5, weight: FontWeight.w500),
    titleSmall: of(t.titleSmall, weight: FontWeight.w700),
    // Campos de texto.
    bodyLarge: of(t.bodyLarge, size: 13.5, weight: FontWeight.w500),
    bodyMedium: of(t.bodyMedium, size: 14, weight: FontWeight.w500),
    bodySmall: of(t.bodySmall, size: 12, weight: FontWeight.w500),
    labelLarge: of(t.labelLarge, size: 13, weight: FontWeight.w800),
    labelMedium: of(t.labelMedium, weight: FontWeight.w700),
    labelSmall: of(t.labelSmall, weight: FontWeight.w700),
  );

  OutlineInputBorder input(Color color) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: color));

  // Botones (.bt).
  final buttonText = _text(13, FontWeight.w800, adminUiInk, 1.2);
  final buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));
  ButtonStyle button(ButtonStyle s, {double pad = 16}) => s.copyWith(
        minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
        padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: pad, vertical: 6)),
        shape: WidgetStatePropertyAll(buttonShape),
        textStyle: WidgetStatePropertyAll(buttonText),
        iconSize: const WidgetStatePropertyAll(18),
        visualDensity: VisualDensity.standard,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      );

  // El ancho del interruptor de Material 3 es fijo; solo se igualan los colores.
  Color on(Set<WidgetState> s, Color yes, Color no) => s.contains(WidgetState.selected) ? yes : no;

  return base.copyWith(
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    scaffoldBackgroundColor: const Color(0xFFF1F5F9),
    canvasColor: Colors.white,
    textTheme: textTheme,
    dividerColor: adminUiLine,
    dividerTheme: const DividerThemeData(color: adminUiLine),
    cardColor: Colors.white,
    cardTheme: CardThemeData(
      color: Colors.white,
      surfaceTintColor: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shadowColor: const Color(0x1A0F172A),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFFDDE6F0)),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: adminUiInk,
      surfaceTintColor: Colors.white,
      elevation: 0,
      centerTitle: false,
      toolbarHeight: 58,
      titleTextStyle: _text(14, FontWeight.w800),
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: Colors.white,
      // 44 de alto, como `.fl input`.
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12.5),
      // La etiqueta va siempre sobre el borde. Flutter la escala al 75 %: 14.67 se ve a 11.
      floatingLabelBehavior: FloatingLabelBehavior.always,
      labelStyle: _text(14.67, FontWeight.w600, adminUiMuted),
      floatingLabelStyle: _text(14.67, FontWeight.w600, adminUiMuted),
      hintStyle: _text(13.5, FontWeight.w500, const Color(0xFF98A2B3)),
      helperStyle: _text(11.5, FontWeight.w500, adminUiMuted),
      errorStyle: _text(11.5, FontWeight.w600, const Color(0xFFD92D20)),
      border: input(_border),
      enabledBorder: input(_border),
      disabledBorder: input(_border),
      focusedBorder: input(adminUiBlue),
      errorBorder: input(const Color(0xFFD92D20)),
      focusedErrorBorder: input(const Color(0xFFD92D20)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: button(FilledButton.styleFrom(disabledBackgroundColor: _offBg, disabledForegroundColor: _offInk)),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: button(ElevatedButton.styleFrom(disabledBackgroundColor: _offBg, disabledForegroundColor: _offInk)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: button(OutlinedButton.styleFrom(
              foregroundColor: adminUiInk,
              backgroundColor: Colors.white,
              disabledBackgroundColor: _offBg,
              disabledForegroundColor: _offInk))
          .copyWith(
              side: WidgetStateProperty.resolveWith(
                  (s) => BorderSide(color: s.contains(WidgetState.disabled) ? _offBg : _border))),
    ),
    textButtonTheme: TextButtonThemeData(
      style: button(TextButton.styleFrom(disabledForegroundColor: _offInk), pad: 12),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: const Color(0xFF334155),
        minimumSize: const Size(40, 40),
        maximumSize: const Size(44, 44),
        padding: const EdgeInsets.all(8),
        visualDensity: VisualDensity.standard,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        textStyle: WidgetStatePropertyAll(_text(12.5, FontWeight.w700, adminUiInk, 1.2)),
        minimumSize: const WidgetStatePropertyAll(Size(0, 38)),
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 14)),
        shape: WidgetStatePropertyAll(buttonShape),
        side: const WidgetStatePropertyAll(BorderSide(color: _border)),
        backgroundColor: WidgetStateProperty.resolveWith((s) => on(s, adminUiBlue, Colors.white)),
        foregroundColor: WidgetStateProperty.resolveWith((s) => on(s, Colors.white, adminUiInk)),
        visualDensity: VisualDensity.standard,
      ),
    ),
    // Píldoras (.pl).
    chipTheme: base.chipTheme.copyWith(
      showCheckmark: false,
      backgroundColor: Colors.white,
      selectedColor: adminUiBlueSoft,
      disabledColor: const Color(0xFFF2F4F7),
      side: WidgetStateBorderSide.resolveWith(
          (s) => BorderSide(color: on(s, adminUiBlueLine, const Color(0xFFE4E7EC)))),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 7),
      labelPadding: const EdgeInsets.symmetric(horizontal: 8),
      labelStyle: _text(12.5, FontWeight.w800,
          WidgetStateColor.resolveWith((s) => on(s, adminUiBlue, adminUiInk))),
      secondaryLabelStyle: _text(12.5, FontWeight.w800, adminUiBlue),
      iconTheme: const IconThemeData(size: 16),
      shape: const StadiumBorder(),
    ),
    tabBarTheme: TabBarThemeData(
      labelStyle: _text(13, FontWeight.w800, adminUiBlue),
      unselectedLabelStyle: _text(13, FontWeight.w700, adminUiMuted),
      labelColor: adminUiBlue,
      unselectedLabelColor: adminUiMuted,
      labelPadding: const EdgeInsets.symmetric(horizontal: 14),
      dividerColor: adminUiLine,
      indicatorSize: TabBarIndicatorSize.tab,
      indicator: const UnderlineTabIndicator(borderSide: BorderSide(color: adminUiBlue, width: 2.5)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => on(s, Colors.white, _outline)),
      trackColor: WidgetStateProperty.resolveWith((s) => on(s, adminUiBlue, const Color(0xFFE2E6EE))),
      trackOutlineColor: WidgetStateProperty.resolveWith((s) => on(s, adminUiBlue, _outline)),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      side: const BorderSide(color: _outline, width: 2),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      elevation: 12,
      barrierColor: const Color(0x8C0F172A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      titleTextStyle: _text(18, FontWeight.w800),
      contentTextStyle: _text(13.5, FontWeight.w500),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: adminUiInk,
      titleTextStyle: _text(13.5, FontWeight.w800),
      subtitleTextStyle: _text(12, FontWeight.w500, adminUiMuted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14),
      minVerticalPadding: 8,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: Colors.white,
      surfaceTintColor: Colors.white,
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFE4E9F2)),
      ),
      textStyle: _text(13, FontWeight.w700),
      labelTextStyle: WidgetStatePropertyAll(_text(13, FontWeight.w700)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: adminUiInk,
      contentTextStyle: _text(13, FontWeight.w600, Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  );
}
