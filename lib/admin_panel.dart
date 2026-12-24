import 'dart:math' as math;
import 'admin_sales_advisors.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/admin_friendly_error.dart';
import 'core/admin_friendly_labels.dart';
import 'core/admin_money.dart';
import 'admin_push_target.dart';
import 'core/admin_page_visibility.dart';
import 'core/admin_ui.dart';
import 'core/admin_zone_clock.dart';

import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show ResizeMode, TransformOptions;

import 'core/supabase_client.dart';
import 'admin_passenger_identity.dart';
import 'admin_passenger_verification.dart';
import 'admin_csv_download.dart';
import 'admin_trip_ranking_export.dart';
import 'admin_runtime_scope.dart';
import 'admin_control_sections.dart';
import 'admin_comm_support_avisos.dart';
import 'core/admin_responsive.dart';
import 'admin_services_board.dart';
import 'admin_rules.dart';
import 'admin_config_pages.dart';
import 'admin_rain_status_card.dart';
import 'admin_driver_phone_test_card.dart';
import 'admin_document_review_section.dart';
import 'admin_face_pilot_results_card.dart';
import 'admin_document_read_section.dart';
import 'admin_services_dialogs.dart';
import 'admin_services_model.dart';
import 'admin_app_update.dart';
import 'admin_default_zone.dart';
import 'admin_driver_levels.dart';
import 'admin_driver_tutorials.dart';
import 'admin_driver_requests.dart';
import 'admin_landing_banners.dart';
import 'admin_debt_management.dart';
import 'admin_wallets.dart';
import 'admin_operators.dart';
import 'admin_operator_fares.dart';
import 'admin_operator_payments.dart';
import 'admin_operator_subscriptions.dart';
import 'admin_single_app_release.dart';
import 'admin_audit_sandbox.dart';
import 'admin_load_lab.dart';
import 'admin_driver_subscriptions.dart';
import 'admin_home.dart';
import 'admin_shell.dart';
import 'admin_marketplace.dart';
import 'admin_marketplace_requirements.dart';
import 'admin_marketplace_phase2.dart';
import 'admin_delivery_unified.dart';
import 'admin_delivery_settlements.dart';
import 'admin_driver_priority.dart';
import 'admin_driver_championship.dart';
import 'admin_trip_integrity.dart';
import 'admin_benefits.dart';
import 'admin_dynamic_pricing.dart';
import 'admin_detail_dialogs.dart';
import 'admin_environment_reports.dart';
import 'admin_environment_audit.dart';
import 'admin_manual_identity.dart';

const Color adminBlue = Color(0xFF2563EB);
const Color adminDark = Color(0xFF0F172A);
const Color adminMuted = Color(0xFF64748B);
const Color adminBg = Color(0xFFF1F5F9);
const Color adminNavy = Color(0xFF0B1220);
const Color adminNavySoft = Color(0xFF111C31);
const Color adminCyan = Color(0xFF22D3EE);

ThemeData _expressAdminTheme(BuildContext context) {
  final base = Theme.of(context);
  final scheme = ColorScheme.fromSeed(
    seedColor: adminBlue,
    brightness: Brightness.light,
    surface: Colors.white,
  ).copyWith(primary: adminBlue);

  OutlineInputBorder inputBorder(Color color) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: color),
      );

  return base.copyWith(
    colorScheme: scheme,
    scaffoldBackgroundColor: adminBg,
    canvasColor: Colors.white,
    textTheme: base.textTheme.apply(fontFamily: 'Plus Jakarta Sans').copyWith(
          // Texto base de 14 px: los desplegables y las listas heredan este tamaño.
          titleMedium: base.textTheme.titleMedium?.copyWith(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          bodyLarge: base.textTheme.bodyLarge?.copyWith(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 14,
          ),
        ),
    dividerColor: const Color(0xFFEAECF0),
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
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: adminDark,
      surfaceTintColor: Colors.white,
      elevation: 0,
      centerTitle: false,
      toolbarHeight: 60,
      titleTextStyle: TextStyle(
        color: adminDark,
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 15,
        fontWeight: FontWeight.w900,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      labelStyle: const TextStyle(color: adminMuted, fontSize: 11),
      hintStyle: const TextStyle(color: Color(0xFF98A2B3), fontSize: 11),
      border: inputBorder(const Color(0xFFD0D5DD)),
      enabledBorder: inputBorder(const Color(0xFFD0D5DD)),
      focusedBorder: inputBorder(adminBlue),
      errorBorder: inputBorder(const Color(0xFFD92D20)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        side: const BorderSide(color: Color(0xFFD0D5DD)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        foregroundColor: adminDark,
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: const Size(38, 38),
        maximumSize: const Size(42, 42),
        padding: const EdgeInsets.all(8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: Colors.white,
      selectedColor: const Color(0xFFEAF2FF),
      disabledColor: const Color(0xFFF2F4F7),
      side: const BorderSide(color: Color(0xFFE4E7EC)),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      labelStyle: const TextStyle(
        color: adminDark,
        fontSize: 10,
        fontWeight: FontWeight.w700,
      ),
      secondaryLabelStyle: const TextStyle(
        color: adminBlue,
        fontSize: 10,
        fontWeight: FontWeight.w900,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      elevation: 12,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      titleTextStyle: const TextStyle(
        inherit: false,
        color: adminDark,
        fontSize: 18,
        fontWeight: FontWeight.w800,
      ),
      contentTextStyle: const TextStyle(
        inherit: false,
        color: adminDark,
        fontSize: 13.5,
        height: 1.4,
        fontWeight: FontWeight.w500,
      ),
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: adminDark,
      titleTextStyle: TextStyle(
        inherit: false,
        color: adminDark,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
      subtitleTextStyle: TextStyle(
        inherit: false,
        color: adminMuted,
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
      ),
      contentPadding: EdgeInsets.symmetric(horizontal: 14),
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
      textStyle: const TextStyle(
        inherit: false,
        color: adminDark,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: adminDark,
      contentTextStyle: const TextStyle(
        color: Colors.white,
        fontSize: 11,
        fontWeight: FontWeight.w600,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  );
}

/// El tema va por encima del panel para que también lo usen sus ventanas.
class ExpressAdminPanel extends StatelessWidget {
  final VoidCallback onExit;

  const ExpressAdminPanel({super.key, required this.onExit});

  @override
  Widget build(BuildContext context) =>
      Theme(data: _expressAdminTheme(context), child: _ExpressAdminPanel(onExit: onExit));
}

class _ExpressAdminPanel extends StatefulWidget {
  final VoidCallback onExit;

  const _ExpressAdminPanel({required this.onExit});

  @override
  State<_ExpressAdminPanel> createState() => _ExpressAdminPanelState();
}

class _ExpressAdminPanelState extends State<_ExpressAdminPanel> {
  int section = 0;
  int revision = 0;
  late String adminChannel;
  bool allowPreview = true;
  bool allowProduction = true;
  final Map<int, String> _sectionEnvironmentFilters = <int, String>{};
  String? liveZoneId;
  String? selectedLiveTripId;

  // Estado de los viajes en la lista y en la exportación: null = todos.
  // Estado de conductores (por defecto, pendientes) y de usuarios (null = todos).
  String driverStatus = 'pending';
  String? userStatus;

  String? usersZoneId;
  String? usersCity;
  String? usersRegionDepartment;

  String? adminCountryCode;
  String? adminZoneId;
  Map<String, dynamic> adminAccess = const {};
  // Pestaña de Billeteras que pide un aviso del teléfono: 1 retiros, 2 recargas.
  int _walletsTab = 0;

  /// Pestaña abierta en cada módulo; se conserva al cambiar de ciudad o de entorno.
  final Map<int, int> _moduleTabs = {};

  /// Restaurante o Súper encendidos (o en «Muy pronto») en la ciudad; null mientras no se sabe.
  bool? _localServices;

  /// Entradas del menú con lo que esta cuenta puede abrir.
  List<(String, List<AdminMenuItem>)> get _menu => [
        for (final (group, items) in adminMenu)
          (group, [
            for (final item in items)
              if (item.sections.first != 23 || _localServices != false)
                AdminMenuItem(item.label, item.icon, item.sections.where(_allowedSections.contains).toList()),
          ].where((item) => item.sections.isNotEmpty).toList()),
      ].where((group) => group.$2.isNotEmpty).toList();

  bool get _readOnly => adminAccess['read_only'] == true;

  /// Permiso fino del operador. El administrador completo puede todo.
  bool _can(String permission) {
    if (_readOnly) return false;
    if (adminAccess['role'] == 'super_admin') return true;
    final raw = adminAccess['allowed_permissions'];
    return raw is List && raw.map((e) => e.toString()).contains(permission);
  }
  static const Set<int> _environmentFilteredSections = <int>{
    0, 1, 2, 3, 4, 5, 6, 7, 9, 13, 15, 16, 18, 21, 22, 23, 24, 25, 26, 29, 30,
    31, 33, 34, 35, 36, 39, 40, 41, 43, 44,
  };

  String _sectionChannel(int sectionIndex) {
    if (!_environmentFilteredSections.contains(sectionIndex)) {
      // Operational configuration has one shared source of truth.
      return 'production';
    }
    return _sectionEnvironmentFilters[sectionIndex] ?? adminChannel;
  }

  List<String> get _availableEnvironmentFilters => <String>[
        if (allowPreview && adminAccess['role'] == 'super_admin') 'preview',
        if (allowProduction) 'production',
      ];
  bool get _zoneScoped =>
      (adminAccess['zone_id'] ?? '').toString().trim().isNotEmpty;

  Set<String> get _allowedModules {
    final raw = adminAccess['allowed_modules'];
    if (raw is! List) return const <String>{};
    return raw
        .map((value) => value?.toString().trim() ?? '')
        .where((value) => value.isNotEmpty)
        .toSet();
  }

  static const Map<int, String> _sectionModuleKeys = {
    0: 'dashboard',
    1: 'live_operations',
    2: 'trips',
    3: 'delivery',
    4: 'drivers',
    5: 'users',
    6: 'safety_sos',
    7: 'zones',
    8: 'fares',
    9: 'payments',
    10: 'reports',
    11: 'settings',
    12: 'builds',
    13: 'manual_dispatch',
    14: 'audit',
    15: 'notifications',
    16: 'services',
    17: 'geo_safety',
    19: 'advanced_settings',
    20: 'test_environments',
    21: 'qa_load',
    22: 'subscriptions',
    23: 'marketplace',
    24: 'delivery_phase2',
    25: 'driver_priority',
    26: 'delivery_orders',
    28: 'dynamic_pricing',
    29: 'fares',
    30: 'marketplace',
    31: 'payments',
    32: 'operators',
    33: 'payments',
    34: 'marketplace',
    35: 'benefits',
    36: 'passenger_ads',
    38: 'payments',
    39: 'trips',
    40: 'drivers',
    41: 'notifications',
    42: 'notifications',
    43: 'trips',
    44: 'advanced_settings',
    45: 'settings',
  };

  bool _sectionAllowed(int index) {
    // Benefits administration is a central-admin feature and must remain
    // available to superadmins even when their legacy explicit module list
    // predates the new `benefits` key. RPCs still enforce the same role.
    if (index == 35 && adminAccess['role'] == 'super_admin') return true;
    // Publicidad de pasajeros: central marketing module for the passenger app.
    // Superadmins always see it, even before the `passenger_ads` key exists.
    if (index == 36 && adminAccess['role'] == 'super_admin') return true;
    // Asesores de ventas: solo super admin (el servidor lo vuelve a comprobar).
    if (index == 37) return adminAccess['role'] == 'super_admin';
    // Viajes sospechosos: revisión de irregularidades, solo super admin (el servidor lo vuelve a comprobar).
    if (index == 39) return adminAccess['role'] == 'super_admin';
    // Tutoriales en video para conductores: solo super admin (el servidor lo vuelve a comprobar).
    if (index == 42) return adminAccess['role'] == 'super_admin';
    // Identity review is already part of the driver record. The old standalone
    // identity entries are deliberately unreachable.
    if (index == 18 || index == 27) return false;
    // Configuración avanzada se repartió en los módulos (44 «Reglas de viajes» y Configuración).
    if (index == 19) return false;
    // Builds (Android) solo se usa en Producción; en Prueba no aparece en el menú.
    if (index == 12 && !allowProduction) return false;
    if (index == 32 && adminAccess['role'] != 'super_admin') return false;
    // El panel Delivery unificado requiere funciones centrales. Para operadores
    // se autoriza solo el listado de entregas (sección 3), restringido por zona.
    if (index == 23 && adminAccess['role'] == 'operator') return false;
    final module = _sectionModuleKeys[index];
    if (module == null) return false;
    final allowed = _allowedModules;
    // «Pedidos y viajes» junta Viajes, Envíos, Pedidos y Despacho manual: basta con tener uno.
    if (index == 43) {
      return const ['*', 'trips', 'delivery', 'delivery_orders', 'manual_dispatch'].any(allowed.contains);
    }
    return allowed.contains('*') || allowed.contains(module);
  }

  Set<int> get _allowedSections =>
      _sectionModuleKeys.keys.where(_sectionAllowed).toSet();
  // Android releases belong to the entire Express app, never to a
  // country, city or service zone. Operational sections still require scope.
  // These administration modules cover the entire Express system rather than
  // an operational country, zone, or a separate Preview/Production mode.
  static const Set<int> _globalSections = {
    10,
    11,
    12,
    14,
    32,
    42,
    45,
  }; // Reports, Configuración, Builds, Audit, Operadores, Tutoriales, Enlaces
  static bool _requiresZoneScope(int selectedSection) =>
      !_globalSections.contains(selectedSection);

  bool get _scopeReady =>
      adminCountryCode != null &&
      adminCountryCode!.isNotEmpty &&
      adminZoneId != null &&
      adminZoneId!.isNotEmpty;

  Future<bool>? _authFuture;
  Future<({Map<String, dynamic> state, List<Map<String, dynamic>> zones})>?
      _liveFuture;
  // Refresco automático del mapa de operaciones (ver _autoRefreshLive).
  Timer? _liveTimer;
  Timer? _servicesTimer;
  bool _liveRefreshInFlight = false;

  @override
  void initState() {
    super.initState();
    adminChannel = 'production';
    _authFuture = _authorized();
    _liveFuture = null;
    _liveTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => _autoRefreshLive(),
    );
    _servicesTimer = Timer.periodic(
      const Duration(seconds: 45),
      (_) => _refreshAttention(),
    );
  }

  @override
  void dispose() {
    adminPushTarget.removeListener(_openPushTarget);
    _liveTimer?.cancel();
    _servicesTimer?.cancel();
    super.dispose();
  }

  static const sections = <(String, IconData)>[
    ('Dashboard', Icons.dashboard_rounded),
    ('Operación en vivo', Icons.map_rounded),
    ('Viajes', Icons.local_taxi_rounded),
    ('Delivery', Icons.local_shipping_rounded),
    ('Conductores', Icons.drive_eta_rounded),
    ('Clientes', Icons.people_rounded),
    ('Seguridad / SOS', Icons.shield_rounded),
    ('Zonas y cobertura', Icons.hexagon_outlined),
    ('Tarifas', Icons.payments_outlined),
    ('Pagos / Billetera', Icons.account_balance_wallet_rounded),
    ('Reportes', Icons.bar_chart_rounded),
    ('Configuración', Icons.settings_rounded),
    ('Builds', Icons.build_circle_outlined),
    ('Despacho manual', Icons.alt_route_rounded),
    ('Auditoría', Icons.history_rounded),
    ('Notificaciones / Avisos', Icons.notifications_active_rounded),
    ('Servicios', Icons.apps_rounded),
    ('Cobertura y seguridad', Icons.gpp_good_rounded),
    ('Verificación de identidad', Icons.verified_user_rounded),
    ('Configuración avanzada', Icons.tune_rounded),
    ('Cuentas de prueba', Icons.science_rounded),
    ('Prueba de carga', Icons.speed_rounded),
    ('Suscripciones', Icons.workspace_premium_rounded),
    ('Restaurantes y Delivery', Icons.storefront_rounded),
    ('Delivery Fase 2 / Express Plus', Icons.delivery_dining_rounded),
    ('Prioridad conductores', Icons.workspace_premium_outlined),
    ('Pedidos Delivery', Icons.receipt_long_rounded),
    ('Verificación manual', Icons.fact_check_outlined),
    ('Demanda y precios', Icons.trending_up_rounded),
    ('Campeonato Express', Icons.emoji_events_outlined),
    ('Restaurantes', Icons.restaurant_rounded),
    ('Liquidaciones de restaurantes', Icons.receipt_long_rounded),
    ('Operadores', Icons.admin_panel_settings_rounded),
    ('Deudas y ajustes', Icons.account_balance_wallet_outlined),
    ('Requisitos de restaurantes', Icons.fact_check_outlined),
    ('Beneficios Express', Icons.card_giftcard_outlined),
    ('Banners publicitarios', Icons.campaign_rounded),
    ('Asesores de ventas', Icons.badge_rounded),
    ('Billeteras', Icons.account_balance_wallet_rounded),
    ('Viajes sospechosos', Icons.policy_outlined),
    ('Solicitudes de conductores', Icons.how_to_reg_rounded),
    ('Soporte', Icons.support_agent_rounded),
    ('Tutoriales', Icons.school_rounded),
    ('Pedidos y viajes', Icons.receipt_long_rounded),
    ('Reglas de viajes', Icons.tune_rounded),
    ('Enlaces y redes', Icons.link_rounded),
  ];

  AdminDefaultZone? _defaultZone;
  bool _savingDefaultZone = false;

  /// Abre en la zona fijada, si sigue activa y esta cuenta puede verla.
  Future<void> _applyDefaultZone(AdminDefaultZone? saved) async {
    _defaultZone = saved;
    if (saved == null || adminZoneId != null) return;
    try {
      final zones = _list(await supabase.rpc(
        'admin_zone_list_for_country',
        params: {'p_country_code': saved.country},
      ));
      final zone = zones.where((row) => row['id']?.toString() == saved.zoneId).firstOrNull;
      if (zone == null) {
        _defaultZone = null;
        return;
      }
      _zoneNames[saved.zoneId] = (zone['name'] ?? '').toString();
      adminCountryCode = saved.country;
      adminZoneCountry = saved.country;
      adminZoneId = saved.zoneId;
      liveZoneId = saved.zoneId;
    } catch (_) {
      // Sin respuesta: el panel abre como siempre, para elegir la zona a mano.
    }
  }

  Future<void> _saveDefaultZone(AdminDefaultZone? value) async {
    final messenger = ScaffoldMessenger.of(context);
    final name = _zoneNames[value?.zoneId] ?? 'esta zona';
    setState(() => _savingDefaultZone = true);
    try {
      await AdminDefaultZone.save(value);
      _defaultZone = value;
      messenger.showSnackBar(SnackBar(
        content: Text(value == null
            ? 'Quitaste la zona predeterminada.'
            : 'Listo: el panel abrirá siempre en $name.'),
      ));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    } finally {
      if (mounted) setState(() => _savingDefaultZone = false);
    }
  }

  Future<bool> _authorized() async {
    final savedZone = AdminDefaultZone.load();
    final value = await supabase.rpc('admin_access_context');
    if (value is! Map) return false;
    final access = Map<String, dynamic>.from(value);
    if (access['allowed'] != true) return false;

    final runtime = access['runtime_environment']?.toString();
    if (runtime != 'preview' && runtime != 'production') return false;
    // The account's runtime is the default data filter, not a panel-wide lock.
    // Allowed channels are available inside each operational section.

    adminAccess = access;
    adminChannel = runtime!;
    allowPreview = access['allow_preview'] == true &&
        access['role'] == 'super_admin';
    allowProduction = access['allow_production'] == true;
    final availableEnvironments = _availableEnvironmentFilters;
    if (availableEnvironments.isEmpty) {
      return false;
    }
    for (final environment in availableEnvironments) {
      if (await supabase.rpc(
            'admin_environment_allowed',
            params: {'p_channel': environment},
          ) !=
          true) {
        return false;
      }
    }
    final defaultFilter = availableEnvironments.contains(adminChannel)
        ? adminChannel
        : availableEnvironments.first;
    _setEnvironment(defaultFilter);

    final assignedZone = access['zone_id']?.toString();
    if (assignedZone != null && assignedZone.isNotEmpty) {
      adminCountryCode =
          access['country_code']?.toString().trim().toUpperCase();
      adminZoneCountry = adminCountryCode;
      adminZoneId = assignedZone;
      liveZoneId = adminZoneId;
    } else {
      await _applyDefaultZone(await savedZone);
    }
    // Un operador con solo Usuarios no debe aterrizar en Dashboard sin permiso.
    if (!_sectionAllowed(section)) {
      final available = _allowedSections.toList()..sort();
      if (available.isEmpty) return false;
      section = available.first;
      if (const {2, 3, 13, 26}.contains(section)) section = 43;
    }
    adminPushTarget.removeListener(_openPushTarget);
    adminPushTarget.addListener(_openPushTarget);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _openPushTarget();
      unawaited(_loadLocalServices());
      unawaited(_refreshAttention(force: true));
    });
    return true;
  }

  /// Emergencias abiertas de la zona. Antes se leía el panel completo
  /// (admin_dashboard_state_v2) cada 10 s solo para este campo.
  Future<List<Map<String, dynamic>>> _emergenciesList() async {
    if (!_scopeReady) return const [];
    final value = await supabase.rpc(
      'admin_emergencies_list_v1',
      params: {
        'p_channel': _sectionChannel(6),
        'p_zone_id': adminZoneId,
      },
    );
    return _list(value);
  }

  String get _scopeKey => '$adminZoneId|${_sectionChannel(0)}';
  String _pendingKey = '';
  DateTime? _pendingAt;

  /// Números del menú. «Pedidos y viajes» lo mantiene al día su lista; el resto se pide cada minuto.
  Future<void> _refreshAttention({bool force = false}) async {
    if (!mounted || !_scopeReady || !adminPageIsVisible()) return;
    final zone = adminZoneId!, channel = _sectionChannel(0), key = _scopeKey;
    if (section != 43 && section != 1 && section != 0 && _sectionAllowed(43)) {
      loadServices(channel, zone).then((_) {}, onError: (_) {});
    }
    final at = _pendingAt;
    if (!force && _pendingKey == key && at != null && DateTime.now().difference(at) < const Duration(seconds: 40)) return;
    if (_pendingKey != key) adminPending.value = const {};
    _pendingKey = key;
    _pendingAt = DateTime.now();
    final next = <int, int>{};
    // Si uno falla se conserva su último número: el menú nunca detiene el panel.
    Future<void> count(int section, Future<int> Function() read) async {
      if (!_sectionAllowed(section)) return;
      try {
        next[section] = await read();
      } catch (_) {
        next[section] = adminPending.value[section] ?? 0;
      }
    }

    final scope = {'p_channel': channel, 'p_zone_id': zone};
    await Future.wait([
      count(6, () async => (await _emergenciesList()).length),
      count(39, () async =>
          _list(await supabase.rpc('admin_trip_integrity_list', params: {...scope, 'p_status': 'pending'})).length),
      count(40, () async {
        final requests = _list(await supabase
            .rpc(AdminDriverRequestsRpc.list, params: {...scope, 'p_status': 'pending'}));
        // Los documentos por revisar son los del entorno de esta cuenta.
        if (channel != adminChannel || !(_centralAdmin || _can('drivers.review_documents'))) return requests.length;
        final documents = _map(await supabase
            .rpc('admin_document_review_overview_v1', params: {'p_status': 'pending', 'p_limit': 1}));
        return requests.length + ((_map(documents['counts'])['pending'] as num?)?.toInt() ?? 0);
      }),
      count(41, () async {
        final data = _map(await supabase.rpc(AdminCommRpc.tickets, params: {...scope, 'p_status': 'open'}));
        return _list(data['tickets']).where((t) => t['last_sender_role'] == 'user').length;
      }),
      count(38, () async {
        // La billetera solo mira el entorno de esta cuenta.
        if (channel != adminChannel) return 0;
        final data = _map(await supabase.rpc('admin_wallets_overview_v1', params: {'p_zone_id': zone}));
        int of(String key) => (_map(data[key])['count'] as num?)?.toInt() ?? 0;
        return of('pending_withdrawals') + of('pending_topups');
      }),
    ]);
    if (mounted && key == _scopeKey) adminPending.value = next;
  }

  /// Si la ciudad no tiene Restaurante ni Súper, su módulo no aparece en el menú.
  Future<void> _loadLocalServices() async {
    if (!_scopeReady || !_sectionAllowed(23)) return;
    final key = _scopeKey, channel = _sectionChannel(23), zone = adminZoneId!;
    bool? local;
    try {
      final active = await loadZoneServices(channel, zone);
      local = active.contains('rest') || active.contains('super');
      if (!local) {
        local = _list(await supabase
                .rpc('admin_zone_market_modules_v1', params: {'p_zone_id': zone, 'p_channel': channel}))
            .any((row) => row['state'] == 'coming_soon');
      }
    } catch (_) {
      local = null;
    }
    if (mounted && key == _scopeKey && local != _localServices) setState(() => _localServices = local);
  }

  /// Todo lo que cambia al ver otra ciudad u otros datos.
  void _changeScope(VoidCallback change) {
    setState(() {
      change();
      selectedLiveTripId = null;
      _localServices = null;
      revision++;
      _liveFuture = _scopeReady && section == 1 ? _liveState() : null;
    });
    unawaited(_loadLocalServices());
    unawaited(_refreshAttention(force: true));
  }

  void _setEnvironment(String value) {
    for (final index in _environmentFilteredSections) {
      _sectionEnvironmentFilters[index] = value;
    }
  }

  /// Todos los servicios de hoy. Si fallan, el Dashboard y el mapa siguen funcionando sin ellos.
  Future<({List<ServiceRow> rows, List<String> kinds})> _services(int from) async {
    if (!_scopeReady || !_sectionAllowed(43)) return (rows: <ServiceRow>[], kinds: <String>[]);
    try {
      final loaded = await Future.wait<Object>([
        loadServices(_sectionChannel(from), adminZoneId!),
        loadZoneServices(_sectionChannel(from), adminZoneId!),
      ]);
      final rows = loaded[0] as List<ServiceRow>;
      return (rows: rows, kinds: visibleKinds(loaded[1] as Set<String>, rows));
    } catch (_) {
      return (rows: <ServiceRow>[], kinds: <String>[]);
    }
  }

  Future<Map<String, dynamic>> _dashboardWithServices() async {
    final loaded = await Future.wait<Object>([_dashboardState(0), _services(0)]);
    final services = loaded[1] as ({List<ServiceRow> rows, List<String> kinds});
    return {...loaded[0] as Map<String, dynamic>, 'services': services.rows, 'service_kinds': services.kinds};
  }

  Future<Map<String, dynamic>> _dashboardState(int sectionIndex) async {
    if (!_scopeReady) return <String, dynamic>{};
    final value = await supabase.rpc(
      'admin_dashboard_state_v2',
      params: {
        'p_channel': _sectionChannel(sectionIndex),
        'p_zone_id': adminZoneId,
      },
    );
    return value is Map
        ? Map<String, dynamic>.from(value)
        : <String, dynamic>{};
  }

  Future<({Map<String, dynamic> state, List<Map<String, dynamic>> zones})>
      _liveState() async {
    if (!_scopeReady) {
      return (state: <String, dynamic>{}, zones: <Map<String, dynamic>>[]);
    }
    final loaded = await Future.wait<Object>([_dashboardState(1), _services(1)]);
    final state = loaded[0] as Map<String, dynamic>;
    final services = loaded[1] as ({List<ServiceRow> rows, List<String> kinds});
    state['services'] = await _servicesForMap(services.rows, state);
    state['service_kinds'] = services.kinds;
    final zones = await _liveZonesCached();
    await _attachDriverMapPhotos(state);
    await _attachTripPassengerPhotos(state);
    return (state: state, zones: zones);
  }

  // Puntos de lo que todavía busca conductor: no cambian, así que se piden una sola vez.
  final Map<String, Map<String, dynamic>> _searchPoints = {};

  /// Servicios en curso con los nombres de campo que usa el mapa.
  Future<List<Map<String, dynamic>>> _servicesForMap(
    List<ServiceRow> rows,
    Map<String, dynamic> state,
  ) async {
    final open = rows.where((p) => const {'busca', 'asig', 'curso'}.contains(p['state'])).toList();
    final trips = {for (final t in _list(state['active_trips'])) '${t['id']}': t};
    final deliveries = {
      for (final d in _list(state['active_deliveries']))
        '${d['id']}': {
          ...d,
          'destination_latitude': d['dropoff_latitude'],
          'destination_longitude': d['dropoff_longitude'],
        },
    };
    final result = <Map<String, dynamic>>[];
    final missing = open.where((p) =>
        !trips.containsKey('${p['trip_id']}') &&
        !deliveries.containsKey('${p['delivery_id']}') &&
        !_searchPoints.containsKey('${p['id']}')).take(20);
    await Future.wait(missing.map((p) async {
      try {
        final detail = await serviceDetailOf(_sectionChannel(1), '${p['id']}');
        final points = _map(detail['points']);
        _searchPoints['${p['id']}'] = {
          'pickup_latitude': points['pickup_lat'],
          'pickup_longitude': points['pickup_lng'],
          'destination_latitude': points['drop_lat'],
          'destination_longitude': points['drop_lng'],
        };
      } catch (_) {}
    }));
    for (final p in open) {
      final base = trips['${p['trip_id']}'] ?? deliveries['${p['delivery_id']}'] ?? _searchPoints['${p['id']}'] ?? const {};
      result.add({
        ...base,
        ...p,
        // El mapa enlaza por viaje: así siguen funcionando la foto, la ruta y el viaje en espera.
        'live_id': '${p['trip_id'] ?? p['id']}',
        'status': base['status'] ?? p['raw_status'],
        'passenger_name': p['customer_name'],
        'pickup_address': serviceFrom(p),
        'destination_address': p['destination'],
      });
    }
    return result;
  }

  // URLs firmadas de fotos de conductores, reutilizadas entre recargas para que el
  // navegador no vuelva a bajar la misma foto cada vez que se abre el mapa.
  final Map<String, _DriverMapPhotoUrls> _driverMapPhotoCache = {};

  // Fotos de perfil para el mapa de operaciones. El RPC solo devuelve rutas de
  // conductores que esta cuenta ya puede ver. Se pide primero una miniatura de
  // 160 px y el original queda como respaldo si la miniatura no carga.
  // Zonas del país: casi nunca cambian; el mapa en vivo las pide como máximo cada 10 min.
  List<Map<String, dynamic>>? _liveZonesCache;
  String _liveZonesKey = '';
  DateTime? _liveZonesAt;

  Future<List<Map<String, dynamic>>> _liveZonesCached() async {
    final key = adminCountryCode ?? '';
    final at = _liveZonesAt;
    if (_liveZonesCache != null &&
        _liveZonesKey == key &&
        at != null &&
        DateTime.now().difference(at) < const Duration(minutes: 10)) {
      return _liveZonesCache!;
    }
    final zones = await _filterZones();
    _liveZonesCache = zones;
    _liveZonesKey = key;
    _liveZonesAt = DateTime.now();
    return zones;
  }

  // Rutas de fotos de conductores: cambian solo al subir una foto nueva, así que
  // el mapa en vivo las pide como máximo cada 5 min (no en cada tick de 10 s).
  Object? _photoRowsCache;
  String _photoRowsKey = '';
  DateTime? _photoRowsAt;

  Future<Object?> _driverMapPhotoRows() async {
    final channel = _sectionChannel(1);
    final key = '$channel|${adminZoneId ?? ''}';
    final at = _photoRowsAt;
    if (at != null &&
        _photoRowsKey == key &&
        DateTime.now().difference(at) < const Duration(minutes: 5)) {
      return _photoRowsCache;
    }
    final value = await supabase.rpc(
      'admin_driver_map_photos_v1',
      params: {
        'p_channel': channel,
        'p_zone_id': adminZoneId,
      },
    );
    _photoRowsCache = value;
    _photoRowsKey = key;
    _photoRowsAt = DateTime.now();
    return value;
  }

  Future<void> _attachDriverMapPhotos(Map<String, dynamic> state) async {
    final drivers = _list(state['drivers']);
    if (drivers.isEmpty) return;
    try {
      final value = await _driverMapPhotoRows();
      final photos = <String, _DriverMapPhotoUrls>{};
      if (value is List) {
        final entries = value.whereType<Map>().toList();
        final signed = await Future.wait<MapEntry<String, _DriverMapPhotoUrls>?>(
          entries.map((row) async {
            final id = row['user_id']?.toString() ?? '';
            final path = row['photo_path']?.toString().trim() ?? '';
            if (id.isEmpty || path.isEmpty) return null;
            final urls = await _signedDriverPhotoUrls(path);
            return urls == null ? null : MapEntry(id, urls);
          }),
        );
        for (final entry in signed) {
          if (entry != null) photos[entry.key] = entry.value;
        }
      }
      state['drivers'] = [
        for (final driver in drivers)
          {
            ...driver,
            'map_photo_url':
                photos[(driver['user_id'] ?? '').toString()]?.thumb,
            'map_photo_original_url':
                photos[(driver['user_id'] ?? '').toString()]?.original,
          },
      ];
    } catch (_) {
      // Sin fotos: los conductores siguen visibles con el icono de respaldo.
    }
  }

  /// Foto del pasajero de cada viaje activo, para el punto de recogida del
  /// mapa. Si falla, el punto muestra el icono de persona.
  Future<void> _attachTripPassengerPhotos(Map<String, dynamic> state) async {
    final trips = _list(state['active_trips']);
    if (trips.isEmpty) return;
    try {
      final value = await supabase.rpc(
        'admin_trip_passenger_photos_v1',
        params: {
          'p_channel': _sectionChannel(1),
          'p_zone_id': adminZoneId,
        },
      );
      final photos = <String, String>{};
      if (value is List) {
        for (final row in value.whereType<Map>()) {
          final id = row['user_id']?.toString() ?? '';
          final url = row['photo_url']?.toString().trim() ?? '';
          if (id.isNotEmpty && url.isNotEmpty) photos[id] = url;
        }
      }
      state['active_trips'] = [
        for (final trip in trips)
          {
            ...trip,
            'passenger_photo_url':
                photos[(trip['passenger_id'] ?? '').toString()],
          },
      ];
    } catch (_) {
      // Sin fotos: el punto de recogida usa el icono de persona.
    }
  }

  Future<_DriverMapPhotoUrls?> _signedDriverPhotoUrls(String path) async {
    final now = DateTime.now();
    final cached = _driverMapPhotoCache[path];
    if (cached != null &&
        cached.expiresAt.isAfter(now.add(const Duration(minutes: 10)))) {
      return cached;
    }
    try {
      final bucket = supabase.storage.from('driver-onboarding');
      final original = await bucket.createSignedUrl(path, 3600);
      // La miniatura es opcional: si la transformación de imagen falla, el mapa
      // muestra la foto original en lugar de quedarse con el icono de respaldo.
      var thumb = original;
      try {
        thumb = await bucket.createSignedUrl(
          path,
          3600,
          transform: TransformOptions(
            width: 160,
            height: 160,
            resize: ResizeMode.cover,
          ),
        );
      } catch (_) {
        thumb = original;
      }
      final urls = _DriverMapPhotoUrls(
        thumb: thumb,
        original: original,
        expiresAt: now.add(const Duration(hours: 1)),
      );
      _driverMapPhotoCache[path] = urls;
      return urls;
    } catch (_) {
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> _driversPage(
    int offset,
    String search,
  ) async {
    if (!_scopeReady) return const [];
    final value = await supabase.rpc(
      'admin_driver_list_v5',
      params: {
        'p_channel': _sectionChannel(4),
        'p_zone_id': adminZoneId,
        'p_search': search.trim().isEmpty ? null : search.trim(),
        'p_limit': 50,
        'p_offset': offset,
        'p_status': driverStatus,
      },
    );
    return _list(value);
  }

  Future<int> _driversCount(String search) async {
    if (!_scopeReady) return 0;
    final value = await supabase.rpc(
      'admin_driver_count_v2',
      params: {
        'p_channel': _sectionChannel(4),
        'p_zone_id': adminZoneId,
        'p_search': search.trim().isEmpty ? null : search.trim(),
        'p_status': driverStatus,
      },
    );
    return (value as num?)?.toInt() ?? 0;
  }


  Future<List<Map<String, dynamic>>> _filterCountries() async {
    final value = await supabase.rpc('admin_country_list_scoped');
    return _list(value);
  }

  /// Ciudad elegida, para el resumen de filtros del teléfono.
  String? get _zoneLabel {
    final assigned = (adminAccess['zone_name'] ?? '').toString().trim();
    if (_zoneScoped && assigned.isNotEmpty) return assigned;
    return _zoneNames[adminZoneId];
  }

  final Map<String?, String> _zoneNames = {};

  Future<List<Map<String, dynamic>>> _filterZones() async {
    final country = adminCountryCode;
    if (country == null || country.isEmpty) return const [];

    final value = await supabase.rpc(
      'admin_zone_list_for_country',
      params: {'p_country_code': country},
    );
    final zones = _list(value);
    final before = _zoneLabel;
    for (final zone in zones) {
      _zoneNames[zone['id']?.toString()] = (zone['name'] ?? '').toString();
    }
    if (mounted && before != _zoneLabel) setState(() {});
    return zones;
  }

  Future<List<Map<String, dynamic>>> _usersPage(
    int offset,
    String search,
  ) async {
    if (!_scopeReady) return const [];
    final value = await supabase.rpc(
      'admin_customer_list_v1',
      params: {
        'p_channel': _sectionChannel(5),
        'p_zone_id': adminZoneId,
        'p_search': search.trim().isEmpty ? null : search.trim(),
        'p_limit': 50,
        'p_offset': offset,
        'p_status': userStatus,
      },
    );
    return value is Map ? _list(value['rows']) : const [];
  }

  Future<int> _usersCount(String search) async {
    if (!_scopeReady) return 0;
    final value = await supabase.rpc(
      'admin_customer_list_v1',
      params: {
        'p_channel': _sectionChannel(5),
        'p_zone_id': adminZoneId,
        'p_search': search.trim().isEmpty ? null : search.trim(),
        'p_limit': 1,
        'p_offset': 0,
        'p_status': userStatus,
      },
    );
    return value is Map ? (value['total'] as num?)?.toInt() ?? 0 : 0;
  }

  Future<Map<String, dynamic>> _customerDashboard() async {
    if (!_scopeReady) return const {};
    final value = await supabase.rpc(
      'admin_customer_dashboard_v1',
      params: {
        'p_channel': _sectionChannel(5),
        'p_zone_id': adminZoneId,
      },
    );
    return value is Map ? Map<String, dynamic>.from(value) : const {};
  }

  Future<Map<String, int>> _driverOverview() async {
    if (!_scopeReady) return const {};
    Future<int> count(String? status) async {
      final value = await supabase.rpc(
        'admin_driver_count_v2',
        params: {
          'p_channel': _sectionChannel(4),
          'p_zone_id': adminZoneId,
          'p_search': null,
          'p_status': status,
        },
      );
      return (value as num?)?.toInt() ?? 0;
    }

    final values = await Future.wait([
      count(null),
      count('pending'),
      count('approved'),
      count('rejected'),
      count('suspended'),
    ]);
    return {
      'total': values[0],
      'pending': values[1],
      'active': values[2],
      'inactive': values[3] + values[4],
    };
  }

  /// Pide todas las páginas (500 por vez, hasta 20 000 filas) de una lista del servidor.
  Future<List<Map<String, dynamic>>> _fetchAllPages(
    String rpc,
    Map<String, dynamic> params,
  ) async {
    const pageSize = 500;
    const maxRows = 20000;
    final rows = <Map<String, dynamic>>[];
    for (var offset = 0; offset < maxRows; offset += pageSize) {
      final value = await supabase.rpc(
        rpc,
        params: {...params, 'p_limit': pageSize, 'p_offset': offset},
      );
      final page = _list(value);
      rows.addAll(page);
      if (page.length < pageSize) break;
    }
    return rows;
  }

  /// Descarga TODOS los conductores de la zona activa con todos sus datos, sin importar el filtro de
  /// estado de la pantalla (la columna «Aprobación» permite filtrar en la hoja de cálculo).
  Future<void> _exportDrivers() async {
    final messenger = ScaffoldMessenger.of(context);
    if (!_scopeReady) return;
    try {
      final rows = await _fetchAllPages('admin_driver_export_v1', {
        'p_channel': _sectionChannel(4),
        'p_zone_id': adminZoneId,
        'p_search': null,
        'p_status': null,
      });
      if (rows.isEmpty) {
        messenger.showSnackBar(
          const SnackBar(content: Text('No hay conductores para exportar.')),
        );
        return;
      }
      adminDownloadTextFile(
        adminDriversFileName(day: DateTime.now()),
        adminDriversExportCsv(rows),
      );
      messenger.showSnackBar(
        SnackBar(content: Text('Se exportaron ${rows.length} conductores.')),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('No se pudo generar el archivo. Intenta de nuevo.'),
        ),
      );
    }
  }

  /// Exporta los clientes que pertenecen a la zona y al entorno seleccionados.
  Future<void> _exportUsers() async {
    final messenger = ScaffoldMessenger.of(context);
    if (!_scopeReady) return;
    try {
      final channel = _sectionChannel(5);
      final users = <Map<String, dynamic>>[];
      for (var offset = 0; offset < 20000; offset += 500) {
        final raw = await supabase.rpc('admin_customer_list_v1', params: {
          'p_channel': channel,
          'p_zone_id': adminZoneId,
          'p_search': null,
          'p_status': null,
          'p_limit': 500,
          'p_offset': offset,
        });
        final page = raw is Map ? _list(raw['rows']) : const <Map<String, dynamic>>[];
        users.addAll(page);
        if (page.length < 500) break;
      }
      if (users.isEmpty) {
        messenger.showSnackBar(
          const SnackBar(content: Text('No hay usuarios para exportar.')),
        );
        return;
      }
      final passengerRows = _list(await supabase.rpc(
        'admin_completed_trip_ranking_v1',
        params: {'p_channel': channel, 'p_zone_id': adminZoneId, 'p_role': 'passenger'},
      ));
      final driverRows = _list(await supabase.rpc(
        'admin_completed_trip_ranking_v1',
        params: {'p_channel': channel, 'p_zone_id': adminZoneId, 'p_role': 'driver'},
      ));
      adminDownloadTextFile(
        adminUsersFileName(day: DateTime.now()),
        adminUsersExportCsv(
          users,
          passengerRanking: adminRankingById(passengerRows),
          driverRanking: adminRankingById(driverRows),
        ),
      );
      messenger.showSnackBar(
        SnackBar(content: Text('Se exportaron ${users.length} clientes.')),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('No se pudo generar el archivo. Intenta de nuevo.'),
        ),
      );
    }
  }

  /// Chips de estado de conductores. Por defecto se ven los pendientes.
  /// «Activos» son los aprobados en modo conductor.
  Widget _driverStatusFilter() {
    void select(String value) {
      setState(() {
        driverStatus = value;
        revision++;
      });
    }

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        AdminPillChoice(
          label: 'Pendientes',
          selected: driverStatus == 'pending',
          showCheck: true,
          onSelected: (_) => select('pending'),
        ),
        AdminPillChoice(
          label: 'Activos',
          selected: driverStatus == 'approved',
          showCheck: true,
          onSelected: (_) => select('approved'),
        ),
        AdminPillChoice(
          label: 'Rechazados',
          selected: driverStatus == 'rejected',
          showCheck: true,
          onSelected: (_) => select('rejected'),
        ),
        AdminPillChoice(
          label: 'Suspendidos',
          selected: driverStatus == 'suspended',
          showCheck: true,
          onSelected: (_) => select('suspended'),
        ),
        // Conductores aprobados que hoy usan la app como pasajeros: se ven en
        // Pasajeros y vuelven a Activos cuando cambian a modo conductor.
        AdminPillChoice(
          label: 'En modo pasajero',
          selected: driverStatus == 'passenger_mode',
          showCheck: true,
          onSelected: (_) => select('passenger_mode'),
        ),
      ],
    );
  }

  /// Filtros de clientes respaldados por la consulta de la pantalla.
  Widget _userStatusFilter() {
    void select(String? value) {
      setState(() {
        userStatus = value;
        revision++;
      });
    }

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        AdminPillChoice(
          label: 'Todos',
          selected: userStatus == null,
          showCheck: true,
          onSelected: (_) => select(null),
        ),
        AdminPillChoice(
          label: 'Pendientes',
          selected: userStatus == 'pending',
          showCheck: true,
          onSelected: (_) => select('pending'),
        ),
        AdminPillChoice(
          label: 'Activos',
          selected: userStatus == 'active',
          showCheck: true,
          onSelected: (_) => select('active'),
        ),
        AdminPillChoice(
          label: 'Rechazados',
          selected: userStatus == 'rejected',
          showCheck: true,
          onSelected: (_) => select('rejected'),
        ),
        AdminPillChoice(
          label: 'Bloqueados',
          selected: userStatus == 'blocked',
          showCheck: true,
          onSelected: (_) => select('blocked'),
        ),
        AdminPillChoice(
          label: 'Suspendidos',
          selected: userStatus == 'suspended',
          showCheck: true,
          onSelected: (_) => select('suspended'),
        ),
        AdminPillChoice(
          label: 'Sin push',
          selected: userStatus == 'push_disabled',
          showCheck: true,
          onSelected: (_) => select('push_disabled'),
        ),
      ],
    );
  }

  /// Países y sus ciudades, para el selector.
  Future<List<Map<String, dynamic>>> _scopeCities() async {
    final countries = await _filterCountries();
    final lists = await Future.wait([
      for (final country in countries)
        supabase.rpc('admin_zone_list_for_country', params: {'p_country_code': country['country_code']}),
    ]);
    final zones = [for (final list in lists) ..._list(list)];
    for (final zone in zones) {
      _zoneNames[zone['id']?.toString()] = (zone['name'] ?? '').toString();
    }
    return zones;
  }

  Widget _scopePill() {
    final global = !_requiresZoneScope(section);
    final shared = !_environmentFilteredSections.contains(section);
    // Billeteras y deudas muestran siempre el entorno de la cuenta con la que se entró.
    final account = section == 38 || section == 33;
    final preview = account ? adminChannel == 'preview' : !shared && _sectionChannel(section) == 'preview';
    return AdminScopePill(
      city: global ? 'Todas las ciudades' : _zoneLabel ?? (_scopeReady ? 'Ciudad' : 'Elige la ciudad'),
      // Lo que no se separa por entorno lo dice, para no cambiar algo real creyendo que es de prueba.
      detail: _zoneScoped
          ? (_readOnly ? 'Tu ciudad · solo lectura' : 'Tu ciudad')
          : shared && !account
              ? 'Producción y Prueba'
              : preview
                  ? 'Prueba'
                  : 'Producción',
      preview: preview,
      onTap: _zoneScoped ? null : _openScope,
    );
  }

  Future<void> _openScope() {
    final cities = _scopeCities();
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (context, refresh) {
        void change(VoidCallback value) {
          _changeScope(value);
          refresh(() {});
        }

        Future<void> fix(AdminDefaultZone? zone) async {
          final saving = _saveDefaultZone(zone);
          refresh(() {});
          await saving;
          if (context.mounted) refresh(() {});
        }

        const head = TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: adminMuted);
        final fixed = _defaultZone?.zoneId == adminZoneId;
        return AlertDialog(
          title: const Text('¿Qué quieres ver?'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                const Text('Ciudad', style: head),
                FutureBuilder<List<Map<String, dynamic>>>(
                  future: cities,
                  builder: (context, snapshot) => snapshot.hasError
                      ? Padding(padding: const EdgeInsets.all(12), child: Text(friendlyError(snapshot.error)))
                      : !snapshot.hasData
                          ? const Padding(
                              padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()))
                          : Column(children: [
                              for (final zone in snapshot.data!)
                                AdminRadioRow(
                                  title: (zone['name'] ?? '').toString(),
                                  help: [
                                    (zone['country'] ?? '').toString(),
                                    if (_defaultZone?.zoneId == zone['id']?.toString()) 'el panel abre siempre aquí',
                                  ].join(' · '),
                                  selected: adminZoneId == zone['id']?.toString(),
                                  onTap: () => change(() {
                                    adminCountryCode = zone['country_code']?.toString().trim().toUpperCase();
                                    adminZoneCountry = adminCountryCode;
                                    adminZoneId = zone['id']?.toString();
                                    liveZoneId = adminZoneId;
                                  }),
                                ),
                            ]),
                ),
                if (_scopeReady)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: _savingDefaultZone
                          ? null
                          : () => fix(fixed ? null : AdminDefaultZone(adminCountryCode!, adminZoneId!)),
                      icon: Icon(fixed ? Icons.push_pin_rounded : Icons.push_pin_outlined, size: 18),
                      label: Text(fixed ? 'Quitar como predeterminada' : 'Abrir siempre en ${_zoneLabel ?? 'esta ciudad'}'),
                    ),
                  ),
                if (_availableEnvironmentFilters.length > 1) ...[
                  const SizedBox(height: 18),
                  const Text('Mostrar datos:', style: head),
                  _sectionEnvironmentFilter(change),
                ],
              ]),
            ),
          ),
          actions: [FilledButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Listo'))],
        );
      }),
    );
  }

  /// Producción o Prueba, para todo el panel. El servidor vuelve a comprobar que la cuenta pueda verlo.
  Widget _sectionEnvironmentFilter(void Function(VoidCallback) change) => Column(children: [
        for (final environment in _availableEnvironmentFilters.reversed)
          AdminRadioRow(
            title: environment == 'preview' ? 'Prueba' : 'Producción',
            help: environment == 'preview' ? 'Solo cuentas de prueba.' : 'Clientes y conductores reales.',
            selected: _sectionChannel(0) == environment,
            onTap: () => change(() => _setEnvironment(environment)),
          ),
      ]);

  void _refresh() {
    setState(() {
      revision++;
      _liveFuture = _scopeReady && section == 1 ? _liveState() : null;
    });
    unawaited(_refreshAttention(force: true));
  }

  // Refresco silencioso del mapa de operaciones: mientras estés en esa sección,
  // trae las posiciones cada 10 s sin vaciar lo que ya se ve. Si una recarga
  // falla, se conserva la última vista buena en lugar de mostrar error.
  void _autoRefreshLive() {
    if (!mounted ||
        section != 1 ||
        !_scopeReady ||
        _liveRefreshInFlight ||
        !adminPageIsVisible()) {
      return;
    }
    _liveRefreshInFlight = true;
    final next = _liveState();
    unawaited(
      next.then<void>((_) {
        if (mounted && section == 1) {
          setState(() => _liveFuture = next);
        }
      }, onError: (_) {}).whenComplete(() => _liveRefreshInFlight = false),
    );
  }

  /// Abre lo que avisó el teléfono, con su entorno, país y zona.
  void _openPushTarget() {
    final target = adminPushTarget.value;
    if (target == null || !mounted) return;
    final value = target.sections.where(_sectionAllowed).firstOrNull;
    adminPushTarget.value = null;
    if (value == null) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    setState(() {
      if (_availableEnvironmentFilters.contains(target.channel)) {
        _setEnvironment(target.channel);
      }
      if (!_zoneScoped && target.country != null && target.zoneId != null) {
        adminCountryCode = target.country;
        adminZoneCountry = target.country;
        adminZoneId = target.zoneId;
        liveZoneId = target.zoneId;
      }
      if (value == 43) {
        _servicesTab = 'Por atender';
        _servicesFocus = target.ref.isEmpty ? null : target.ref;
      }
      if (target.kind == 'driver') driverStatus = 'pending';
      if (target.kind == 'document') driverStatus = 'approved';
      _walletsTab = switch (target.kind) {
        'withdrawal' => 1,
        'topup' => 2,
        _ => 0,
      };
      selectedLiveTripId = null;
      _moduleTabs.remove(value);
      _localServices = null;
      revision++;
      section = value;
    });
    unawaited(_loadLocalServices());
    unawaited(_refreshAttention(force: true));
  }

  /// «Nuevo viaje» lleva a lo que está buscando conductor, para asignarlo a mano.
  void _newTrip() => _openServices(tab: 'Buscando');

  String _servicesTab = 'Por atender';
  String? _servicesFocus;

  void _openServices({String tab = 'Por atender', String? id}) {
    if (!_sectionAllowed(43)) return;
    setState(() {
      _servicesTab = tab;
      _servicesFocus = id;
      revision++;
      section = 43;
    });
  }

  Future<void> _openServiceCard(String id, int from) => showServiceDialog(
        context,
        channel: _sectionChannel(from),
        id: id,
        superAdmin: adminAccess['role'] == 'super_admin' && !_readOnly,
        onChanged: _refresh,
      );

  void _goTo(int value) {
    if (!_sectionAllowed(value)) return;
    if (value == 43) return _openServices();
    setState(() {
      if (value == 1 && section != 1 && _scopeReady) {
        _liveFuture = _liveState();
      }
      _walletsTab = 0;
      _moduleTabs.remove(value);
      section = value;
    });
  }

  Future<void> _driverStatus(String id, String status) async {
    try {
      await supabase.rpc(
        'admin_set_driver_approval_v2',
        params: {
          'p_user_id': id,
          'p_status': status,
          'p_channel': _sectionChannel(4),
        },
      );
      if (!mounted) return;
      _refresh();
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Conductor: ' + status)));
    } catch (e) {
      if (!mounted) return;
      _errorSnack(e);
    }
  }

  Future<void> _accountStatus(String id, String status) async {
    try {
      await supabase.rpc(
        'admin_set_account_status_v2',
        params: {
          'p_user_id': id,
          'p_status': status,
          'p_channel': _sectionChannel(5),
        },
      );
      if (!mounted) return;
      _refresh();
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Cuenta: ' + status)));
    } catch (e) {
      if (!mounted) return;
      _errorSnack(e);
    }
  }

  void _errorSnack(Object error) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(friendlyError(error))));
  }

  Future<bool> _resolveEmergency(String id) async {
    try {
      final result = _map(await supabase.rpc(
        'admin_resolve_emergency_v3',
        params: {'p_emergency_id': id, 'p_channel': _sectionChannel(6)},
      ));
      if (!mounted) return false;
      _refresh();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_resolveMessage(result))),
      );
      return true;
    } catch (e) {
      if (!mounted) return false;
      _errorSnack(e);
      return false;
    }
  }

  /// Texto del resultado de admin_resolve_emergency_v3: indica si el viaje
  /// volvió a su servicio normal o sigue en emergencia por otra alerta.
  String _resolveMessage(Map<String, dynamic> result) {
    if (result['already_closed'] == true) {
      return 'Esta alerta ya estaba resuelta.';
    }
    if (result['trip_resumed'] == true) {
      return 'Alerta resuelta. El viaje se reanudó.';
    }
    if (result['trip_status'] == 'emergency') {
      return 'Alerta resuelta. El viaje sigue en emergencia porque hay otra alerta abierta.';
    }
    return 'Alerta resuelta.';
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _authFuture ??= _authorized(),
      builder: (context, auth) {
        if (auth.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: adminBg,
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (auth.data != true) {
          return _Unauthorized(onExit: widget.onExit);
        }

        return LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 1180;

              return Scaffold(
                backgroundColor: adminBg,
                appBar: compact
                    ? AppBar(
                        titleSpacing: 0,
                        title: Text(adminMenuItemOf(section)?.label ?? sections[section].$1,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        actions: [
                          ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: math.min(230, constraints.maxWidth * .42)),
                            child: Center(child: _scopePill()),
                          ),
                          _accountMenu(compact: true),
                        ],
                      )
                    : null,
                drawer: compact
                    ? Drawer(
                        backgroundColor: adminNavy,
                        child: Builder(builder: (drawerContext) => _navigation((value) {
                              Navigator.pop(drawerContext);
                              _goTo(value);
                            })),
                      )
                    : null,
                bottomNavigationBar: compact
                    ? Builder(builder: (context) => AdminBottomBar(
                          selected: section,
                          items: [for (final group in _menu) ...group.$2],
                          onSelected: _goTo,
                          onMore: () => Scaffold.of(context).openDrawer(),
                        ))
                    : null,
                body: Row(
                  children: [
                    if (!compact) SizedBox(width: 248, child: _navigation(_goTo)),
                    Expanded(
                      child: Column(
                        children: [
                          if (!compact)
                            AdminTopBar(
                              title: adminMenuItemOf(section)?.label ?? sections[section].$1,
                              scope: _scopePill(),
                              onNewTrip: !_readOnly && _sectionAllowed(13) ? _newTrip : null,
                              onRefresh: _refresh,
                              account: _accountMenu(),
                            ),
                          const AdminUpdateBanner(),
                          Expanded(
                            child: KeyedSubtree(
                              key: ValueKey(
                                AdminRuntimeScope(
                                environment: AdminEnvironment.parse(
                                    _sectionChannel(section),
                                  ),
                                  countryCode: _requiresZoneScope(section)
                                      ? adminCountryCode
                                      : null,
                                  zoneId: _requiresZoneScope(section)
                                      ? adminZoneId
                                      : null,
                                ).cacheKey,
                              ),
                              child: _module(section),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          );
      },
    );
  }

  Widget _navigation(ValueChanged<int> onSelected) => _Navigation(
        selected: section,
        groups: _menu,
        allowedSections: _allowedSections,
        onSelected: onSelected,
        onExit: widget.onExit,
      );

  Widget _accountMenu({bool compact = false}) => PopupMenuButton<String>(
        tooltip: 'Cuenta',
        onSelected: (value) => value == 'refresh' ? _refresh() : value == 'new' ? _newTrip() : widget.onExit(),
        itemBuilder: (_) => [
          if (compact && !_readOnly && _sectionAllowed(13))
            const PopupMenuItem(value: 'new', child: Text('Nuevo viaje')),
          if (compact) const PopupMenuItem(value: 'refresh', child: Text('Actualizar')),
          const PopupMenuItem(value: 'logout', child: Text('Cerrar sesión')),
        ],
        icon: const Icon(Icons.account_circle_outlined),
      );

  // Pantallas que ya traen sus reglas en pestañas.
  static const _withRules = {4, 5, 8, 20, 23, 35, 38, 40, 42, 44, 45};

  /// Todas las pestañas del módulo en una sola fila: sus pantallas y las reglas de cada una.
  Widget _module(int value) {
    final item = adminMenuItemOf(value);
    final siblings = item?.sections.where(_sectionAllowed).toList() ?? const <int>[];
    if (siblings.length < 2 || !siblings.contains(value)) return _body(value);
    final tabs = <AdminModuleTab>[];
    final targets = <(int, int)>[];
    for (final s in siblings) {
      final body = _withRules.contains(s) && (s == value || !_requiresZoneScope(s) || _scopeReady) ? _body(s) : null;
      final inner = body is AdminModuleTabs ? body.tabs : [AdminModuleTab('', Icons.circle, (_) => _body(s))];
      for (final (i, tab) in inner.indexed) {
        tabs.add(AdminModuleTab(i == 0 ? adminTabLabels[s] ?? sections[s].$1 : tab.label, i == 0 ? sections[s].$2 : tab.icon,
            tab.builder));
        targets.add((s, i));
      }
    }
    final inner = _moduleTabs[value] ?? 0;
    final selected = targets.indexOf((value, inner));
    return AdminModuleTabs(
      key: ValueKey('module-${item!.label}'),
      tabs: tabs,
      selected: selected < 0 ? targets.indexWhere((t) => t.$1 == value) : selected,
      onSelected: (tab) {
        final (next, sub) = targets[tab];
        if (next != section) _goTo(next);
        setState(() => _moduleTabs[next] = sub);
      },
    );
  }

  Widget _body(int value) {
    // Preview y Producción comparten el mismo árbol de navegación.
    // La autorización de cada acción la resuelve el backend y los permisos del admin.
    if (_requiresZoneScope(value) && !_scopeReady) {
      return _ScopeSelectionRequired(onPick: _openScope);
    }

    if (!_sectionAllowed(value)) {
      return const _PermissionRestricted();
    }

    switch (value) {
      case 0:
        return _dashboard();
      case 1:
        return _liveOperations();
      case 4:
        return _moduleWithRules(4, 'Conductores', Icons.drive_eta_rounded, _driverList, [
          AdminModuleTab('App del conductor', Icons.phone_iphone_rounded, (_) => AdminRulesPage(
            icon: Icons.phone_iphone_rounded,
            title: 'App del conductor',
            subtitle: 'Lo que el conductor tiene en su teléfono.',
            channel: _sectionChannel(4), zoneId: adminZoneId, canEdit: _superAdminEdits, allowPreview: allowPreview,
            groups: const [
              AdminRuleGroup('Funciones', [
                'driver_floating_offer_enabled', 'driver_in_app_navigation_enabled', 'driver_zone_policy_enabled',
              ]),
              AdminRuleGroup('Prueba de teléfono', ['driver_phone_test_enabled']),
            ],
            after: (_, __, environment) => [AdminDriverPhoneTestCard(channel: environment)],
          )),
        ]);
      case 5:
        return _moduleWithRules(5, 'Clientes', Icons.people_rounded, _userList, [
          AdminModuleTab('Registro y verificación', Icons.verified_user_outlined, (_) => AdminRulesPage(
            icon: Icons.verified_user_outlined,
            title: 'Registro y verificación',
            subtitle: 'Qué se le pide a quien usa la app.',
            channel: _sectionChannel(5), zoneId: adminZoneId, canEdit: _superAdminEdits, allowPreview: allowPreview,
            groups: const [
              AdminRuleGroup('Teléfono', ['whatsapp_verification_enabled', 'whatsapp_verification_critical_enabled'],
                  subtitle: 'Vale para pasajeros y conductores.'),
              AdminRuleGroup('Identidad del pasajero', ['passenger_identity_verification_enabled']),
            ],
          )),
        ]);
      case 6:
        return _security();
      case 7:
        return DefaultTabController(
          key: ValueKey('unified-zones-$adminZoneId-shared'),
          length: 2,
          child: Column(
            children: [
              const Material(
                color: Colors.white,
                child: TabBar(
                  tabs: [
                    Tab(
                      icon: Icon(Icons.location_city_outlined),
                      text: 'Zonas y cobertura',
                    ),
                    Tab(icon: Icon(Icons.shield_outlined), text: 'Seguridad'),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    AdminZonesPage(
                      key: ValueKey('zones-${_sectionChannel(7)}'),
                      channel: 'production',
                      countryCode: adminCountryCode,
                      zoneId: adminZoneId,
                      servicesChannel: _sectionChannel(7),
                    ),
                    AdminGeoSafetyPage(
                      channel: 'production',
                      countryCode: adminCountryCode,
                      zoneId: adminZoneId,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      case 8:
        return _moduleWithRules(8, 'Tarifas', Icons.payments_outlined, () {
          if (adminAccess['role'] == 'operator') {
            return AdminOperatorFaresPage(
              zoneId: adminZoneId ?? '',
              zoneName: (adminAccess['zone_name'] ?? 'Mi zona').toString(),
            );
          }
          return AdminFaresPage(
            channel: 'production',
            countryCode: adminCountryCode,
            zoneId: adminZoneId,
          );
        }, [
          AdminModuleTab('Lluvia', Icons.beach_access_outlined, (_) => AdminRulesPage(
            icon: Icons.beach_access_outlined,
            title: 'Adicional por lluvia',
            subtitle: 'Por ahora solo mide el clima de Trinidad.',
            channel: 'production', zoneId: adminZoneId, canEdit: _superAdminEdits, allowPreview: allowPreview,
            pickEnvironment: true,
            before: (_, __, ___) => const [AdminRainStatusCard()],
            groups: const [
              AdminRuleGroup('Cobro', [
                'rain_surcharge_enabled',
              ]),
            ],
          )),
        ]);
      case 9:
        if (adminAccess['role'] == 'operator') {
          return AdminOperatorPaymentsPage(
            zoneId: adminZoneId ?? '',
            zoneName: (adminAccess['zone_name'] ?? 'Mi zona').toString(),
          );
        }
        return AdminPaymentsPage(
          channel: _sectionChannel(9),
          countryCode: adminCountryCode,
          zoneId: adminZoneId,
        );
      case 10:
        return AdminEnvironmentReportsPage(
          includePreview: allowPreview,
          includeProduction: allowProduction,
        );
      case 11:
        return AdminConfigurationPage(canEdit: !_readOnly, showLog: _centralAdmin);
      case 12:
        return AdminSingleAppReleasePage(
          productionAccess: allowProduction,
          zoneId: adminZoneId,
        );
      case 2 || 3 || 13 || 26 || 43:
        return AdminServicesBoard(
          key: ValueKey('services-board-${_sectionChannel(43)}-$adminZoneId-$revision'),
          channel: _sectionChannel(43),
          zoneId: adminZoneId!,
          superAdmin: adminAccess['role'] == 'super_admin' && !_readOnly,
          readOnly: _readOnly,
          showDispatch: _sectionAllowed(13),
          initialTab: _servicesTab,
          focusId: _servicesFocus,
          onFocused: () => _servicesFocus = null,
        );
      case 14:
        return AdminEnvironmentAuditPage(
          includePreview: allowPreview,
          includeProduction: allowProduction,
        );
      case 15:
        return AdminCommunicationsPage(
          channel: _sectionChannel(15),
          countryCode: adminCountryCode,
          zoneId: adminZoneId,
          operatorOnly: adminAccess['role'] == 'operator',
        );
      case 42:
        return _moduleWithRules(42, 'Tutoriales', Icons.school_rounded, () {
          return const AdminDriverTutorialsPage();
        }, [
          AdminModuleTab('Videos obligatorios', Icons.tune_rounded, (_) => AdminRulesPage(
            icon: Icons.tune_rounded,
            title: 'Videos obligatorios',
            subtitle: 'Cuáles son obligatorios se marca en cada video.',
            channel: 'production', zoneId: null, canEdit: _superAdminEdits, allowPreview: allowPreview,
            groups: const [
              AdminRuleGroup('Conductores nuevos', [
                'driver_tutorials_required_enabled',
              ]),
            ],
          )),
        ]);
      case 41:
        return AdminSupportTicketsTab(
          channel: _sectionChannel(41),
          zoneId: adminZoneId,
        );
      case 16:
        return AdminServicesPage(
          key: ValueKey('services-${_sectionChannel(16)}-$adminZoneId'),
          channel: _sectionChannel(16),
          countryCode: adminCountryCode,
          zoneId: adminZoneId,
        );
      case 17:
        return AdminGeoSafetyPage(
          channel: 'production',
          countryCode: adminCountryCode,
          zoneId: adminZoneId,
        );
      case 18:
        return DefaultTabController(
          key: ValueKey('unified-identity-$adminZoneId-${_sectionChannel(18)}'),
          length: 2,
          child: Column(
            children: [
              const Material(
                color: Colors.white,
                child: TabBar(
                  tabs: [
                    Tab(
                      icon: Icon(Icons.fact_check_outlined),
                      text: 'Revisión de documentos',
                    ),
                    Tab(
                      icon: Icon(Icons.settings_outlined),
                      text: 'Requisitos de identidad',
                    ),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    AdminManualIdentityPage(
                      channel: _sectionChannel(18),
                      countryCode: adminCountryCode,
                      zoneId: adminZoneId,
                    ),
                    AdminIdentitySecurityPage(
                      channel: 'production',
                      countryCode: adminCountryCode,
                      zoneId: adminZoneId,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      case 44:
        return _moduleWithRules(44, 'Búsqueda y ofertas', Icons.radar_rounded,
            () => AdminSearchRulesPage(canEdit: !_readOnly), [
          AdminModuleTab('Programados', Icons.event_outlined, (_) => AdminRulesPage(
            icon: Icons.event_outlined,
            title: 'Viajes programados',
            subtitle: 'Cuándo se avisa a los conductores y con qué precio.',
            channel: _sectionChannel(44), zoneId: adminZoneId, canEdit: _superAdminEdits, allowPreview: allowPreview,
            before: (_, __, ___) => adminScheduledForm(canEdit: !_readOnly),
            groups: const [
              AdminRuleGroup('Precio', [
                'scheduled_fixed_price_enabled',
              ]),
            ],
          )),
          AdminModuleTab('Durante el viaje', Icons.route_rounded, (_) => AdminTripRulesPage(
            channel: _sectionChannel(44), zoneId: adminZoneId, canEdit: _superAdminEdits, allowPreview: allowPreview,
          )),
        ]);
      case 45:
        return AdminLinksPage(
          canEdit: adminAccess['role'] == 'super_admin' && !_readOnly,
          selected: _moduleTabs[45] ?? 0,
          onSelected: (tab) => setState(() => _moduleTabs[45] = tab),
        ).build(context);
      case 20:
        return _moduleWithRules(20, 'Cuentas', Icons.science_rounded, () {
          return const AdminAuditSandboxPage();
        }, [
          AdminModuleTab('Herramientas', Icons.construction_rounded, (_) => AdminRulesPage(
            icon: Icons.construction_rounded,
            title: 'Herramientas de prueba',
            subtitle: 'Solo para probar. No deciden nada en los viajes reales.',
            channel: 'preview', zoneId: adminZoneId, canEdit: _superAdminEdits, allowPreview: allowPreview,
            after: (_, __, ___) => const [AdminFacePilotResultsCard(), AdminDocumentReadSection()],
            groups: const [
              AdminRuleGroup('Simulaciones', [
                'rain_simulation_iquique_enabled',
                'simulated_drivers_move_enabled',
                'driver_vector_map_test_enabled',
              ]),
              AdminRuleGroup('Medir la verificación facial', [
                'luxand_face_pilot_enabled',
              ]),
            ],
          )),
        ]);
      case 21:
        return AdminLoadLabPage(channel: _sectionChannel(21));
      case 22:
        if (adminAccess['role'] == 'operator') {
          return AdminOperatorSubscriptionsPage(
            zoneId: adminZoneId ?? '',
            zoneName: (adminAccess['zone_name'] ?? 'Mi zona').toString(),
          );
        }
        return AdminDriverSubscriptionsPage(
          channel: _sectionChannel(22),
          countryCode: adminCountryCode,
          zoneId: adminZoneId,
        );
      case 40:
        final reviewsDocuments = _can('drivers.review_documents');
        return _moduleWithRules(40, 'Solicitudes', Icons.how_to_reg_rounded, () {
          return AdminDriverRequestsPage(
            channel: _sectionChannel(40),
            zoneId: adminZoneId,
            canEdit: _can('drivers.work_permissions'),
          );
        }, [
          AdminModuleTab('Por revisar', Icons.fact_check_outlined, (_) => ListView(
            padding: const EdgeInsets.all(12),
            children: [
              if (_sectionChannel(40) != adminChannel)
                AdminRuleNote(
                  'Esta lista muestra las cuentas de ${adminChannel == 'preview' ? 'Prueba' : 'Producción'}, el entorno de tu cuenta.',
                  icon: Icons.info_outline_rounded,
                ),
              AdminDocumentReviewSection(
                canEdit: _superAdminEdits || (!_centralAdmin && reviewsDocuments),
                showTools: _centralAdmin,
                onOpenDriver: _openDriverRecord,
              ),
            ],
          )),
          AdminModuleTab('Aprobación automática', Icons.verified_user_outlined, (_) => AdminAutoApprovalPage(
            channel: _sectionChannel(40),
            zoneId: adminZoneId,
            canEdit: _superAdminEdits,
            onOpenDriver: _openDriverRecord,
          )),
        ], operatorTabs: reviewsDocuments ? 1 : 0);
      case 39:
        return AdminTripIntegrityPage(
          channel: _sectionChannel(39),
          zoneId: adminZoneId,
          canEdit: !_readOnly,
        );
      case 38:
        return _moduleWithRules(38, 'Billeteras', Icons.account_balance_wallet_outlined, () {
          return AdminWalletsPage(
            key: ValueKey('wallets-$_walletsTab${_walletsTab == 0 ? '' : '-$revision'}'),
            initialTab: _walletsTab,
            zoneId: adminZoneId ?? '',
            zoneName:
                (adminAccess['zone_name'] ?? 'Zona seleccionada').toString(),
            canEdit: !_readOnly,
          );
        }, [
          AdminModuleTab('Reglas de billetera', Icons.tune_rounded, (_) => AdminRulesPage(
            icon: Icons.tune_rounded,
            title: 'Reglas de la billetera',
            subtitle: 'Cómo paga el pasajero y cómo cobra el conductor.',
            channel: 'production', zoneId: adminZoneId, canEdit: _superAdminEdits, allowPreview: allowPreview,
            pickEnvironment: true,
            groups: const [
              AdminRuleGroup('Pasajero', [
                'wallet_balance_check_enabled',
                'mixed_wallet_payment_enabled',
                'wallet_fixed_price_enabled',
              ]),
              AdminRuleGroup('Conductor', [
                'driver_withdrawals_enabled',
              ]),
            ],
          )),
        ]);
      case 37:
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: AdminSalesAdvisorsPage(canEdit: !_readOnly),
        );
      case 36:
        return adminZoneId == null || adminZoneId!.isEmpty
            ? const Center(child: Text('Selecciona una zona.'))
            : AdminLandingBannersPage(
                key: ValueKey('passenger-ads-${_sectionChannel(36)}-$adminZoneId'),
                channel: _sectionChannel(36),
                zoneId: adminZoneId!,
              );
      case 23:
        return _moduleWithRules(23, 'Módulo', Icons.storefront_rounded, () {
          return AdminDeliveryUnifiedPage(
            onOpenServices: () => _openServices(tab: 'Todos'),
            channel: _sectionChannel(23),
            countryCode: adminCountryCode,
            zoneId: adminZoneId,
            readOnly: _readOnly,
          );
        }, [
          AdminModuleTab('Reglas de pedidos', Icons.tune_rounded, (_) => AdminRulesPage(
            icon: Icons.tune_rounded,
            title: 'Reglas de pedidos',
            subtitle: 'Restaurante, súper y envíos.',
            channel: _sectionChannel(23), zoneId: adminZoneId, canEdit: _superAdminEdits, allowPreview: allowPreview,
            groups: const [
              AdminRuleGroup('El local', [
                'marketplace_courier_live_map_enabled',
                'marketplace_pickup_release_enabled',
              ]),
              AdminRuleGroup('El repartidor', [
                'service_arrival_radius_enabled',
              ]),
            ],
          )),
        ]);
      case 24:
        return AdminMarketplacePhase2Page(
          channel: _sectionChannel(24),
          countryCode: adminCountryCode,
          zoneId: adminZoneId,
        );
      case 25:
        return AdminDriverPriorityHub(
          channel: _sectionChannel(25),
          zoneId: adminZoneId,
          canEditSettings: adminAccess['role'] == 'super_admin' && !_readOnly,
          priority: AdminDriverPriorityPage(
            channel: _sectionChannel(25),
            configChannel: 'production',
            countryCode: adminCountryCode,
            zoneId: adminZoneId,
          ),
        );
      case 27:
        return AdminManualIdentityPage(
          channel: _sectionChannel(27),
          countryCode: adminCountryCode,
          zoneId: adminZoneId,
        );
      case 30:
        return AdminMarketplacePage(
          channel: _sectionChannel(30),
          countryCode: adminCountryCode,
          zoneId: adminZoneId,
        );
      case 34:
        return AdminMarketplaceRequirementsPage(
          key: ValueKey('market-requirements-${_sectionChannel(34)}'),
          channel: _sectionChannel(34),
          countryCode: adminCountryCode,
          zoneId: adminZoneId,
        );
      case 32:
        return const AdminOperatorsPage();
      case 33:
        return AdminDebtManagementPage(
          zoneId: adminZoneId ?? '',
          zoneName:
              (adminAccess['zone_name'] ?? 'Zona seleccionada').toString(),
        );
      case 31:
        return AdminDeliverySettlementsPage(
          channel: _sectionChannel(31),
          zoneId: adminZoneId,
        );
      case 29:
        return AdminDriverChampionshipPage(
          channel: _sectionChannel(29),
          countryCode: adminCountryCode,
          zoneId: adminZoneId,
        );
      case 35:
        return _moduleWithRules(35, 'Beneficios', Icons.card_giftcard_outlined, () {
          return AdminBenefitsPage(
            channel: _sectionChannel(35),
            zoneId: adminZoneId,
            countryCode: adminCountryCode,
          );
        }, [
          AdminModuleTab('Reglas de cupones', Icons.tune_rounded, (_) => AdminRulesPage(
            icon: Icons.tune_rounded,
            title: 'Reglas de los cupones',
            subtitle: 'Cómo se muestran y se reparten.',
            channel: _sectionChannel(35), zoneId: adminZoneId, canEdit: _superAdminEdits, allowPreview: allowPreview,
            groups: const [
              AdminRuleGroup('Cupones', [
                'passenger_available_coupons_enabled',
                'coupon_sequential_dispatch_enabled',
                'coupons_window_enforced',
                'gift_coupons_bulk_enabled',
              ]),
            ],
          )),
        ]);
      case 28:
        return AdminDynamicPricingPage(
          channel: 'production',
          countryCode: adminCountryCode,
          zoneId: adminZoneId,
        );
      default:
        return const SizedBox.shrink();
    }
  }

  bool get _superAdminEdits => adminAccess['role'] == 'super_admin' && !_readOnly;

  /// El servidor solo entrega las reglas a los administradores centrales.
  bool get _centralAdmin => const {'super_admin', 'zone_monitor'}.contains(adminAccess['role']);

  /// Módulo con sus reglas en pestañas. Un operador de ciudad ve la primera y las [operatorTabs]
  /// siguientes que su permiso le abre.
  Widget _moduleWithRules(int index, String label, IconData icon, Widget Function() page,
          List<AdminModuleTab> rules, {int operatorTabs = 0}) =>
      AdminModuleTabs(
        key: ValueKey('module-$index'),
        selected: _moduleTabs[index] ?? 0,
        onSelected: (tab) => setState(() => _moduleTabs[index] = tab),
        tabs: [AdminModuleTab(label, icon, (_) => page()), ...(_centralAdmin ? rules : rules.take(operatorTabs))],
      );

  Future<void> _openDriverRecord(String id) async {
    if (_readOnly) return;
    final changed = await showAdminDriverEditor(context, id,
        channel: adminChannel, canChangeEmail: _centralAdmin);
    if (changed && mounted) _refresh();
  }

  String _liveKind = '';

  Widget _dashboard() {
    return FutureBuilder<Map<String, dynamic>>(
      key: ValueKey('dashboard-' + revision.toString()),
      future: _dashboardWithServices(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const _Loading();
        }
        if (snapshot.hasError) {
          return _ErrorView(error: snapshot.error, onRetry: _refresh);
        }

        final state = snapshot.data ?? const <String, dynamic>{};
        final rows = _list(state['services']);
        final busy = {
          for (final trip in _list(state['active_trips'])) '${trip['driver_id']}',
          for (final delivery in _list(state['active_deliveries'])) '${delivery['courier_id']}',
        };
        final free = _list(state['drivers'])
            .where((d) => d['online_status'] == 'online' && !busy.contains('${d['user_id'] ?? d['id']}'))
            .length;
        void open(int section, int count, List<AdminHomeTask> to, String title, String help, IconData icon, Color color) {
          if (_sectionAllowed(section)) to.add(AdminHomeTask(title, help, count, icon, color, () => _goTo(section)));
        }

        return ValueListenableBuilder<Map<int, int>>(
          valueListenable: adminPending,
          builder: (context, pending, _) {
            final tasks = <AdminHomeTask>[];
            open(6, _list(state['emergencies']).length, tasks, 'Emergencias', 'Atender ahora', Icons.sos_rounded, svRed);
            open(43, rows.where((p) => serviceInTab(p, 'Por atender')).length, tasks, 'Pedidos con problema',
                'Sin repartidor, sin respuesta o sin reembolso', Icons.receipt_long_rounded, const Color(0xFFC2410C));
            open(40, pending[40] ?? 0, tasks, 'Solicitudes', 'Conductores, fotos y documentos', Icons.how_to_reg_rounded, adminBlue);
            open(39, pending[39] ?? 0, tasks, 'Viajes sospechosos', 'Por revisar', Icons.policy_outlined, svAmber);
            open(41, pending[41] ?? 0, tasks, 'Mensajes de soporte', 'Sin responder', Icons.support_agent_rounded, svPurple);
            open(38, pending[38] ?? 0, tasks, 'Dinero por aprobar', 'Retiros y recargas', Icons.account_balance_wallet_rounded, svGreen);
            return AdminHomePage(
              name: adminAccess['role'] == 'operator' ? 'Operador' : '',
              tasks: tasks,
              rows: rows,
              kinds: (state['service_kinds'] as List?)?.cast<String>() ?? const <String>[],
              metrics: {..._map(state['metrics']), 'drivers_available': free},
              onRefresh: () async => _refresh(),
              onMap: _sectionAllowed(1) ? () => _goTo(1) : null,
              onOpen: _sectionAllowed(43) ? (id) => _openServiceCard(id, 0) : null,
            );
          },
        );
      },
    );
  }

  Widget _liveOperations() {
    return FutureBuilder<
        ({Map<String, dynamic> state, List<Map<String, dynamic>> zones})>(
      key: ValueKey('live-' + revision.toString()),
      future: _liveFuture ??= _liveState(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const _Loading();
        }
        if (snapshot.hasError) {
          return _ErrorView(error: snapshot.error, onRetry: _refresh);
        }

        final data = snapshot.data;
        final state = data?.state ?? const <String, dynamic>{};
        final zones = data?.zones ?? const <Map<String, dynamic>>[];
        final drivers = _list(state['drivers']);
        final trips = _list(state['active_trips']);
        final queuedTrips = _list(state['queued_trips']);
        final deliveries = _list(state['active_deliveries']);
        final emergencies = _list(state['emergencies']);
        final kinds = (state['service_kinds'] as List?)?.cast<String>() ?? const <String>[];
        final liveServices = _list(state['services'])
            .where((p) => _liveKind.isEmpty || p['service'] == _liveKind)
            .toList();

        Map<String, dynamic>? selectedTrip;
        if (selectedLiveTripId != null) {
          for (final service in liveServices) {
            if (service['live_id'] == selectedLiveTripId) {
              selectedTrip = {...service, 'id': service['live_id']};
              break;
            }
          }
          if (selectedTrip == null) {
            selectedLiveTripId = null;
          }
        }

        Map<String, dynamic>? selectedZone;
        if (liveZoneId != null) {
          for (final zone in zones) {
            if ((zone['id'] ?? '').toString() == liveZoneId) {
              selectedZone = zone;
              break;
            }
          }
        }

        return Padding(
          padding: MediaQuery.sizeOf(context).width < 700
              ? const EdgeInsets.fromLTRB(12, 10, 12, 12)
              : const EdgeInsets.fromLTRB(22, 10, 22, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (kinds.length > 1)
                serviceKindPills(
                  kinds,
                  _liveKind,
                  (value) => setState(() {
                    _liveKind = value;
                    selectedLiveTripId = null;
                  }),
                ),
              const SizedBox(height: 12),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final side = _LiveSidePanel(
                      trips: trips,
                      services: liveServices,
                      onOpen: _readOnly ? null : (id) => _openServiceCard(id, 1),
                      queuedTrips: queuedTrips,
                      drivers: drivers,
                      selectedTripId: selectedLiveTripId,
                      onTripSelected: (value) {
                        setState(() {
                          selectedLiveTripId =
                              value == selectedLiveTripId ? null : value;
                        });
                      },
                      onShowDrivers: () {
                        if (selectedLiveTripId == null) return;
                        setState(() => selectedLiveTripId = null);
                      },
                    );
                    final map = _OperationsMap(
                      key: ValueKey(
                        'live-map-' +
                            (liveZoneId ?? 'all') +
                            '-' +
                            (selectedLiveTripId ?? 'overview'),
                      ),
                      drivers: drivers,
                      trips: trips,
                      services: liveServices,
                      onService: (id) => setState(() => selectedLiveTripId = id),
                      queuedTrips: queuedTrips,
                      deliveries: deliveries,
                      emergencies: emergencies,
                      selectedZone: selectedZone,
                      selectedTrip: selectedTrip,
                      fullScreen: true,
                    );

                    if (constraints.maxWidth < 980) {
                      return ListView(
                        children: [
                          SizedBox(height: constraints.maxWidth < 700 ? 340 : 480, child: map),
                          const SizedBox(height: 12),
                          SizedBox(height: 470, child: side),
                        ],
                      );
                    }

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: map),
                        const SizedBox(width: 12),
                        SizedBox(width: constraints.maxWidth < 1150 ? 340 : 405, child: side),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _sectionMetric(String title, String value, IconData icon,
      {Color color = adminBlue}) =>
      Container(
        height: 76,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: const Color(0xFFE7ECF3)),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 10, color: adminMuted)),
                  const SizedBox(height: 3),
                  Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: color)),
                ],
              ),
            ),
            Icon(icon, color: color, size: 19),
          ],
        ),
      );

  Widget _sectionMetrics(List<Widget> metrics) => LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 820 ? 4 : 2;
          const gap = 10.0;
          final width =
              (constraints.maxWidth - gap * (columns - 1)) / columns;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final metric in metrics)
                SizedBox(width: width, child: metric),
            ],
          );
        },
      );

  Widget _driverPageHeader() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Conductores', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: adminDark)),
                  Text('Gestiona los conductores de Express Delivery', style: TextStyle(color: adminMuted, fontSize: 12)),
                ],
              ),
              Wrap(spacing: 8, children: [
                OutlinedButton.icon(
                  onPressed: () => _goTo(40),
                  icon: const Icon(Icons.assignment_outlined),
                  label: const Text('Solicitudes y servicios'),
                ),
                if (!_readOnly && adminAccess['role'] == 'super_admin')
                  FilledButton.icon(
                    onPressed: () => _createAppUser(initialType: 'driver'),
                    icon: const Icon(Icons.person_add_alt_1),
                    label: const Text('Nuevo Conductor'),
                  ),
              ]),
            ],
          ),
          const SizedBox(height: 15),
          FutureBuilder<Map<String, int>>(
            future: _driverOverview(),
            builder: (context, snapshot) {
              final values = snapshot.data ?? const <String, int>{};
              return _sectionMetrics([
                _sectionMetric('Total', '${values['total'] ?? '…'}', Icons.groups_rounded),
                _sectionMetric('Pendientes', '${values['pending'] ?? '…'}', Icons.schedule_rounded, color: const Color(0xFFDC2626)),
                _sectionMetric('Activos', '${values['active'] ?? '…'}', Icons.verified_user_outlined, color: const Color(0xFF15803D)),
                _sectionMetric('Inactivos', '${values['inactive'] ?? '…'}', Icons.person_off_outlined, color: const Color(0xFFDC2626)),
              ]);
            },
          ),
        ],
      );

  Widget _driverList() {
    // Se piden 50 filas por vez al servidor, de la más reciente a la más antigua.
    return Builder(
      key: ValueKey('drivers-' + revision.toString() + driverStatus),
      builder: (context) {

        return _Records(
          pageHeader: _driverPageHeader(),
          listHeader: _driverTableHeader(),
          title: 'Conductores',
          subtitle:
              'Aprobación, estado, licencia, vehículo y control de conductores.',
          empty: driverStatus == 'pending'
              ? 'No hay conductores pendientes.'
              : 'No hay conductores con este estado.',
          rows: const [],
          pageLoader: _driversPage,
          countLoader: _driversCount,
          showQaFilter: false,
          onExport: _exportDrivers,
          serverFilters: _driverStatusFilter(),
          item: (row) {
            final status = (row['approval_status'] ?? 'pending').toString();
            final online = (row['online_status'] ?? 'offline').toString();
            final name = row['full_name']?.toString().trim();

            return Container(
              margin: const EdgeInsets.only(bottom: 7),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: const Color(0xFFE7ECF3)),
                borderRadius: BorderRadius.circular(11),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 760;
                  final identity = Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: const Color(0xFFEAF2FF),
                        child: Icon(
                          online == 'online'
                              ? Icons.online_prediction_rounded
                              : Icons.person_rounded,
                          size: 18,
                          color: adminBlue,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name != null && name.isNotEmpty
                                  ? name
                                  : 'Conductor',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                color: adminDark,
                              ),
                            ),
                            Text(
                              row['email']?.toString() ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: adminMuted,
                                fontSize: 9,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );

                  final Widget actions = _readOnly
                      ? const SizedBox.shrink()
                      : PopupMenuButton<String>(
                          tooltip: 'Acciones',
                          onSelected: (value) async {
                            if (value == 'edit') {
                              final changed = await showAdminDriverEditor(
                                context,
                                row['user_id'].toString(),
                                channel: _sectionChannel(4),
                                canChangeEmail: _centralAdmin,
                              );
                              if (changed && mounted) _refresh();
                              return;
                            }
                            await _driverStatus(
                              row['user_id'].toString(),
                              value,
                            );
                          },
                          itemBuilder: (_) => [
                            PopupMenuItem(
                              value: 'edit',
                              child: ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading:
                                    const Icon(Icons.manage_accounts_outlined),
                                title: Text(_can('drivers.edit')
                                    ? 'Ver / editar ficha'
                                    : 'Ver ficha'),
                              ),
                            ),
                            if (_can('drivers.approve') ||
                                _can('drivers.reject') ||
                                _can('drivers.suspend'))
                              const PopupMenuDivider(),
                            if (_can('drivers.approve'))
                              const PopupMenuItem(
                                value: 'approved',
                                child: Text('Aprobar'),
                              ),
                            if (_can('drivers.suspend'))
                              const PopupMenuItem(
                                value: 'pending',
                                child: Text('Marcar pendiente'),
                              ),
                            if (_can('drivers.reject'))
                              const PopupMenuItem(
                                value: 'rejected',
                                child: Text('Rechazar'),
                              ),
                            if (_can('drivers.suspend'))
                              const PopupMenuItem(
                                value: 'suspended',
                                child: Text('Suspender'),
                              ),
                          ],
                          icon: const Icon(Icons.more_horiz_rounded),
                        );

                  if (wide) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      child: Row(
                        children: [
                          SizedBox(width: 240, child: identity),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              row['vehicle_summary']?.toString() ??
                                  'Sin vehículo',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: adminMuted,
                                fontSize: 10,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 120,
                            child: Text(
                              row['city']?.toString() ?? '—',
                              style: const TextStyle(
                                color: adminMuted,
                                fontSize: 10,
                              ),
                            ),
                          ),
                          _Chip(status),
                          const SizedBox(width: 6),
                          _Chip(online),
                          const SizedBox(width: 4),
                          actions,
                        ],
                      ),
                    );
                  }

                  return Padding(
                    padding: const EdgeInsets.all(13),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        identity,
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [_Chip(status), _Chip(online)],
                        ),
                        const SizedBox(height: 9),
                        _Line(
                          Icons.directions_car_outlined,
                          row['vehicle_summary']?.toString() ?? 'Sin vehículo',
                        ),
                        _Line(
                          Icons.phone_outlined,
                          row['phone']?.toString() ?? 'Sin teléfono',
                        ),
                        const SizedBox(height: 4),
                        Align(alignment: Alignment.centerRight, child: actions),
                      ],
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    );
  }

  Widget _customerPageHeader() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Clientes', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: adminDark)),
                  Text('Gestiona los clientes de Express Delivery', style: TextStyle(color: adminMuted, fontSize: 12)),
                ],
              ),
              if (!_readOnly && adminAccess['role'] == 'super_admin')
                FilledButton.icon(
                  onPressed: _createAppUser,
                  icon: const Icon(Icons.person_add_alt_1),
                  label: const Text('Nuevo Cliente'),
                ),
            ],
          ),
          const SizedBox(height: 14),
          FutureBuilder<Map<String, dynamic>>(
            future: _customerDashboard(),
            builder: (context, snapshot) {
              final data = snapshot.data ?? const <String, dynamic>{};
              final noPushCount = (data['without_push'] as num?)?.toInt() ?? 0;
              final noPushWithTrips =
                  (data['without_push_with_trips'] as num?)?.toInt() ?? 0;
              String metric(String key) => data[key]?.toString() ?? '…';
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionMetrics([
                    _sectionMetric('Total Clientes', metric('total'), Icons.people_outline_rounded),
                    _sectionMetric('Pendientes', metric('pending'), Icons.schedule_rounded, color: const Color(0xFFD97706)),
                    _sectionMetric('Con Viajes', metric('with_trips'), Icons.location_on_outlined, color: const Color(0xFF15803D)),
                    _sectionMetric('Nuevos (30 días)', metric('new_30_days'), Icons.star_border_rounded),
                  ]),
                  const SizedBox(height: 12),
                  if (noPushCount > 0)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFBEB),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.notifications_off_outlined, color: Color(0xFFB45309)),
                          const SizedBox(width: 10),
                          Expanded(child: Text('$noPushCount clientes no pueden recibir notificaciones. $noPushWithTrips ya realizaron viajes.', style: const TextStyle(fontSize: 12, color: adminDark))),
                          TextButton(onPressed: () { userStatus = 'push_disabled'; setState(() => revision++); }, child: const Text('Ver lista')),
                        ],
                      ),
                    ),
                  if (adminAccess['role'] == 'super_admin')
                    const Card(
                      margin: EdgeInsets.only(top: 10),
                      child: ExpansionTile(
                        leading: Icon(Icons.verified_user_outlined),
                        title: Text('Configuración de verificación'),
                        children: [Padding(padding: EdgeInsets.fromLTRB(12, 0, 12, 12), child: AdminPassengerVerificationSettings())],
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      );

  Widget _driverTableHeader() => LayoutBuilder(
        builder: (context, constraints) => constraints.maxWidth < 760
            ? const SizedBox.shrink()
            : _tableHeader([
                (240.0, 'Conductor'),
                (0.0, 'Vehículo'),
                (120.0, 'Ubicación'),
                (150.0, 'Estado'),
                (42.0, 'Acciones'),
              ]),
      );

  Widget _tableHeader(List<(double, String)> columns) => Container(
        margin: const EdgeInsets.only(top: 12, bottom: 5),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          border: Border.all(color: const Color(0xFFE7ECF3)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(children: [
          for (var i = 0; i < columns.length; i++)
            columns[i].$1 == 0
                ? Expanded(child: Text(columns[i].$2, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: adminMuted)))
                : SizedBox(width: columns[i].$1, child: Text(columns[i].$2, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: adminMuted))),
        ]),
      );

  Widget _customerTableHeader() => LayoutBuilder(
        builder: (context, constraints) => constraints.maxWidth < 1100
            ? const SizedBox.shrink()
            : _tableHeader([
                (250.0, 'Cliente'),
                (120.0, 'Teléfono'),
                (75.0, 'Viajes'),
                (80.0, 'Rating'),
                (110.0, 'Saldo'),
                (85.0, 'Push'),
                (115.0, 'Cuenta'),
                (110.0, 'Registro'),
                (42.0, 'Acciones'),
              ]),
      );

  Widget _customerRow(Map<String, dynamic> row) {
    final userId = row['user_id']?.toString() ?? '';
    final name = row['full_name']?.toString().trim();
    final displayName = name == null || name.isEmpty
        ? row['email']?.toString() ?? 'Cliente'
        : name;
    final currency = row['currency_code']?.toString() ?? '';
    final balance = '$currency ${row['balance'] ?? 0}'.trim();
    final status = friendlyStatus((row['account_status'] ?? 'active').toString());
    final actions = _readOnly
        ? const SizedBox.shrink()
        : PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'documents') {
                await showAdminPassengerIdentity(
                  context,
                  userId: userId,
                  name: displayName,
                );
                return;
              }
              if (value == 'edit') {
                final changed = await showAdminUserEditor(
                  context,
                  userId,
                  channel: _sectionChannel(5),
                );
                if (changed && mounted) _refresh();
                return;
              }
              await _accountStatus(userId, value);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Ver / editar perfil')),
              PopupMenuItem(value: 'documents', child: Text('Documentos')),
              PopupMenuDivider(),
              PopupMenuItem(value: 'active', child: Text('Activar')),
              PopupMenuItem(value: 'suspended', child: Text('Suspender')),
              PopupMenuItem(value: 'blocked', child: Text('Bloquear')),
            ],
          );

    return Container(
      margin: const EdgeInsets.only(bottom: 7),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE7ECF3)),
        borderRadius: BorderRadius.circular(11),
      ),
      child: LayoutBuilder(builder: (context, constraints) {
        if (constraints.maxWidth < 1100) {
          return ListTile(
            dense: true,
            isThreeLine: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            leading: const CircleAvatar(
              radius: 18,
              backgroundColor: Color(0xFFEAF2FF),
              child: Icon(Icons.person_rounded, size: 18, color: adminBlue),
            ),
            title: Text(displayName, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(
              '${row['phone'] ?? 'Sin teléfono'} · ${row['completed_trips'] ?? 0} viajes · ★ ${row['rating'] ?? '0'} · $balance\n${row['email'] ?? ''} · ${_sectionChannel(5) == 'preview' ? 'Prueba' : 'Producción'} · Push ${row['push_active'] == true ? 'activo' : 'inactivo'}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: actions,
          );
        }

        Widget cell(String text, double width, {bool bold = false}) => SizedBox(
              width: width,
              child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10, fontWeight: bold ? FontWeight.w800 : FontWeight.w500, color: adminDark)),
            );
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(children: [
            SizedBox(width: 250, child: Row(children: [
              const CircleAvatar(radius: 16, backgroundColor: Color(0xFFEAF2FF), child: Icon(Icons.person_rounded, size: 16, color: adminBlue)),
              const SizedBox(width: 9),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                Text(row['email']?.toString() ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9, color: adminMuted)),
              ])),
            ])),
            cell(row['phone']?.toString() ?? '—', 120),
            cell(row['completed_trips']?.toString() ?? '0', 75),
            cell('★ ${row['rating'] ?? 0} (${row['rating_count'] ?? 0})', 80),
            cell(balance, 110),
            cell(row['push_active'] == true ? 'Activo' : 'Inactivo', 85),
            cell('$status · ${_sectionChannel(5) == 'preview' ? 'Prueba' : 'Producción'}', 115),
            cell(_formatDate(row['created_at']), 110),
            SizedBox(width: 42, child: actions),
          ]),
        );
      }),
    );
  }

  Widget _userList() {
    // Los usuarios se piden al servidor de a 50, del más reciente al más
    // antiguo; no se descarga la lista completa.
    return Builder(
      key: ValueKey('users-' + revision.toString() + (userStatus ?? 'all')),
      builder: (context) {
        return Column(
          children: [
            Expanded(
              child: _Records(
                title: 'Clientes',
                subtitle: 'Clientes de Express Delivery.',
                pageHeader: _customerPageHeader(),
                listHeader: _customerTableHeader(),
                empty: 'Todavía no hay clientes registrados.',
                rows: const [],
                pageLoader: _usersPage,
                countLoader: _usersCount,
                serverFilters: _userStatusFilter(),
                showQaFilter: false,
                onExport: _exportUsers,
                item: _customerRow,
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _createAppUser({String initialType = 'passenger'}) async {
    if (!_scopeReady || adminZoneId == null || adminZoneId!.isEmpty) {
      _showSnack('Elige una zona activa antes de crear la cuenta.');
      return;
    }
    final email = TextEditingController();
    final fullName = TextEditingController();
    var accountType = initialType;
    final create = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Crear cuenta Express'),
          content: SizedBox(
            width: 460,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: accountType,
                  decoration: const InputDecoration(
                    labelText: 'Tipo de cuenta',
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'passenger',
                      child: Text('Pasajero'),
                    ),
                    DropdownMenuItem(value: 'driver', child: Text('Conductor')),
                    DropdownMenuItem(
                      value: 'restaurant',
                      child: Text('Restaurante'),
                    ),
                  ],
                  onChanged: (value) =>
                      setLocal(() => accountType = value ?? 'passenger'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: fullName,
                  decoration: const InputDecoration(
                    labelText: 'Nombre completo',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Correo electrónico',
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Se creará en ${_sectionChannel(5) == 'preview' ? 'Prueba' : 'Producción'} · '
                  '${adminAccess['zone_name'] ?? 'zona seleccionada'}. '
                  'El sistema generará una contraseña temporal.',
                ),
                if (accountType == 'restaurant')
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Después, el restaurante inicia sesión y completa la solicitud de alta.',
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Crear cuenta'),
            ),
          ],
        ),
      ),
    );
    if (create == true) {
      try {
        final response = await supabase.functions.invoke(
          'admin-create-app-user',
          body: {
            'email': email.text.trim(),
            'full_name': fullName.text.trim(),
            'account_type': accountType,
            'channel': _sectionChannel(5),
            'zone_id': adminZoneId,
          },
        );
        if (response.status < 200 ||
            response.status >= 300 ||
            response.data is! Map) {
          final detail =
              response.data is Map ? (response.data as Map)['error'] : null;
          throw StateError(detail?.toString() ?? 'No se pudo crear la cuenta.');
        }
        final result = Map<String, dynamic>.from(response.data as Map);
        final password = result['temporary_password']?.toString() ?? '';
        if (mounted) {
          await showDialog<void>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: const Text('Cuenta creada'),
              content: SelectableText(
                'Correo: ${result['email']}\n\nContraseña temporal (se muestra una sola vez):\n$password\n\nEntrégala al usuario por un canal seguro.',
              ),
              actions: [
                TextButton.icon(
                  onPressed: () =>
                      Clipboard.setData(ClipboardData(text: password)),
                  icon: const Icon(Icons.copy),
                  label: const Text('Copiar contraseña'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Listo'),
                ),
              ],
            ),
          );
          _refresh();
        }
      } catch (error) {
        _showSnack('No se pudo crear la cuenta: $error');
      }
    }
    email.dispose();
    fullName.dispose();
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _security() {
    final canResolve = _can('safety_sos.resolve');
    return _SecurityAlertsView(
      revision: revision,
      loadAlerts: _emergenciesList,
      onOpenAlert: (row) => _openEmergencyDetail(row['id'].toString()),
      itemBuilder: (row) => Card(
        margin: const EdgeInsets.only(bottom: 10),
        elevation: 0,
        child: ListTile(
          onTap: () => _openEmergencyDetail(row['id'].toString()),
          leading: const CircleAvatar(
            backgroundColor: Color(0xFFFFE4E8),
            child: Icon(Icons.sos_rounded, color: Color(0xFFD92D20)),
          ),
          title: Text(
            row['user_name']?.toString().trim().isNotEmpty == true
                ? row['user_name'].toString()
                : 'Usuario Express',
          ),
          subtitle: Text(
            '${(row['status'] ?? 'open').toString()} · ${_formatDate(row['created_at'])}',
          ),
          // Resolver depende del permiso `safety_sos.resolve` (el administrador completo siempre puede).
          trailing: !canResolve
              ? null
              : FilledButton.icon(
                  onPressed: () => _resolveEmergency(row['id'].toString()),
                  icon: const Icon(Icons.check_circle_outline_rounded),
                  label: const Text('Resolver'),
                ),
        ),
      ),
    );
  }

  /// Abre el detalle de una alerta. Solo se resuelve desde el popup si el
  /// usuario es admin central y el panel no está en solo lectura.
  void _openEmergencyDetail(String emergencyId) {
    final canResolve = _can('safety_sos.resolve');
    showDialog<void>(
      context: context,
      builder: (dialogContext) => _EmergencyDetailDialog(
        loadDetail: () async => _map(await supabase.rpc(
          'admin_emergency_detail_v1',
          params: {
            'p_emergency_id': emergencyId,
            'p_channel': _sectionChannel(6),
          },
        )),
        canResolve: canResolve,
        onResolve: () => _resolveEmergency(emergencyId),
      ),
    );
  }
}

/// Sonido de alerta desbloqueado por un clic del usuario. Los navegadores solo
/// permiten audio después de una interacción; el estado dura lo que la página.
bool _alertSoundUnlocked = false;

/// Lista de alertas SOS de la sección 6. Mientras la sección está abierta
/// consulta la lista cada 10 s con polling (no usa realtime). Si aparece una
/// alerta abierta que no estaba en la consulta anterior, suena el aviso y se
/// muestra un banner rojo con «Ver alerta». La primera consulta solo fija la
/// base: las alertas que ya estaban abiertas no suenan al abrir la sección.
class _SecurityAlertsView extends StatefulWidget {
  final int revision;
  final Future<List<Map<String, dynamic>>> Function() loadAlerts;
  final void Function(Map<String, dynamic> row) onOpenAlert;
  final Widget Function(Map<String, dynamic> row) itemBuilder;

  const _SecurityAlertsView({
    required this.revision,
    required this.loadAlerts,
    required this.onOpenAlert,
    required this.itemBuilder,
  });

  @override
  State<_SecurityAlertsView> createState() => _SecurityAlertsViewState();
}

class _SecurityAlertsViewState extends State<_SecurityAlertsView> {
  static const Duration _pollEvery = Duration(seconds: 10);
  static const String _alertAsset = 'sounds/alerta_sos.wav';

  final AudioPlayer _player = AudioPlayer();
  Timer? _timer;
  bool _polling = false;
  bool _baselineReady = false;
  final Set<String> _openIds = <String>{};
  List<Map<String, dynamic>>? _rows;
  Object? _error;
  Map<String, dynamic>? _newAlert;
  int _newCount = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_poll());
    _timer = Timer.periodic(_pollEvery, (_) => unawaited(_poll()));
  }

  @override
  void didUpdateWidget(covariant _SecurityAlertsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision) unawaited(_poll());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _poll() async {
    if (_polling || !mounted || !adminPageIsVisible()) return;
    _polling = true;
    try {
      final rows = await widget.loadAlerts();
      if (!mounted) return;
      final fresh = rows
          .where((row) => !_openIds.contains(row['id'].toString()))
          .toList();
      final announce = _baselineReady && fresh.isNotEmpty;
      _openIds
        ..clear()
        ..addAll(rows.map((row) => row['id'].toString()));
      setState(() {
        _rows = rows;
        _error = null;
        _baselineReady = true;
        if (announce) {
          _newAlert = fresh.first;
          _newCount = fresh.length;
        }
      });
      if (announce) unawaited(_playAlert());
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error);
    } finally {
      _polling = false;
    }
  }

  Future<void> _playAlert() async {
    if (!_alertSoundUnlocked) return;
    try {
      await _player.stop();
      await _player.play(AssetSource(_alertAsset));
    } catch (_) {
      // Si el navegador bloquea el audio, el banner visual sigue visible.
    }
  }

  Future<void> _enableSound() async {
    try {
      await _player.play(AssetSource(_alertAsset), volume: 1);
      _alertSoundUnlocked = true;
    } catch (_) {
      _alertSoundUnlocked = false;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'El navegador bloqueó el sonido. Vuelve a pulsar «Activar sonido de alertas».',
            ),
          ),
        );
      }
    }
    if (mounted) setState(() {});
  }

  void _dismissBanner() {
    setState(() {
      _newAlert = null;
      _newCount = 0;
    });
  }

  Widget _soundPrompt() {
    if (_alertSoundUnlocked) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          onPressed: _enableSound,
          icon: const Icon(Icons.volume_up_rounded),
          label: const Text('Activar sonido de alertas'),
        ),
      ),
    );
  }

  Widget _alertBanner() {
    final alert = _newAlert;
    if (alert == null) return const SizedBox.shrink();
    final name = alert['user_name']?.toString().trim() ?? '';
    final who = name.isEmpty ? 'Usuario Express' : name;
    final text = _newCount > 1
        ? 'Hay $_newCount alertas SOS nuevas. La más reciente es de $who.'
        : 'Nueva alerta SOS de $who.';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFD92D20),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(Icons.sos_rounded, color: Colors.white),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              _dismissBanner();
              widget.onOpenAlert(alert);
            },
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            child: const Text('Ver alerta'),
          ),
          IconButton(
            tooltip: 'Cerrar aviso',
            onPressed: _dismissBanner,
            icon: const Icon(Icons.close_rounded, color: Colors.white),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    if (rows == null) {
      if (_error != null) {
        return _ErrorView(error: _error, onRetry: () => unawaited(_poll()));
      }
      return const _Loading();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _soundPrompt(),
        _alertBanner(),
        if (_error != null)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'No se pudo actualizar la lista. Se reintentará en 10 segundos.',
              style: TextStyle(
                color: Color(0xFFB42318),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        Expanded(
          child: _Records(
            title: 'Seguridad / SOS',
            subtitle:
                'Emergencias activas registradas desde Viajes y Delivery. Se actualiza cada 10 segundos.',
            empty: 'No hay emergencias abiertas.',
            rows: rows,
            item: widget.itemBuilder,
          ),
        ),
      ],
    );
  }
}

/// Detalle de una alerta SOS. En pantallas de 900 px o más, pasajero a la
/// izquierda y conductor a la derecha; en pantallas pequeñas se apilan con el
/// pasajero primero. Solo muestra datos de admin_emergency_detail_v1 y no guarda
/// nada. «Resolver» llama admin_resolve_emergency_v3.
class _EmergencyDetailDialog extends StatefulWidget {
  final Future<Map<String, dynamic>> Function() loadDetail;
  final bool canResolve;
  final Future<bool> Function() onResolve;

  const _EmergencyDetailDialog({
    required this.loadDetail,
    required this.canResolve,
    required this.onResolve,
  });

  @override
  State<_EmergencyDetailDialog> createState() => _EmergencyDetailDialogState();
}

class _EmergencyDetailDialogState extends State<_EmergencyDetailDialog> {
  late Future<Map<String, dynamic>> _future;
  bool _resolving = false;

  @override
  void initState() {
    super.initState();
    _future = widget.loadDetail();
  }

  void _retry() {
    setState(() => _future = widget.loadDetail());
  }

  Future<void> _resolve() async {
    setState(() => _resolving = true);
    final ok = await widget.onResolve();
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
    } else {
      setState(() => _resolving = false);
    }
  }

  Future<void> _copyPhone(String phone) async {
    await Clipboard.setData(ClipboardData(text: phone));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Teléfono copiado.')),
    );
  }

  Future<void> _openMap(double lat, double lng) async {
    final uri = Uri.parse('https://www.google.com/maps?q=$lat,$lng');
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo abrir el mapa.')),
      );
    }
  }

  String _text(Object? value, String fallback) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? fallback : text;
  }

  double? _toDouble(Object? value) =>
      value == null ? null : double.tryParse(value.toString());

  String _tripStatus(String raw) =>
      raw == 'emergency' ? 'En emergencia' : friendlyStatus(raw);

  /// Tarjeta de una persona o de una sección del detalle.
  Widget _panel(String title, IconData icon, List<Widget> rows) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE4E7EC)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: adminBlue),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  color: adminDark,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...rows,
        ],
      ),
    );
  }

  Widget _section(String title, IconData icon, List<Widget> rows) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: _panel(title, icon, rows),
    );
  }

  Widget _line(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 124,
            child: Text(label, style: const TextStyle(color: adminMuted)),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  Widget _phoneLine(String label, Object? raw) {
    final phone = _text(raw, '');
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          SizedBox(
            width: 124,
            child: Text(label, style: const TextStyle(color: adminMuted)),
          ),
          Expanded(child: Text(phone.isEmpty ? 'Sin teléfono' : phone)),
          if (phone.isNotEmpty)
            IconButton(
              tooltip: 'Copiar teléfono',
              icon: const Icon(Icons.copy_rounded, size: 18),
              onPressed: () => _copyPhone(phone),
            ),
        ],
      ),
    );
  }

  Widget _errorBlock(Object? error) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'No se pudo cargar el detalle de la alerta.',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          error == null
              ? 'La consulta no devolvió datos.'
              : friendlyError(error),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _retry,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Reintentar'),
        ),
      ],
    );
  }

  Widget _body(Map<String, dynamic> detail, bool wide) {
    final emergency = _map(detail['emergency']);
    final passenger = _map(detail['passenger']);
    final driver = _map(detail['driver']);
    final trip = _map(detail['trip']);
    final delivery = _map(detail['delivery']);
    if (emergency.isEmpty) return _errorBlock(null);

    final lat = _toDouble(emergency['latitude']);
    final lng = _toDouble(emergency['longitude']);
    final hasTrip = trip.isNotEmpty;
    final hasDelivery = delivery.isNotEmpty;
    final passengerPhone = _text(passenger['phone'], '');
    final driverPhone = _text(driver['phone'], '');
    final samePhone =
        passengerPhone.isNotEmpty && passengerPhone == driverPhone;

    final passengerPanel = _panel('Pasajero', Icons.person_outline_rounded, [
      _line('Nombre', _text(passenger['name'], 'Usuario Express')),
      _phoneLine('Teléfono', passenger['phone']),
      _line('Correo', _text(passenger['email'], 'Sin correo registrado')),
      _line('Zona', _text(emergency['zone_name'], 'Sin zona')),
      _line(
        'Estado de cuenta',
        friendlyStatus(_text(passenger['account_status'], 'Sin dato')),
      ),
    ]);

    final driverPanel = driver.isEmpty
        ? _panel('Conductor', Icons.drive_eta_outlined, [
            _line('Asignado', 'Sin conductor asignado'),
          ])
        : _panel('Conductor', Icons.drive_eta_outlined, [
            _line('Nombre', _text(driver['name'], 'Sin nombre')),
            _phoneLine('Teléfono', driver['phone']),
            _line('Correo', _text(driver['email'], 'Sin correo registrado')),
            _line('Vehículo', _text(driver['vehicle'], 'No registrado')),
            _line('Placa', _text(driver['plate'], 'No registrada')),
            _line(
              'Calificación',
              driver['rating'] == null
                  ? 'Sin calificación'
                  : '${driver['rating']} / 5',
            ),
            _line(
              'Estado de cuenta',
              friendlyStatus(_text(driver['account_status'], 'Sin dato')),
            ),
            _line(
              'Conexión',
              friendlyStatus(_text(driver['online_status'], 'Sin dato')),
            ),
          ]);

    final people = wide
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: passengerPanel),
              const SizedBox(width: 14),
              Expanded(child: driverPanel),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              passengerPanel,
              const SizedBox(height: 12),
              driverPanel,
            ],
          );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (samePhone)
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: Text(
              'Mismo teléfono en ambas cuentas: revisa la cuenta de prueba.',
              style: TextStyle(
                color: Color(0xFFB54708),
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        people,
        const SizedBox(height: 14),
        if (hasTrip)
          _section('Viaje', Icons.route_outlined, [
            _line('Estado', _tripStatus(_text(trip['status'], 'Sin estado'))),
            _line('Servicio', friendlyCategory(_text(trip['category'], '—'))),
            _line('Origen', friendlyAddress(_text(trip['origin'], '—'))),
            _line('Destino', friendlyAddress(_text(trip['destination'], '—'))),
            _line(
              'Tarifa final',
              trip['final_fare'] == null
                  ? 'Sin tarifa final'
                  : adminMoney(trip['final_fare'], _text(trip['currency'], '')),
            ),
          ])
        else if (hasDelivery)
          _section('Envío', Icons.local_shipping_outlined, [
            _line(
              'Estado',
              friendlyStatus(_text(delivery['status'], 'Sin estado')),
            ),
            _line('Origen', friendlyAddress(_text(delivery['origin'], '—'))),
            _line('Destino', friendlyAddress(_text(delivery['destination'], '—'))),
            _line(
              'Paquete',
              friendlyPackage(_text(delivery['package_type'], '')),
            ),
            _line(
              'Tarifa',
              delivery['fare'] == null
                  ? 'Sin tarifa'
                  : adminMoney(
                      delivery['fare'],
                      _text(delivery['currency'], ''),
                    ),
            ),
          ])
        else
          _section('Viaje o envío', Icons.info_outline_rounded, [
            _line('Asociado', 'Sin viaje asociado'),
          ]),
        _section('Alerta', Icons.sos_rounded, [
          _line('Hora', _formatDate(emergency['created_at'])),
          _line(
            'Estado',
            friendlyStatus(_text(emergency['status'], 'Sin estado')),
          ),
        ]),
        _section('Ubicación', Icons.place_outlined, [
          if (lat != null && lng != null) ...[
            _line(
              'Coordenadas',
              '${lat.toStringAsFixed(6)}, ${lng.toStringAsFixed(6)}',
            ),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: () => _openMap(lat, lng),
              icon: const Icon(Icons.map_outlined),
              label: const Text('Abrir en mapa'),
            ),
          ] else
            _line('Ubicación', 'Sin ubicación enviada'),
        ]),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final wide = screenWidth >= 900;
    final contentWidth = wide
        ? 940.0
        : (screenWidth - 96).clamp(260.0, 520.0).toDouble();
    return AlertDialog(
      title: const Text('Detalle de alerta SOS'),
      content: SizedBox(
        width: contentWidth,
        child: FutureBuilder<Map<String, dynamic>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const SizedBox(
                height: 160,
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (snapshot.hasError) return _errorBlock(snapshot.error);
            final detail = snapshot.data ?? const <String, dynamic>{};
            if (detail.isEmpty) return _errorBlock(null);
            return SingleChildScrollView(child: _body(detail, wide));
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cerrar'),
        ),
        if (widget.canResolve)
          FilledButton.icon(
            onPressed: _resolving ? null : _resolve,
            icon: const Icon(Icons.check_circle_outline_rounded),
            label: const Text('Resolver'),
          ),
      ],
    );
  }
}

class _ScopeSelectionRequired extends StatelessWidget {
  final VoidCallback onPick;
  const _ScopeSelectionRequired({required this.onPick});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.location_city_rounded, size: 42, color: adminBlue),
            const SizedBox(height: 12),
            const Text('Elige una ciudad', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: adminDark)),
            const SizedBox(height: 6),
            const Text('Puedes dejarla fija para que el panel abra siempre ahí.',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: adminMuted)),
            const SizedBox(height: 16),
            FilledButton(onPressed: onPick, child: const Text('Elegir ciudad')),
          ]),
        ),
      );
}

class _PermissionRestricted extends StatelessWidget {
  const _PermissionRestricted();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.lock_outline_rounded,
              size: 44,
              color: Color(0xFF64748B),
            ),
            SizedBox(height: 12),
            Text(
              'Módulo no habilitado para esta cuenta',
              style: TextStyle(
                color: adminDark,
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
            SizedBox(height: 6),
            Text(
              'Tu rol o tus permisos no incluyen este módulo.',
              textAlign: TextAlign.center,
              style: TextStyle(color: adminMuted, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _Navigation extends StatelessWidget {
  final int selected;
  final List<(String, List<AdminMenuItem>)> groups;
  final Set<int> allowedSections;
  final ValueChanged<int> onSelected;
  final VoidCallback onExit;

  const _Navigation({
    required this.selected,
    required this.groups,
    required this.allowedSections,
    required this.onSelected,
    required this.onExit,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: adminNavy,
      child: SafeArea(
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 20, 18, 14),
              child: _Brand(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF17243B), Color(0xFF101A2C)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: const Color(0xFF263650)),
                ),
                child: const Row(
                  children: [
                    CircleAvatar(
                      radius: 17,
                      backgroundColor: Color(0xFF1E3A5F),
                      child: Icon(
                        Icons.apartment_rounded,
                        size: 18,
                        color: adminCyan,
                      ),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'EMPRESA ACTUAL',
                            style: TextStyle(
                              color: Color(0xFF8FA3BF),
                              fontSize: 8,
                              fontWeight: FontWeight.w900,
                              letterSpacing: .9,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'Express Delivery',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.unfold_more_rounded,
                      size: 16,
                      color: Color(0xFF8FA3BF),
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1, color: Color(0xFF1E2B41)),
            Expanded(
              child: ColoredBox(
                color: adminNavy,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(8, 10, 8, 12),
                  children: [
                    for (final group in groups) ...[
                      if (group.$1.isNotEmpty) Padding(
                        padding: const EdgeInsets.fromLTRB(11, 12, 10, 6),
                        child: Text(
                          group.$1,
                          style: const TextStyle(
                            color: Color(0xFF71839D),
                            fontSize: 8,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.05,
                          ),
                        ),
                      ),
                      for (final item in group.$2)
                        _NavEntry(
                          item: item,
                          selected: item.sections.contains(selected),
                          onSelected: onSelected,
                        ),
                    ],
                  ],
                ),
              ),
            ),
            const Divider(height: 1, color: Color(0xFF1E2B41)),
            const AdminUpdateMenuTile(),
            Padding(
              padding: const EdgeInsets.all(8),
              child: ListTile(
                dense: true,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                leading: const Icon(
                  Icons.logout_rounded,
                  size: 18,
                  color: Color(0xFF94A3B8),
                ),
                title: const Text(
                  'Cerrar sesión',
                  style: TextStyle(
                    color: Color(0xFFD9E2EF),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onTap: onExit,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavEntry extends StatelessWidget {
  final AdminMenuItem item;
  final bool selected;
  final ValueChanged<int> onSelected;

  const _NavEntry({
    required this.item,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => onSelected(item.sections.first),
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(
              color: selected ? const Color(0xFF173A68) : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected ? const Color(0xFF25558E) : Colors.transparent,
              ),
              boxShadow: selected
                  ? const [
                      BoxShadow(
                        color: Color(0x3322D3EE),
                        blurRadius: 14,
                        offset: Offset(0, 5),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              children: [
                Container(
                  width: 31,
                  height: 31,
                  decoration: BoxDecoration(
                    color: selected
                        ? const Color(0xFF1E4E83)
                        : const Color(0xFF142037),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(
                    item.icon,
                    size: 17,
                    color: selected ? adminCyan : const Color(0xFF91A4BF),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    item.label,
                    style: TextStyle(
                      color: selected ? Colors.white : const Color(0xFFC5D0DF),
                      fontSize: 12.5,
                      fontWeight: selected ? FontWeight.w900 : FontWeight.w600,
                    ),
                  ),
                ),
                ListenableBuilder(
                  listenable: Listenable.merge([adminPending, adminServicesAttention]),
                  builder: (_, __) {
                    final count = adminPendingOf(item);
                    if (count == 0) {
                      return selected
                          ? const Icon(Icons.chevron_right_rounded, size: 17, color: adminCyan)
                          : const SizedBox.shrink();
                    }
                    final urgent = item.sections.first == 6;
                    return AdminCountBadge(count,
                        color: urgent ? const Color(0xFFD92D20) : adminCyan, ink: urgent ? Colors.white : adminNavy);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  final bool compact;
  const _Brand({this.compact = false});

  @override
  Widget build(BuildContext context) {
    final primary = compact ? adminDark : Colors.white;
    final secondary = compact ? adminMuted : const Color(0xFF8FA3BF);

    final text = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Express Delivery',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: primary,
            fontWeight: FontWeight.w900,
            fontSize: 14,
            letterSpacing: -.2,
          ),
        ),
        if (!compact)
          Text(
            'COMMAND CENTER',
            style: TextStyle(
              color: secondary,
              fontSize: 8,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.4,
            ),
          ),
      ],
    );

    return Row(
      mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
      children: [
        Container(
          width: compact ? 34 : 39,
          height: compact ? 34 : 39,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF2563EB), Color(0xFF22D3EE)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(11),
            boxShadow: const [
              BoxShadow(
                color: Color(0x3322D3EE),
                blurRadius: 12,
                offset: Offset(0, 5),
              ),
            ],
          ),
          child: const Icon(Icons.bolt_rounded, color: Colors.white, size: 21),
        ),
        const SizedBox(width: 10),
        if (compact) Flexible(child: text) else Expanded(child: text),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  final String title;
  final String subtitle;
  final String? badge;
  // Acción opcional (por ejemplo «Ver en vivo») dentro del banner, a la derecha.
  final Widget? action;

  const _Header({
    required this.title,
    required this.subtitle,
    this.badge,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F2854), Color(0xFF174B91), Color(0xFF0D6B8D)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33174B91),
            blurRadius: 26,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: AdminBar(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withOpacity(.18)),
            ),
            child: const Icon(
              Icons.bolt_rounded,
              color: Colors.white,
              size: 25,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 9,
                  runSpacing: 6,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: -.4,
                      ),
                    ),
                    if (badge != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF16A34A),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: const [
                            BoxShadow(color: Color(0x3316A34A), blurRadius: 10),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(
                              width: 6,
                              height: 6,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Color(0xFFBBF7D0),
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              badge!,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Color(0xFFD7E7FA),
                    height: 1.35,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (action != null) ...[const SizedBox(width: 16), action!],
        ],
      ),
    );
  }
}


class _LiveSidePanel extends StatefulWidget {
  final List<Map<String, dynamic>> trips;
  final List<Map<String, dynamic>> services;
  final ValueChanged<String>? onOpen;
  final List<Map<String, dynamic>> queuedTrips;
  final List<Map<String, dynamic>> drivers;
  final String? selectedTripId;
  final ValueChanged<String?> onTripSelected;
  final VoidCallback onShowDrivers;

  const _LiveSidePanel({
    required this.trips,
    required this.services,
    this.onOpen,
    this.queuedTrips = const [],
    required this.drivers,
    required this.selectedTripId,
    required this.onTripSelected,
    required this.onShowDrivers,
  });

  @override
  State<_LiveSidePanel> createState() => _LiveSidePanelState();
}

class _LiveSidePanelState extends State<_LiveSidePanel> {
  bool showDrivers = false;

  @override
  Widget build(BuildContext context) {
    final online = widget.drivers.where((row) {
      final status = _driverLiveStatus(row, widget.trips);
      return status != 'offline';
    }).length;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE4EAF2)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: _LiveMetricCard(
                    label: 'En curso',
                    value: widget.services.length,
                    icon: Icons.route_rounded,
                    soft: const Color(0xFFE5F8F1),
                    accent: const Color(0xFF12A66A),
                    note: 'En tiempo real',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _LiveMetricCard(
                    label: 'Conductores',
                    value: online,
                    icon: Icons.groups_2_outlined,
                    soft: const Color(0xFFF0E8FF),
                    accent: const Color(0xFF7A2CF3),
                    note: 'Conectados ahora',
                  ),
                ),
              ],
            ),
          ),
          Container(
            height: 45,
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: Color(0xFFEEF1F5)),
                bottom: BorderSide(color: Color(0xFFEEF1F5)),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _LiveTab(
                    label: 'En curso (' + widget.services.length.toString() + ')',
                    selected: !showDrivers,
                    onTap: () {
                      if (showDrivers) setState(() => showDrivers = false);
                    },
                  ),
                ),
                Expanded(
                  child: _LiveTab(
                    label: 'Conductores (' +
                        widget.drivers.length.toString() +
                        ')',
                    selected: showDrivers,
                    onTap: () {
                      if (!showDrivers) {
                        setState(() => showDrivers = true);
                        widget.onShowDrivers();
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
          if (!showDrivers && widget.selectedTripId != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 9, 8, 9),
              color: const Color(0xFFEFF6FF),
              child: Row(
                children: [
                  const Icon(
                    Icons.filter_center_focus_rounded,
                    size: 16,
                    color: adminBlue,
                  ),
                  const SizedBox(width: 7),
                  const Expanded(
                    child: Text(
                      'Vista enfocada en un solo servicio',
                      style: TextStyle(
                        color: adminBlue,
                        fontSize: 9,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => widget.onTripSelected(null),
                    icon: const Icon(Icons.close_rounded, size: 15),
                    label: const Text('Mostrar todo'),
                    style: TextButton.styleFrom(
                      foregroundColor: adminBlue,
                      textStyle: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: showDrivers
                ? _LiveDriverList(drivers: widget.drivers, trips: widget.trips)
                : Column(
                    children: [
                      // Solo al seleccionar un viaje: se muestra el que espera a
                      // que ese termine. Sin selección no se agrega nada a la lista.
                      if (widget.selectedTripId != null)
                        _LiveQueuedSection(
                          title: 'En espera después de este viaje',
                          emptyText: 'Este viaje no tiene un viaje en espera.',
                          queuedTrips: widget.queuedTrips
                              .where((q) =>
                                  (q['current_trip_id'] ?? '').toString() ==
                                  widget.selectedTripId)
                              .toList(),
                        ),
                      Expanded(
                        child: _LiveServiceList(
                          queuedTrips: widget.queuedTrips,
                          services: widget.services,
                          selectedTripId: widget.selectedTripId,
                          onSelected: widget.onTripSelected,
                          onOpen: widget.onOpen,
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _LiveMetricCard extends StatelessWidget {
  final String label;
  final int value;
  final IconData icon;
  final Color soft;
  final Color accent;
  final String note;

  const _LiveMetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.soft,
    required this.accent,
    required this.note,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 104),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: const Color(0xFFFDFEFF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE9EDF3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: soft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: accent),
              ),
              const Spacer(),
              Text(
                value.toString(),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: adminDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: adminDark,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            note,
            style: TextStyle(
              color: accent,
              fontSize: 8,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _LiveTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          Center(
            child: Text(
              label,
              style: TextStyle(
                color: selected ? adminBlue : adminMuted,
                fontSize: 10,
                fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
              ),
            ),
          ),
          if (selected)
            Container(
              height: 2,
              margin: const EdgeInsets.symmetric(horizontal: 16),
              color: adminBlue,
            ),
        ],
      ),
    );
  }
}

class _LiveServiceList extends StatelessWidget {
  final List<Map<String, dynamic>> services;
  final List<Map<String, dynamic>> queuedTrips;
  final String? selectedTripId;
  final ValueChanged<String?> onSelected;
  final ValueChanged<String>? onOpen;

  const _LiveServiceList({
    required this.services,
    this.queuedTrips = const [],
    required this.selectedTripId,
    required this.onSelected,
    this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    if (services.isEmpty) {
      return const Center(
        child: Text(
          'No hay servicios en curso.',
          style: TextStyle(color: adminMuted, fontSize: 12.5),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(10),
      itemCount: services.length,
      separatorBuilder: (_, __) => const Divider(height: 1, color: Color(0xFFEDF1F6)),
      itemBuilder: (context, index) {
        final p = services[index];
        final id = p['live_id'].toString();
        final (label, color) = serviceState(p);
        final waiting = queuedTrips.where((q) => (q['current_trip_id'] ?? '').toString() == id).length;
        final driver = svText(p['driver_name']);
        return Material(
          color: id == selectedTripId ? const Color(0xFFEFF6FF) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => onSelected(id),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
              child: Row(children: [
                ServiceIcon(serviceKindOf(p)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Wrap(spacing: 6, runSpacing: 3, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      Text('#${p['ref']}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                      SvChip(label, color),
                      if (waiting > 0) const SvChip('1 en espera', svAmber),
                    ]),
                    const SizedBox(height: 3),
                    Text('${serviceFrom(p)} → ${serviceTo(p)}', maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: Color(0xFF334155))),
                    Text(driver.isEmpty ? 'Sin ${serviceWho(p)}' : driver, style: const TextStyle(fontSize: 12, color: adminMuted)),
                  ]),
                ),
                if (onOpen != null)
                  IconButton(
                    tooltip: 'Abrir ficha',
                    onPressed: () => onOpen!('${p['id']}'),
                    icon: const Icon(Icons.open_in_new_rounded, size: 19, color: adminBlue),
                  ),
              ]),
            ),
          ),
        );
      },
    );
  }
}

class _LiveDriverList extends StatelessWidget {
  final List<Map<String, dynamic>> drivers;
  final List<Map<String, dynamic>> trips;

  const _LiveDriverList({required this.drivers, required this.trips});

  @override
  Widget build(BuildContext context) {
    if (drivers.isEmpty) {
      return const Center(
        child: Text(
          'No hay conductores para mostrar.',
          style: TextStyle(color: adminMuted, fontSize: 10),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: drivers.length,
      separatorBuilder: (_, __) =>
          const Divider(height: 1, color: Color(0xFFEEF1F5)),
      itemBuilder: (context, index) {
        final row = drivers[index];
        final status = _driverLiveStatus(row, trips);
        final name = (row['name'] ??
                row['full_name'] ??
                row['driver_name'] ??
                'Conductor')
            .toString();

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              _DriverAvatar(
                photoUrl: row['map_photo_url']?.toString(),
                fallbackPhotoUrl: row['map_photo_original_url']?.toString(),
                color: _driverStatusColor(status),
                size: 30,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: adminDark,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: _driverStatusColor(status),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                _driverStatusLabel(status),
                style: const TextStyle(
                  color: adminMuted,
                  fontSize: 8,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _OperationsMap extends StatefulWidget {
  final List<Map<String, dynamic>> drivers;
  final List<Map<String, dynamic>> trips;
  final List<Map<String, dynamic>> services;
  final ValueChanged<String>? onService;
  final List<Map<String, dynamic>> queuedTrips;
  final List<Map<String, dynamic>> deliveries;
  final List<Map<String, dynamic>> emergencies;
  final Map<String, dynamic>? selectedZone;
  final Map<String, dynamic>? selectedTrip;
  final bool fullScreen;

  const _OperationsMap({
    super.key,
    required this.drivers,
    required this.trips,
    this.services = const [],
    this.onService,
    this.queuedTrips = const [],
    required this.deliveries,
    required this.emergencies,
    this.selectedZone,
    this.selectedTrip,
    this.fullScreen = false,
  });

  @override
  State<_OperationsMap> createState() => _OperationsMapState();
}

class _OperationsMapState extends State<_OperationsMap> {
  String? _selectedDriverId;
  Future<List<LatLng>>? _routeFuture;
  String? _routeTripId;

  @override
  void initState() {
    super.initState();
    _syncRoute();
  }

  @override
  void didUpdateWidget(covariant _OperationsMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldId = oldWidget.selectedTrip?['id']?.toString();
    final newId = widget.selectedTrip?['id']?.toString();
    if (oldId != newId) {
      _selectedDriverId = null;
      _syncRoute();
    }
  }

  void _syncRoute() {
    final trip = widget.selectedTrip;
    final id = trip?['id']?.toString();
    if (trip == null || id == null || id.isEmpty) {
      _routeTripId = null;
      _routeFuture = null;
      return;
    }
    if (_routeTripId == id && _routeFuture != null) return;
    _routeTripId = id;
    _routeFuture = _fetchTripRoute(trip);
  }

  static LatLng? _point(
    Map<String, dynamic>? row,
    String latKey,
    String lngKey,
  ) {
    final lat = _toDouble(row?[latKey]);
    final lng = _toDouble(row?[lngKey]);
    if (lat == null || lng == null) return null;
    if (!lat.isFinite || !lng.isFinite) return null;
    if (lat < -90 || lat > 90 || lng < -180 || lng > 180) return null;
    return LatLng(lat, lng);
  }

  static String _driverId(Map<String, dynamic> row) =>
      (row['user_id'] ?? row['driver_id'] ?? row['id'] ?? '').toString();

  Map<String, dynamic>? _driverForTrip(Map<String, dynamic> trip) {
    final tripDriverId =
        (trip['driver_id'] ?? trip['driver_user_id'] ?? '').toString();
    if (tripDriverId.isEmpty) return null;
    for (final driver in widget.drivers) {
      if (_driverId(driver) == tripDriverId) return driver;
    }
    return null;
  }

  Map<String, dynamic>? _selectedDriver() {
    final id = _selectedDriverId;
    if (id == null || id.isEmpty) return null;
    for (final driver in widget.drivers) {
      if (_driverId(driver) == id) return driver;
    }
    return null;
  }

  Future<List<LatLng>> _fetchTripRoute(Map<String, dynamic> trip) async {
    final from = _point(trip, 'pickup_latitude', 'pickup_longitude');
    final to = _point(trip, 'destination_latitude', 'destination_longitude');
    if (from == null || to == null) return const <LatLng>[];

    final fallback = <LatLng>[from, to];
    try {
      final uri = Uri.parse(
        'https://router.project-osrm.org/route/v1/driving/' +
            from.longitude.toString() +
            ',' +
            from.latitude.toString() +
            ';' +
            to.longitude.toString() +
            ',' +
            to.latitude.toString() +
            '?overview=full&geometries=geojson',
      );
      final response = await http.get(uri).timeout(const Duration(seconds: 5));
      if (response.statusCode != 200) return fallback;

      final decoded = jsonDecode(response.body);
      if (decoded is! Map || decoded['routes'] is! List) return fallback;
      final routes = decoded['routes'] as List;
      if (routes.isEmpty || routes.first is! Map) return fallback;
      final geometry = (routes.first as Map)['geometry'];
      if (geometry is! Map || geometry['coordinates'] is! List) {
        return fallback;
      }

      final points = <LatLng>[];
      for (final raw in geometry['coordinates'] as List) {
        if (raw is! List || raw.length < 2) continue;
        final lng = _toDouble(raw[0]);
        final lat = _toDouble(raw[1]);
        if (lat == null || lng == null) continue;
        if (!lat.isFinite ||
            !lng.isFinite ||
            lat < -90 ||
            lat > 90 ||
            lng < -180 ||
            lng > 180) {
          continue;
        }
        points.add(LatLng(lat, lng));
      }
      return points.length >= 2 ? points : fallback;
    } catch (_) {
      return fallback;
    }
  }

  static ({LatLng center, double zoom}) _cameraFor(
    List<LatLng> points,
    LatLng fallback,
  ) {
    if (points.isEmpty) return (center: fallback, zoom: 13);
    var minLat = points.first.latitude;
    var maxLat = points.first.latitude;
    var minLng = points.first.longitude;
    var maxLng = points.first.longitude;
    for (final point in points.skip(1)) {
      if (point.latitude < minLat) minLat = point.latitude;
      if (point.latitude > maxLat) maxLat = point.latitude;
      if (point.longitude < minLng) minLng = point.longitude;
      if (point.longitude > maxLng) maxLng = point.longitude;
    }
    final spanLat = maxLat - minLat;
    final spanLng = maxLng - minLng;
    final span = spanLat > spanLng ? spanLat : spanLng;

    final zoom = span < .004
        ? 16.0
        : span < .008
            ? 15.0
            : span < .018
                ? 14.0
                : span < .04
                    ? 13.0
                    : span < .08
                        ? 12.0
                        : span < .16
                            ? 11.0
                            : 10.0;

    return (
      center: LatLng((minLat + maxLat) / 2, (minLng + maxLng) / 2),
      zoom: zoom,
    );
  }

  Marker _driverMarker(
    Map<String, dynamic> row,
    String status, {
    String? tooltip,
  }) {
    final point = _point(row, 'latitude', 'longitude');
    if (point == null) {
      return Marker(
        point: const LatLng(0, 0),
        width: 0,
        height: 0,
        child: const SizedBox.shrink(),
      );
    }

    final id = _driverId(row);
    final name =
        (row['full_name'] ?? row['name'] ?? row['driver_name'] ?? 'Conductor')
            .toString();
    return Marker(
      point: point,
      width: 48,
      height: 48,
      child: Tooltip(
        message: tooltip ?? (name + ' · ' + _driverStatusLabel(status)),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: () {
              if (id.isEmpty) return;
              setState(() {
                _selectedDriverId = _selectedDriverId == id ? null : id;
              });
            },
            child: _DriverPhotoDot(
              photoUrl: row['map_photo_url']?.toString(),
              fallbackPhotoUrl: row['map_photo_original_url']?.toString(),
              color: _driverStatusColor(status),
            ),
          ),
        ),
      ),
    );
  }

  Marker _entityMarker({
    required LatLng point,
    required Widget child,
    required String tooltip,
    double width = 48,
    double height = 48,
  }) {
    return Marker(
      point: point,
      width: width,
      height: height,
      child: Tooltip(message: tooltip, child: child),
    );
  }

  Widget _buildMap(List<LatLng> routePoints) {
    final focusedTrip = widget.selectedTrip;
    final focused = focusedTrip != null;
    final markers = <Marker>[];
    final polylines = <Polyline>[];
    final cameraPoints = <LatLng>[];

    Map<String, dynamic>? focusedDriver;
    LatLng? driverPoint;
    LatLng? pickupPoint;
    LatLng? destinationPoint;

    if (focused) {
      pickupPoint = _point(focusedTrip, 'pickup_latitude', 'pickup_longitude');
      destinationPoint = _point(
        focusedTrip,
        'destination_latitude',
        'destination_longitude',
      );
      focusedDriver = _driverForTrip(focusedTrip);
      driverPoint = _point(focusedDriver, 'latitude', 'longitude');

      if (routePoints.length >= 2) {
        polylines.add(
          Polyline(points: routePoints, strokeWidth: 5, color: adminBlue),
        );
        cameraPoints.addAll(routePoints);
      } else {
        if (pickupPoint != null) cameraPoints.add(pickupPoint);
        if (destinationPoint != null) cameraPoints.add(destinationPoint);
      }

      if (pickupPoint != null) {
        markers.add(
          _entityMarker(
            point: pickupPoint,
            tooltip: 'Punto A · ' +
                (focusedTrip['pickup_address'] ?? 'Origen').toString(),
            child: const _TripPointMarker(label: 'A', color: Color(0xFF12B76A)),
          ),
        );
      }

      if (destinationPoint != null) {
        markers.add(
          _entityMarker(
            point: destinationPoint,
            tooltip: 'Punto B · ' +
                (focusedTrip['destination_address'] ?? 'Destino').toString(),
            child: const _TripPointMarker(label: 'B', color: Color(0xFFE5484D)),
          ),
        );
      }

      // Viaje en espera ligado a este viaje: se ve su punto de recogida (2) y
      // una línea desde el destino de este viaje.
      for (final queued in widget.queuedTrips) {
        if ((queued['current_trip_id'] ?? '').toString() !=
            (focusedTrip['id'] ?? '').toString()) {
          continue;
        }
        final queuedPoint =
            _point(queued, 'pickup_latitude', 'pickup_longitude');
        if (queuedPoint == null) continue;
        cameraPoints.add(queuedPoint);
        if (destinationPoint != null) {
          polylines.add(
            Polyline(
              points: [destinationPoint, queuedPoint],
              strokeWidth: 3,
              color: const Color(0xFFF79009),
            ),
          );
        }
        markers.add(
          _entityMarker(
            point: queuedPoint,
            tooltip: 'En espera · ' +
                (queued['passenger_name'] ?? 'Pasajero').toString() +
                ' · recogida ' +
                (queued['pickup_address'] ?? '').toString(),
            child: const _TripPointMarker(
              label: '2',
              color: Color(0xFFF79009),
            ),
          ),
        );
      }

      final status =
          (focusedTrip['status'] ?? 'activo').toString().toLowerCase();
      final passengerPoint =
          (status == 'in_progress' || status == 'emergency') &&
                  driverPoint != null
              ? driverPoint
              : pickupPoint;
      final passengerName =
          (focusedTrip['passenger_name'] ?? 'Pasajero').toString();

      if (driverPoint != null && focusedDriver != null) {
        cameraPoints.add(driverPoint);
        final driverStatus = _driverLiveStatus(focusedDriver, widget.trips);
        final samePartyPoint = passengerPoint != null &&
            (passengerPoint.latitude - driverPoint.latitude).abs() < .000001 &&
            (passengerPoint.longitude - driverPoint.longitude).abs() < .000001;

        if (samePartyPoint) {
          final id = _driverId(focusedDriver);
          markers.add(
            _entityMarker(
              point: driverPoint,
              width: 66,
              height: 54,
              tooltip: 'Conductor + ' + passengerName,
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: () {
                    if (id.isEmpty) return;
                    setState(() {
                      _selectedDriverId = _selectedDriverId == id ? null : id;
                    });
                  },
                  child: _TripPartyMarker(
                    driverColor: _driverStatusColor(driverStatus),
                    driverPhotoUrl: focusedDriver['map_photo_url']?.toString(),
                    driverFallbackPhotoUrl:
                        focusedDriver['map_photo_original_url']?.toString(),
                  ),
                ),
              ),
            ),
          );
        } else {
          markers.add(
            _driverMarker(
              focusedDriver,
              driverStatus,
              tooltip: (focusedTrip['driver_name'] ?? 'Conductor').toString() +
                  ' · ' +
                  _driverStatusLabel(driverStatus),
            ),
          );
        }
      }

      if (passengerPoint != null &&
          (driverPoint == null ||
              (passengerPoint.latitude - driverPoint.latitude).abs() >=
                  .000001 ||
              (passengerPoint.longitude - driverPoint.longitude).abs() >=
                  .000001)) {
        markers.add(
          _entityMarker(
            point: passengerPoint,
            tooltip: passengerName + ' · Pasajero',
            child: const _PassengerMapMarker(),
          ),
        );
        cameraPoints.add(passengerPoint);
      }
    } else {
      for (final row in widget.drivers) {
        final status = _driverLiveStatus(row, widget.trips);
        final point = _point(row, 'latitude', 'longitude');
        if (point == null) continue;
        markers.add(_driverMarker(row, status));
        cameraPoints.add(point);
      }

      // Cada servicio se ve en su punto de retiro con el icono y el color de su tipo; al tocarlo se enfoca.
      for (final row in widget.services) {
        final point = _point(row, 'pickup_latitude', 'pickup_longitude');
        if (point == null) continue;
        final kind = serviceKindOf(row);
        final photo = row['passenger_photo_url']?.toString().trim() ?? '';
        markers.add(
          _entityMarker(
            point: point,
            width: 40,
            height: 40,
            tooltip: '${kind.name} #${row['ref']} · ${serviceFrom(row)}',
            child: GestureDetector(
              onTap: () => widget.onService?.call(row['live_id'].toString()),
              child: serviceIsRide(row) && photo.isNotEmpty
                  ? _PassengerPhotoDot(photoUrl: photo)
                  : _MapDot(icon: kind.icon, color: kind.color),
            ),
          ),
        );
      }

      for (final row in widget.emergencies) {
        final point = _point(row, 'latitude', 'longitude');
        if (point == null) continue;
        markers.add(
          _entityMarker(
            point: point,
            tooltip: 'SOS · ' + (row['user_name'] ?? 'Usuario').toString(),
            child: const _MapDot(
              icon: Icons.sos_rounded,
              color: Color(0xFFD92D20),
            ),
          ),
        );
      }
    }

    final zoneLat = _toDouble(widget.selectedZone?['center_latitude']);
    final zoneLng = _toDouble(widget.selectedZone?['center_longitude']);
    final zoneRadiusKm = _toDouble(widget.selectedZone?['radius_km']);
    final fallback = zoneLat != null && zoneLng != null
        ? LatLng(zoneLat, zoneLng)
        : _center(
            widget.drivers,
            widget.trips,
            widget.deliveries,
            widget.emergencies,
          );

    final camera = focused
        ? _cameraFor(cameraPoints, fallback)
        : (
            center: fallback,
            zoom: widget.selectedZone != null
                ? 13.5
                : (widget.fullScreen ? 13.0 : 12.0),
          );

    final available = widget.drivers
        .where((d) => _driverLiveStatus(d, widget.trips) == 'available')
        .length;
    final noSignal = widget.drivers
        .where((d) => _driverLiveStatus(d, widget.trips) == 'signal')
        .length;
    final inTrip = widget.drivers
        .where((d) => _driverLiveStatus(d, widget.trips) == 'trip')
        .length;
    final offline = widget.drivers
        .where((d) => _driverLiveStatus(d, widget.trips) == 'offline')
        .length;

    final selectedDriver = _selectedDriver();
    final map = FlutterMap(
      key: ValueKey(
        focused
            ? 'focused-' +
                (focusedTrip['id'] ?? '').toString() +
                '-' +
                routePoints.length.toString()
            : 'overview-' + (widget.selectedZone?['id'] ?? 'all').toString(),
      ),
      options: MapOptions(
        initialCenter: camera.center,
        initialZoom: camera.zoom,
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.express.delivery',
        ),
        if (!focused &&
            zoneLat != null &&
            zoneLng != null &&
            zoneRadiusKm != null)
          CircleLayer(
            circles: [
              CircleMarker(
                point: LatLng(zoneLat, zoneLng),
                radius: zoneRadiusKm * 1000,
                useRadiusInMeter: true,
                color: const Color(0x1F0B57D0),
                borderColor: adminBlue,
                borderStrokeWidth: 2,
              ),
            ],
          ),
        if (polylines.isNotEmpty) PolylineLayer(polylines: polylines),
        if (markers.isNotEmpty) MarkerLayer(markers: markers),
        const RichAttributionWidget(
          attributions: [TextSourceAttribution('OpenStreetMap contributors')],
        ),
      ],
    );

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      surfaceTintColor: Colors.white,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          if (!widget.fullScreen) ...[
            const Padding(
              padding: EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(Icons.map_outlined, color: adminBlue),
                  SizedBox(width: 8),
                  Text(
                    'Mapa operativo',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
          ],
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(child: map),
                if (focused)
                  Positioned(
                    top: 12,
                    left: 12,
                    right: selectedDriver == null ? 12 : 320,
                    child: _FocusedTripMapBanner(trip: focusedTrip),
                  )
                else if (widget.selectedZone != null)
                  Positioned(
                    top: 12,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(.94),
                        borderRadius: BorderRadius.circular(9),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x1A101828),
                            blurRadius: 10,
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Text(
                        (widget.selectedZone?['name'] ?? 'Zona').toString(),
                        style: const TextStyle(
                          color: adminDark,
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                if (selectedDriver != null)
                  Positioned(
                    top: 12,
                    right: 12,
                    child: _DriverMapCard(
                      driver: selectedDriver,
                      status: _driverLiveStatus(selectedDriver, widget.trips),
                      onClose: () => setState(() => _selectedDriverId = null),
                    ),
                  ),
                Positioned(
                  left: 12,
                  bottom: 12,
                  child: focused
                      ? const _FocusedTripLegend()
                      : _MapStatusLegend(
                          available: available,
                          noSignal: noSignal,
                          inTrip: inTrip,
                          offline: offline,
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final trip = widget.selectedTrip;
    if (trip == null) return _buildMap(const <LatLng>[]);

    final fallback = <LatLng>[
      if (_point(trip, 'pickup_latitude', 'pickup_longitude') case final p?) p,
      if (_point(trip, 'destination_latitude', 'destination_longitude')
          case final p?)
        p,
    ];

    return FutureBuilder<List<LatLng>>(
      future: _routeFuture,
      initialData: fallback,
      builder: (context, snapshot) {
        return _buildMap(snapshot.data ?? fallback);
      },
    );
  }
}

class _TripPointMarker extends StatelessWidget {
  final String label;
  final Color color;

  const _TripPointMarker({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 15,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

/// Punto de recogida: foto del pasajero con borde morado. Sin foto, icono de
/// persona (nunca un vehículo, que se confunde con un conductor).
class _PassengerPhotoDot extends StatelessWidget {
  final String? photoUrl;

  const _PassengerPhotoDot({required this.photoUrl});

  @override
  Widget build(BuildContext context) {
    const purple = Color(0xFF7A2CF3);
    final url = photoUrl?.trim() ?? '';
    if (url.isEmpty) return const _PassengerMapMarker();
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: const BoxDecoration(
        color: purple,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: ClipOval(
        child: _ResilientNetworkImage(
          url: url,
          fallbackUrl: null,
          size: null,
          placeholder: const _PassengerMapMarker(),
        ),
      ),
    );
  }
}

class _PassengerMapMarker extends StatelessWidget {
  const _PassengerMapMarker();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: const Color(0xFF7A2CF3),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: const Icon(Icons.person_rounded, color: Colors.white, size: 20),
    );
  }
}

class _TripPartyMarker extends StatelessWidget {
  final Color driverColor;
  final String? driverPhotoUrl;
  final String? driverFallbackPhotoUrl;

  const _TripPartyMarker({
    required this.driverColor,
    this.driverPhotoUrl,
    this.driverFallbackPhotoUrl,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 64,
      height: 52,
      child: Stack(
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: 42,
              height: 42,
              child: _DriverPhotoDot(
                photoUrl: driverPhotoUrl,
                fallbackPhotoUrl: driverFallbackPhotoUrl,
                color: driverColor,
              ),
            ),
          ),
          const Align(
            alignment: Alignment.bottomRight,
            child: SizedBox(
              width: 36,
              height: 36,
              child: _PassengerMapMarker(),
            ),
          ),
        ],
      ),
    );
  }
}

class _FocusedTripMapBanner extends StatelessWidget {
  final Map<String, dynamic> trip;

  const _FocusedTripMapBanner({required this.trip});

  @override
  Widget build(BuildContext context) {
    final id = (trip['id'] ?? '').toString();
    final shortId = id.length > 7 ? id.substring(0, 7).toUpperCase() : id;
    final passenger = (trip['passenger_name'] ?? 'Pasajero').toString();
    final driver = (trip['driver_name'] ?? 'Sin conductor').toString();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(.96),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: const Color(0xFFBFDBFE)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A101828),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(
            Icons.filter_center_focus_rounded,
            size: 18,
            color: adminBlue,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Viaje #' +
                  (shortId.isEmpty ? 'ACTIVO' : shortId) +
                  ' · ' +
                  passenger +
                  ' · ' +
                  driver,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: adminDark,
                fontSize: 10,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DriverMapCard extends StatelessWidget {
  final Map<String, dynamic> driver;
  final String status;
  final VoidCallback onClose;

  const _DriverMapCard({
    required this.driver,
    required this.status,
    required this.onClose,
  });

  String _value(String key, {String fallback = '—'}) {
    final value = driver[key]?.toString().trim();
    return value == null || value.isEmpty ? fallback : value;
  }

  @override
  Widget build(BuildContext context) {
    final updated = DateTime.tryParse(_value('location_updated_at'));
    final updatedLabel = updated == null
        ? 'Sin hora de ubicación'
        : 'Última ubicación hace ' +
            DateTime.now()
                .toUtc()
                .difference(updated.toUtc())
                .inMinutes
                .toString() +
            ' min';

    return Container(
      width: 295,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(.97),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: const Color(0xFFDDE6F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x24101828),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _DriverAvatar(
                photoUrl: driver['map_photo_url']?.toString(),
                fallbackPhotoUrl: driver['map_photo_original_url']?.toString(),
                color: _driverStatusColor(status),
                size: 44,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _value('full_name', fallback: 'Conductor'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: adminDark,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: _driverStatusColor(status),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _driverStatusLabel(status),
                          style: const TextStyle(
                            color: adminMuted,
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onClose,
                icon: const Icon(Icons.close_rounded, size: 17),
                tooltip: 'Cerrar',
              ),
            ],
          ),
          const Divider(height: 18),
          _DriverInfoLine(icon: Icons.phone_outlined, text: _value('phone')),
          const SizedBox(height: 6),
          _DriverInfoLine(
            icon: Icons.mail_outline_rounded,
            text: _value('email'),
          ),
          const SizedBox(height: 6),
          _DriverInfoLine(
            icon: Icons.directions_car_outlined,
            text: _value('vehicle_summary', fallback: 'Vehículo sin detalle'),
          ),
          const SizedBox(height: 6),
          _DriverInfoLine(
            icon: Icons.star_outline_rounded,
            text: 'Calificación ' +
                _value('rating', fallback: '—') +
                ' · ' +
                _value('completed_trips', fallback: '0') +
                ' viajes',
          ),
          const SizedBox(height: 6),
          _DriverInfoLine(icon: Icons.my_location_rounded, text: updatedLabel),
        ],
      ),
    );
  }
}

class _DriverInfoLine extends StatelessWidget {
  final IconData icon;
  final String text;

  const _DriverInfoLine({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 15, color: adminMuted),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: adminMuted,
              fontSize: 9,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _FocusedTripLegend extends StatelessWidget {
  const _FocusedTripLegend();

  @override
  Widget build(BuildContext context) {
    final rows = <(String, Color)>[
      ('A · Origen', const Color(0xFF12B76A)),
      ('B · Destino', const Color(0xFFE5484D)),
      ('Conductor', const Color(0xFFF79009)),
      ('Pasajero', const Color(0xFF7A2CF3)),
      ('Recorrido', adminBlue),
    ];

    return Container(
      width: 160,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(.95),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: const Color(0xFFE4EAF2)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A101828),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Viaje seleccionado',
            style: TextStyle(
              color: adminDark,
              fontSize: 9,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: row.$2,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    row.$1,
                    style: const TextStyle(
                      color: adminMuted,
                      fontSize: 8,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _MapStatusLegend extends StatelessWidget {
  final int available;
  final int noSignal;
  final int inTrip;
  final int offline;

  const _MapStatusLegend({
    required this.available,
    required this.noSignal,
    required this.inTrip,
    required this.offline,
  });

  @override
  Widget build(BuildContext context) {
    final rows = [
      ('Disponibles', available, const Color(0xFF12B76A)),
      ('En línea, sin señal', noSignal, const Color(0xFF246BFD)),
      ('En viaje', inTrip, const Color(0xFFF79009)),
      ('Desconectados', offline, const Color(0xFFE5484D)),
    ];

    return Container(
      width: 190,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(.95),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: const Color(0xFFE4EAF2)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A101828),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Conductores',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w900,
              color: adminDark,
            ),
          ),
          const SizedBox(height: 7),
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: row.$3,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      row.$1,
                      style: const TextStyle(color: adminMuted, fontSize: 8),
                    ),
                  ),
                  Text(
                    row.$2.toString(),
                    style: const TextStyle(
                      color: adminDark,
                      fontSize: 8,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// Avatar de conductor para listas y fichas: foto de perfil con fondo del color de su
// estado. Sin foto (o si la imagen falla) muestra un icono de persona, nunca un auto.
class _DriverAvatar extends StatelessWidget {
  final String? photoUrl;
  final String? fallbackPhotoUrl;
  final Color color;
  final double size;

  const _DriverAvatar({
    required this.photoUrl,
    required this.color,
    required this.size,
    this.fallbackPhotoUrl,
  });

  @override
  Widget build(BuildContext context) {
    final url = photoUrl?.trim() ?? '';
    final radius = BorderRadius.circular(size * .3);
    Widget placeholder() => Container(
          alignment: Alignment.center,
          color: color.withOpacity(.12),
          child: Icon(Icons.person_rounded, size: size * .5, color: color),
        );

    return SizedBox(
      width: size,
      height: size,
      child: ClipRRect(
        borderRadius: radius,
        child: url.isEmpty
            ? placeholder()
            : _ResilientNetworkImage(
                url: url,
                fallbackUrl: fallbackPhotoUrl,
                size: size,
                placeholder: placeholder(),
              ),
      ),
    );
  }
}

// Conductor en el mapa: muestra su foto de perfil dentro de un anillo del color de
// su estado. Sin foto (o si la imagen falla) usa un icono de persona, nunca un auto.
class _DriverPhotoDot extends StatelessWidget {
  final String? photoUrl;
  final String? fallbackPhotoUrl;
  final Color color;

  const _DriverPhotoDot({
    required this.photoUrl,
    required this.color,
    this.fallbackPhotoUrl,
  });

  @override
  Widget build(BuildContext context) {
    final url = photoUrl?.trim() ?? '';
    final fallback = _MapDot(icon: Icons.person_rounded, color: color);
    if (url.isEmpty) return fallback;

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: ClipOval(
        child: _ResilientNetworkImage(
          url: url,
          fallbackUrl: fallbackPhotoUrl,
          size: null,
          placeholder: fallback,
        ),
      ),
    );
  }
}

class _DriverMapPhotoUrls {
  final String thumb;
  final String original;
  final DateTime expiresAt;

  const _DriverMapPhotoUrls({
    required this.thumb,
    required this.original,
    required this.expiresAt,
  });
}

// Imagen de red con respaldo: si la miniatura falla, prueba el original y solo
// después muestra el placeholder.
class _ResilientNetworkImage extends StatelessWidget {
  final String url;
  final String? fallbackUrl;
  final double? size;
  final Widget placeholder;

  const _ResilientNetworkImage({
    required this.url,
    required this.fallbackUrl,
    required this.size,
    required this.placeholder,
  });

  @override
  Widget build(BuildContext context) {
    final fallback = fallbackUrl?.trim() ?? '';
    return Image.network(
      url,
      fit: BoxFit.cover,
      width: size ?? double.infinity,
      height: size ?? double.infinity,
      gaplessPlayback: true,
      errorBuilder: (_, __, ___) {
        if (fallback.isEmpty || fallback == url) return placeholder;
        return Image.network(
          fallback,
          fit: BoxFit.cover,
          width: size ?? double.infinity,
          height: size ?? double.infinity,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => placeholder,
        );
      },
    );
  }
}

class _MapDot extends StatelessWidget {
  final IconData icon;
  final Color color;

  const _MapDot({required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Icon(icon, color: Colors.white, size: 20),
    );
  }
}

String _driverLiveStatus(
  Map<String, dynamic> driver,
  List<Map<String, dynamic>> trips,
) {
  final online = (driver['online_status'] ?? driver['status'] ?? 'offline')
      .toString()
      .toLowerCase();
  final signal = (driver['signal_status'] ??
          driver['location_status'] ??
          driver['gps_status'] ??
          '')
      .toString()
      .toLowerCase();

  final driverId =
      (driver['user_id'] ?? driver['driver_id'] ?? driver['id'] ?? '')
          .toString();
  final driverName =
      (driver['name'] ?? driver['full_name'] ?? driver['driver_name'] ?? '')
          .toString()
          .trim()
          .toLowerCase();

  final inTrip = trips.any((trip) {
    final tripDriverId =
        (trip['driver_id'] ?? trip['driver_user_id'] ?? '').toString();
    final tripDriverName =
        (trip['driver_name'] ?? '').toString().trim().toLowerCase();
    return (driverId.isNotEmpty && tripDriverId == driverId) ||
        (driverName.isNotEmpty && tripDriverName == driverName);
  });

  if (inTrip || online.contains('trip') || online.contains('busy')) {
    return 'trip';
  }

  final connected =
      online == 'online' || online == 'available' || online == 'connected';
  if (!connected) return 'offline';

  final latitude = _toDouble(driver['latitude']);
  final longitude = _toDouble(driver['longitude']);
  final locationUpdatedAt = DateTime.tryParse(
    driver['location_updated_at']?.toString() ?? '',
  );
  // La app manda un latido de ubicación cada pocos segundos mientras el conductor
  // está en línea, aunque esté parado. Si no llega ninguno en 2 minutos (app
  // cerrada, GPS apagado o sin conexión), es «Sin señal» y se conserva la última
  // posición conocida.
  final locationStale = locationUpdatedAt == null ||
      DateTime.now().toUtc().difference(locationUpdatedAt.toUtc()) >
          const Duration(minutes: 2);

  final noSignal = latitude == null ||
      longitude == null ||
      locationStale ||
      signal.contains('no_signal') ||
      signal.contains('no signal') ||
      signal.contains('lost') ||
      signal.contains('stale') ||
      signal.contains('offline');
  if (noSignal) return 'signal';

  return 'available';
}

Color _driverStatusColor(String status) {
  switch (status) {
    case 'trip':
      return const Color(0xFFF79009);
    case 'signal':
      return const Color(0xFF246BFD);
    case 'offline':
      return const Color(0xFFE5484D);
    default:
      return const Color(0xFF12B76A);
  }
}

String _driverStatusLabel(String status) {
  switch (status) {
    case 'trip':
      return 'En viaje';
    case 'signal':
      return 'Sin señal';
    case 'offline':
      return 'Desconectado';
    default:
      return 'Disponible';
  }
}

class _Records extends StatefulWidget {
  final String title;
  final String subtitle;
  final String empty;
  final List<Map<String, dynamic>> rows;
  final Widget Function(Map<String, dynamic>) item;
  final bool showQaFilter;
  final Widget? serverFilters;
  final Widget? pageHeader;
  final Widget? listHeader;

  /// Exportación del botón «Exportar». Si es null, el botón avisa que aún no
  /// está disponible en esa lista.
  final Future<void> Function()? onExport;

  /// Si se indica, la lista se pide al servidor de a 50 (los más recientes
  /// primero) y la búsqueda también se hace en el servidor.
  final Future<List<Map<String, dynamic>>> Function(int offset, String search)?
      pageLoader;

  /// Total exacto en el servidor para la búsqueda actual.
  final Future<int> Function(String search)? countLoader;

  /// Si es `false`, la búsqueda filtra solo lo ya cargado (el servidor no
  /// tiene búsqueda para esa lista).
  final bool searchOnServer;

  const _Records({
    required this.title,
    required this.subtitle,
    required this.empty,
    required this.rows,
    required this.item,
    this.showQaFilter = false,
    this.serverFilters,
    this.pageHeader,
    this.listHeader,
    this.onExport,
    this.pageLoader,
    this.countLoader,
    this.searchOnServer = true,
  });

  @override
  State<_Records> createState() => _RecordsState();
}

class _RecordsState extends State<_Records> {
  // Se muestran de a 50 tarjetas; al bajar se agregan otras 50.
  static const int _pageSize = 50;
  final search = TextEditingController();
  String query = '';
  String? status;
  String qaFilter = 'all';
  int _shown = _pageSize;

  // Modo servidor: filas traídas hasta ahora, total y estado de carga.
  final List<Map<String, dynamic>> _serverRows = [];
  int? _serverTotal;
  bool _serverLoading = false;
  bool _serverHasMore = true;
  Object? _serverError;
  Timer? _searchDebounce;
  int _serverGeneration = 0;

  bool get _serverMode => widget.pageLoader != null;

  @override
  void initState() {
    super.initState();
    if (_serverMode) _reloadServer();
  }

  void _resetPaging() => _shown = _pageSize;

  Future<void> _reloadServer() async {
    final generation = ++_serverGeneration;
    setState(() {
      _serverRows.clear();
      _serverTotal = null;
      _serverHasMore = true;
      _serverError = null;
    });
    final countLoader = widget.countLoader;
    if (countLoader != null) {
      countLoader(query).then((total) {
        if (mounted && generation == _serverGeneration) {
          setState(() => _serverTotal = total);
        }
      }).catchError((_) {});
    }
    await _loadNextServerPage(generation);
  }

  Future<void> _loadNextServerPage([int? generation]) async {
    final gen = generation ?? _serverGeneration;
    if (_serverLoading || !_serverHasMore) return;
    setState(() => _serverLoading = true);
    try {
      final rows = await widget.pageLoader!(_serverRows.length, query);
      if (!mounted || gen != _serverGeneration) return;
      setState(() {
        _serverRows.addAll(rows);
        _serverHasMore = rows.length >= _pageSize;
      });
    } catch (error) {
      if (mounted && gen == _serverGeneration) {
        setState(() => _serverError = error);
      }
    } finally {
      if (mounted) setState(() => _serverLoading = false);
    }
  }

  void _onSearchChanged(String value) {
    query = value;
    if (!_serverMode || !widget.searchOnServer) {
      setState(_resetPaging);
      return;
    }
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 450), _reloadServer);
  }

  bool _onScroll(ScrollNotification notification, int total) {
    if (notification.metrics.extentAfter >= 700) return false;
    if (_serverMode) {
      if (_serverHasMore && !_serverLoading && _serverError == null) {
        _loadNextServerPage();
      }
    } else if (_shown < total) {
      setState(() => _shown = (_shown + _pageSize).clamp(0, total));
    }
    return false;
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sourceRows = _serverMode ? _serverRows : widget.rows;
    final statuses = sourceRows
        .map((row) => row['status']?.toString())
        .whereType<String>()
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    final visible = sourceRows.where((row) {
      final matchesText = (_serverMode && widget.searchOnServer) ||
          query.isEmpty ||
          row.values
              .map((value) => value?.toString().toLowerCase() ?? '')
              .join(' ')
              .contains(query.toLowerCase());
      final matchesStatus =
          status == null || row['status']?.toString() == status;
      final isQa = row['is_qa'] == true;
      final matchesQa = !widget.showQaFilter ||
          qaFilter == 'all' ||
          (qaFilter == 'qa' && isQa) ||
          (qaFilter == 'real' && !isQa);
      return matchesText && matchesStatus && matchesQa;
    }).toList();

    final qaCount = sourceRows.where((row) => row['is_qa'] == true).length;
    final realCount = sourceRows.length - qaCount;
    final shown = _serverMode
        ? visible.length
        : (visible.length < _shown ? visible.length : _shown);
    final totalLabel = _serverMode
        ? (_serverTotal?.toString() ?? '…')
        : '${widget.rows.length}';

    return NotificationListener<ScrollNotification>(
      onNotification: (n) => _onScroll(n, visible.length),
      child: ListView(
      padding: const EdgeInsets.all(22),
      children: [
        widget.pageHeader ?? _Header(title: widget.title, subtitle: widget.subtitle),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE7ECF3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Fila 1: periodo, búsqueda y Exportar al extremo derecho, como en el diseño.
              AdminBar(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (widget.serverFilters != null) widget.serverFilters!,
                        SizedBox(
                          width: MediaQuery.sizeOf(context).width < 600 ? double.infinity : 240,
                          height: 40,
                          child: TextField(
                            controller: search,
                            onChanged: _onSearchChanged,
                            decoration: const InputDecoration(
                              isDense: true,
                              prefixIcon: Icon(Icons.search_rounded, size: 18),
                              hintText: 'Buscar',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: widget.onExport != null
                        ? () => widget.onExport!()
                        : () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'La exportación todavía no está disponible en esta pantalla.',
                                ),
                              ),
                            );
                          },
                    icon: const Icon(Icons.download_rounded, size: 17),
                    label: const Text('Exportar'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Fila 2: estado, QA y categorías.
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  AdminPillChoice(
                    label: 'Todos ($totalLabel)',
                    selected: status == null,
                    showCheck: true,
                    onSelected: (_) => setState(() {
                      status = null;
                      _resetPaging();
                    }),
                  ),
                  if (!_serverMode)
                  for (final value in statuses.take(5))
                    AdminPillChoice(
                      label: friendlyStatus(value),
                      selected: status == value,
                      dotColor: adminStatusColor(value),
                      onSelected: (_) => setState(() {
                        status = value;
                        _resetPaging();
                      }),
                    ),
                  if (widget.showQaFilter && !_serverMode) ...[
                    const SizedBox(width: 4),
                    AdminPillChoice(
                      label: 'Reales ($realCount)',
                      selected: qaFilter == 'real',
                      onSelected: (_) => setState(() {
                        qaFilter = 'real';
                        _resetPaging();
                      }),
                    ),
                    AdminPillChoice(
                      label: 'Pruebas ($qaCount)',
                      selected: qaFilter == 'qa',
                      onSelected: (_) => setState(() {
                        qaFilter = 'qa';
                        _resetPaging();
                      }),
                    ),
                    if (qaFilter != 'all')
                      TextButton(
                        onPressed: () => setState(() {
                          qaFilter = 'all';
                          _resetPaging();
                        }),
                        child: const Text('Quitar filtro de pruebas'),
                      ),
                  ],
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (widget.listHeader != null) widget.listHeader!,
        if (visible.isEmpty && _serverMode && _serverLoading)
          const Padding(
            padding: EdgeInsets.all(28),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (visible.isEmpty)
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE7ECF3)),
            ),
            child: Text(
              query.isNotEmpty || status != null
                  ? 'No hay resultados para los filtros seleccionados.'
                  : widget.empty,
              style: const TextStyle(color: adminMuted),
            ),
          )
        else ...[
          ...visible.take(shown).map(widget.item),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Column(
              children: [
                Text(
                  _serverMode
                      ? 'Mostrando $shown de $totalLabel'
                      : 'Mostrando $shown de ${visible.length}',
                  style: const TextStyle(
                    color: adminMuted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (_serverMode && _serverLoading)
                  const Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.4),
                    ),
                  )
                else if (_serverMode && _serverError != null)
                  TextButton(
                    onPressed: () {
                      setState(() => _serverError = null);
                      _loadNextServerPage();
                    },
                    child: const Text('No se pudo cargar. Reintentar'),
                  )
                else if (_serverMode && _serverHasMore)
                  TextButton(
                    onPressed: _loadNextServerPage,
                    child: const Text('Ver 50 más'),
                  )
                else if (!_serverMode && shown < visible.length)
                  TextButton(
                    onPressed: () => setState(() => _shown += _pageSize),
                    child: const Text('Ver 50 más'),
                  ),
              ],
            ),
          ),
        ],
      ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String text;
  const _Chip(this.text);

  @override
  Widget build(BuildContext context) {
    final value = text.toLowerCase();
    final positive =
        value == 'approved' || value == 'online' || value == 'active';
    final warning = value == 'pending';
    final bg = positive
        ? const Color(0xFFE8F8EF)
        : warning
            ? const Color(0xFFFFF3E7)
            : const Color(0xFFF2F4F7);
    final fg = positive
        ? const Color(0xFF14804A)
        : warning
            ? const Color(0xFFC76B16)
            : const Color(0xFF475467);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        friendlyStatus(text),
        style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Line(this.icon, this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Row(
        children: [
          Icon(icon, size: 17, color: adminMuted),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: adminMuted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(22),
      children: const [
        _Header(
          title: 'Cargando operación',
          subtitle: 'Sincronizando datos administrativos con Express.',
        ),
        SizedBox(height: 18),
        LinearProgressIndicator(),
      ],
    );
  }
}

class _ErrorView extends StatelessWidget {
  final Object? error;
  final VoidCallback onRetry;

  const _ErrorView({required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline_rounded, size: 48),
                const SizedBox(height: 12),
                const Text(
                  'No se pudo cargar esta sección',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  friendlyError(error),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: adminMuted,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Reintentar'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Unauthorized extends StatelessWidget {
  final VoidCallback onExit;
  const _Unauthorized({required this.onExit});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: adminBg,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.lock_outline_rounded, size: 52),
                  const SizedBox(height: 12),
                  const Text(
                    'Acceso de administrador',
                    style: TextStyle(fontSize: 23, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Esta cuenta no está autorizada para administrar Express.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: onExit,
                    icon: const Icon(Icons.logout_rounded),
                    label: const Text('Cerrar sesión'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Map<String, dynamic> _map(Object? value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  return const {};
}

List<Map<String, dynamic>> _list(Object? value) {
  if (value is! List) return const [];
  return value
      .whereType<Map>()
      .map((row) => Map<String, dynamic>.from(row))
      .toList();
}

double? _toDouble(Object? value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '');
}

LatLng _center(
  List<Map<String, dynamic>> drivers,
  List<Map<String, dynamic>> trips,
  List<Map<String, dynamic>> deliveries,
  List<Map<String, dynamic>> emergencies,
) {
  for (final row in emergencies) {
    final lat = _toDouble(row['latitude']);
    final lng = _toDouble(row['longitude']);
    if (lat != null && lng != null) return LatLng(lat, lng);
  }
  for (final row in drivers) {
    final lat = _toDouble(row['latitude']);
    final lng = _toDouble(row['longitude']);
    if (lat != null && lng != null) return LatLng(lat, lng);
  }
  for (final row in trips) {
    final lat = _toDouble(row['pickup_latitude']);
    final lng = _toDouble(row['pickup_longitude']);
    if (lat != null && lng != null) return LatLng(lat, lng);
  }
  for (final row in deliveries) {
    final lat = _toDouble(row['pickup_latitude']);
    final lng = _toDouble(row['pickup_longitude']);
    if (lat != null && lng != null) return LatLng(lat, lng);
  }
  return const LatLng(-20.2208, -70.1431);
}

String _formatDate(Object? raw) {
  final value = zoneParse(raw);
  if (value == null) return '—';
  final day = value.day.toString().padLeft(2, '0');
  final month = value.month.toString().padLeft(2, '0');
  final hour = value.hour.toString().padLeft(2, '0');
  final minute = value.minute.toString().padLeft(2, '0');
  return day +
      '/' +
      month +
      '/' +
      value.year.toString() +
      ' · ' +
      hour +
      ':' +
      minute;
}

/// Viajes en espera: el conductor ya aceptó, pero todavía está terminando otro
/// viaje. No son viajes activos todavía; se muestran aparte y sin acciones.
class _LiveQueuedSection extends StatelessWidget {
  final List<Map<String, dynamic>> queuedTrips;
  final String title;
  final String? emptyText;

  const _LiveQueuedSection({
    required this.queuedTrips,
    this.title = 'En espera de conductor',
    this.emptyText,
  });

  String _waiting(Object? raw) {
    final at = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
    if (at == null) return '';
    final minutes = DateTime.now().difference(at).inMinutes;
    return minutes <= 0 ? 'hace menos de 1 min' : 'hace $minutes min';
  }

  String _name(Object? raw, String fallback) {
    final text = raw?.toString().trim() ?? '';
    return text.isEmpty ? fallback : text;
  }

  @override
  Widget build(BuildContext context) {
    if (queuedTrips.isEmpty) {
      final text = emptyText;
      if (text == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 2),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            text,
            style: const TextStyle(fontSize: 10, color: adminMuted),
          ),
        ),
      );
    }
    return Container(
      key: const ValueKey('live-queued-section'),
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFAEB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFEDF89)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.hourglass_top_rounded,
                  size: 16, color: Color(0xFFB54708)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '$title (${queuedTrips.length})',
                  style: const TextStyle(
                    color: Color(0xFF93370D),
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          for (final trip in queuedTrips) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFEDF89)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _name(trip['passenger_name'], 'Pasajero') +
                        ' · conductor ' +
                        _name(trip['driver_name'], 'sin nombre'),
                    style: const TextStyle(
                        fontSize: 11, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Termina el viaje de ' +
                        _name(trip['current_passenger_name'], 'otro pasajero') +
                        ' · aceptado ' +
                        _waiting(trip['queued_at']),
                    style: const TextStyle(
                        fontSize: 10, color: Color(0xFF667085)),
                  ),
                  if ((trip['pickup_address'] ?? '').toString().isNotEmpty)
                    Text(
                      'Recogida: ' + trip['pickup_address'].toString(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 10, color: Color(0xFF667085)),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
