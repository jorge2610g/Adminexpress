import 'package:flutter/material.dart';

import 'admin_module_ui.dart' show AdminDialogHeader, AdminTabsScope, adminTitlePadding;

import 'admin_people_board.dart' show CountTabs;
import 'core/admin_friendly_error.dart';
import 'core/admin_ui.dart';
import 'core/supabase_client.dart';
import 'core/admin_controls.dart';

/// Nombre y explicación de cada función que se enciende por ciudad o para Prueba.
/// Cada una se muestra en el módulo al que pertenece.
const adminRuleTexts = <String, (String, String)>{
  'auto_trip_messages_enabled': ('Mensajes automáticos del viaje',
      'Avisos que el sistema escribe solo en el chat: «tu conductor va en camino», «llegó».'),
  'zego_calls_enabled': ('Llamada gratis por internet', 'Aparece en la ventana Llamar, en viajes y envíos.'),
  'stream_calls_enabled': ('Llamadas con Stream',
      'Stream es el servicio principal; ZEGO entra solo si Stream se cae. En Producción, enciéndelo cuando la app nueva sea obligatoria.'),
  'call_normal_enabled': ('Llamada normal',
      'Abre el teléfono con el número de la otra persona. Apagada, el número no se entrega.'),
  'call_whatsapp_enabled': ('Mensaje por WhatsApp',
      'Aparece en la ventana Llamar. Si las tres están apagadas, el botón Llamar desaparece.'),
  'extra_moto_trips_enabled': ('Varios mototaxis a la vez',
      'Un pasajero con un viaje activo puede pedir otro en moto, pagando con QR.'),
  'scheduled_fixed_price_enabled': ('Programados con precio fijo',
      'El viaje sale solo al conductor más cercano unos minutos antes. Apagado, va con ofertas.'),
  'far_driver_warning_enabled': ('Aviso de conductor lejos',
      'Avisa al pasajero y al conductor cuando están a 3 km o más. Si el pasajero acepta esperar, o el conductor toma un viaje de precio fijo así de lejos, y luego cancela, su cuenta se suspende 1 día; a la tercera vez, hasta que la revises.'),
  'driver_floating_offer_enabled': ('Tarjeta flotante de ofertas',
      'La oferta aparece sobre otras apps y con la pantalla bloqueada.'),
  'driver_in_app_navigation_enabled': ('Navegación dentro de la app',
      'Botón «Navegar» con voz y ruta. Apagado, solo queda Waze.'),
  'driver_zone_policy_enabled': ('Reglas de zona del conductor',
      'Aplica las reglas de su zona, como no quedar en línea fuera de la cobertura.'),
  'driver_phone_test_enabled': ('Probar mi teléfono',
      'Botón para que el conductor compruebe que le llega y le suena un aviso.'),
  'doc_review_shadow_enabled': ('Leer carnés y licencias',
      'El sistema lee la foto que sube el conductor y anota si algo no coincide.'),
  'doc_review_enforce_enabled': ('Frenar carnés repetidos',
      'Si el número ya está en otra cuenta, no puede conectarse hasta que lo resuelvas. Necesita «Leer carnés y licencias».'),
  'driver_photo_quality_enabled': ('Revisar la foto de perfil del conductor',
      'Rechaza la foto con gorra, lentes, audífonos u objetos, o mal sacada. Da 5 intentos cada 10 minutos.'),
  'whatsapp_verification_enabled': ('WhatsApp en cuentas nuevas',
      'Quien se registra confirma su número con un código por WhatsApp.'),
  'whatsapp_verification_critical_enabled': ('WhatsApp a todas las cuentas',
      'También se lo pide a quienes ya estaban registrados.'),
  'passenger_identity_verification_enabled': ('Selfie al pedir viaje',
      'En el primer viaje comprueba que es una persona real. Nunca lo bloquea.'),
  'passenger_available_coupons_enabled': ('Lista de cupones disponibles', 'El pasajero ve los cupones que puede usar.'),
  'coupon_sequential_dispatch_enabled': ('Ofrecer a un conductor a la vez',
      'El viaje con cupón se ofrece de uno en uno, no a todos.'),
  'coupons_window_enforced': ('Respetar el horario del cupón', 'Apagado, el cupón sirve a cualquier hora.'),
  'gift_coupons_bulk_enabled': ('Cupones de regalo en tanda', 'Permite generar muchos códigos para imprimir o repartir.'),
  'wallet_balance_check_enabled': ('Exigir saldo suficiente', 'No deja pedir con billetera si no alcanza.'),
  'mixed_wallet_payment_enabled': ('Pago mixto', 'Paga una parte con billetera y el resto en efectivo o QR.'),
  'wallet_fixed_price_enabled': ('Billetera con precio fijo', 'Los viajes con billetera no pasan por ofertas.'),
  'driver_withdrawals_enabled': ('Retiro de saldo del conductor',
      'El conductor puede pedir su dinero. Mínimos y comisión están en Retiros.'),
  'driver_zone_extras_enabled': ('Adicionales por zona y hora',
      'Express paga al conductor un extra por barrio. Se configura en Servicios y precios.'),
  'driver_work_modes_enabled': ('El conductor elige cómo trabaja',
      'Con plan elige y no paga comisión. Sin plan: recibe todos los viajes, con comisión por viaje. Se configura en Servicios y precios.'),
  'ride_request_modes_enabled': ('Más formas de pedir un viaje',
      'El pasajero puede pedir sin destino, dejar que el conductor proponga la tarifa u ofrecer menos que lo sugerido.'),
  'rain_surcharge_enabled': ('Cobrar adicional por lluvia',
      'Suma al precio cuando está lloviendo. Es todo para el conductor.'),
  'marketplace_auto_refund_enabled': ('Devolución automática del local',
      'Si el local cancela un pedido pagado con Mercado Pago, el dinero vuelve solo al cliente.'),
  'marketplace_courier_live_map_enabled': ('Mapa en vivo del repartidor', 'El local ve por dónde va su pedido.'),
  'marketplace_pickup_release_enabled': ('El local puede cambiar el pago',
      'De transferencia a efectivo, o al revés, antes del retiro.'),
  'service_arrival_radius_enabled': ('Recoger y entregar solo cerca',
      'El repartidor debe estar a menos de 200 m. Vale para restaurante, súper y envíos.'),
  'driver_tutorials_required_enabled': ('Videos obligatorios',
      'Quien nunca completó un servicio debe verlos para poder conectarse.'),
  'rain_simulation_iquique_enabled': ('Lluvia simulada en Iquique',
      'Para ver el aviso y el cobro sin esperar a que llueva. Necesita «Cobrar adicional por lluvia».'),
  'simulated_drivers_move_enabled': ('Conductores de demostración en movimiento', 'Se mueven solos en el mapa.'),
  'driver_vector_map_test_enabled': ('Mapa del conductor de prueba (web)', 'Muestra cuánto tarda en cargar.'),
  'luxand_face_pilot_enabled': ('Botón «Probar verificación facial»', 'Compara selfie y carné. Solo mide, no decide nada.'),
  // Se eligen con una lista, no con un interruptor; aquí solo su nombre para el registro.
  'auto_approval_shadow_enabled': ('Aprobación automática (anotar)', ''),
  'auto_approval_real_enabled': ('Aprobación automática', ''),
  'didit_id_reader_enabled': ('Usar Didit en emergencias con el carné', ''),
  'socure_docv_enabled': ('Verificar identidad con Socure (Chile)', ''),
  'passenger_service_bar_enabled': ('Inicio con barra de servicios', ''),
};

String adminRuleTitle(String key) => adminRuleTexts[key]?.$1 ?? key;

typedef AdminRulesLoader = Future<Map<String, dynamic>> Function();
typedef AdminRulesSaver = Future<void> Function(String key, String environment, String? zoneId, bool enabled);

/// Reglas vigentes: gana la ciudad, luego el país, luego «todas». Sin regla, apagado.
/// Es el mismo orden que usa el servidor.
class AdminRulesController extends ChangeNotifier {
  AdminRulesController({AdminRulesLoader? loader, AdminRulesSaver? saver})
      : _loader = loader ?? _remote,
        _saver = saver ?? _save;

  final AdminRulesLoader _loader;
  final AdminRulesSaver _saver;

  List<Map<String, dynamic>> _rules = const [];
  List<Map<String, dynamic>> zones = const [];
  List<Map<String, dynamic>> log = const [];
  bool loaded = false;
  bool busy = false;
  Object? error;
  bool _closed = false;

  static Future<Map<String, dynamic>> _remote() async =>
      Map<String, dynamic>.from(await supabase.rpc('admin_feature_switch_scopes_v1') as Map);

  static Future<void> _save(String key, String environment, String? zoneId, bool enabled) =>
      supabase.rpc('admin_feature_switch_scope_set_v1', params: {
        'p_key': key,
        'p_environment': environment,
        'p_country_code': null,
        'p_zone_id': zoneId,
        'p_enabled': enabled,
      });

  static List<Map<String, dynamic>> _list(dynamic v) =>
      ((v as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }

  void _tell() {
    if (!_closed) notifyListeners();
  }

  Future<void> load() async {
    error = null;
    try {
      final data = await _loader();
      _rules = _list(data['rules']);
      zones = _list(data['zones']);
      log = _list(data['log']);
      loaded = true;
    } catch (e) {
      error = e;
    }
    _tell();
  }

  Map<String, dynamic>? _rule(String key, String environment, String? zoneId) {
    String? country;
    for (final z in zones) {
      if (z['id']?.toString() == zoneId) country = z['country_code']?.toString();
    }
    Map<String, dynamic>? byCountry, base;
    for (final r in _rules) {
      if (r['switch_key'] != key || r['environment'] != environment) continue;
      if (r['zone_id'] != null) {
        if (zoneId != null && r['zone_id'].toString() == zoneId) return r;
      } else if (r['country_code'] != null) {
        if (r['country_code'] == country) byCountry = r;
      } else {
        base = r;
      }
    }
    return byCountry ?? base;
  }

  bool enabled(String key, String environment, String? zoneId) =>
      _rule(key, environment, zoneId)?['enabled'] == true;

  /// Producción cambia solo la ciudad elegida. Prueba cambia todas las cuentas de
  /// Prueba, salvo que esa ciudad o su país ya tengan una regla propia.
  String? target(String key, String environment, String? zoneId) {
    if (environment != 'preview') return zoneId;
    final r = _rule(key, environment, zoneId);
    return r != null && (r['zone_id'] != null || r['country_code'] != null) ? zoneId : null;
  }

  Future<void> set(String environment, String? zoneId, Map<String, bool> values) async {
    if (busy) return;
    // Sin ciudad, en Producción se cambiaría a la vez en todas.
    if (environment != 'preview' && zoneId == null) throw 'Elige una ciudad.';
    busy = true;
    _tell();
    try {
      for (final e in values.entries) {
        if (enabled(e.key, environment, zoneId) == e.value) continue;
        await _saver(e.key, environment, target(e.key, environment, zoneId), e.value);
      }
    } finally {
      busy = false;
      await load();
    }
  }
}

/// Tarjeta blanca con título, como el resto del panel.
class AdminRuleCard extends StatelessWidget {
  const AdminRuleCard({super.key, required this.title, this.subtitle = '', this.trailing, required this.children});

  final String title;
  final String subtitle;
  final Widget? trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 700 ? 13 : 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(MediaQuery.sizeOf(context).width < 700 ? 16 : 18),
          border: Border.all(color: const Color(0xFFDDE6F0)),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (title.isNotEmpty || trailing != null) Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Text(title,
                    style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: adminUiInk)),
              ),
              if (trailing != null) trailing!,
            ]),
            if (subtitle.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(subtitle, style: const TextStyle(fontSize: 12.5, color: adminUiMuted)),
              ),
            const SizedBox(height: 14),
            ...children,
          ]),
        ),
      );
}

/// Aviso corto de a quién afecta lo que se cambia.
class AdminRuleNote extends StatelessWidget {
  const AdminRuleNote(this.text, {super.key, this.icon = Icons.location_on_outlined});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(color: adminUiBlueSoft, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Icon(icon, size: 18, color: adminUiBlue),
          const SizedBox(width: 9),
          Expanded(
            child: Text(text,
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: adminUiInk)),
          ),
        ]),
      );
}

class AdminRuleSwitchRow extends StatelessWidget {
  const AdminRuleSwitchRow({
    super.key,
    required this.title,
    this.help = '',
    required this.value,
    required this.onChanged,
    this.onPlaces,
    this.showState = true,
  });

  final String title;
  final String help;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final VoidCallback? onPlaces;
  final bool showState;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: adminUiInk)),
              if (help.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(help, style: const TextStyle(fontSize: 12.5, height: 1.35, color: adminUiMuted)),
                ),
              if (showState)
                Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  AdminStatusPill(
                    label: value ? 'Encendido aquí' : 'Apagado aquí',
                    color: value ? const Color(0xFF14804A) : const Color(0xFF667085),
                  ),
                  if (onPlaces != null)
                    TextButton.icon(
                      onPressed: onPlaces,
                      icon: const Icon(Icons.location_on_outlined, size: 16),
                      label: const Text('Otras ciudades', style: TextStyle(fontSize: 12)),
                    ),
                ]),
            ]),
          ),
          const SizedBox(width: 10),
          Semantics(label: title, child: AdminSwitch(value: value, onChanged: onChanged)),
        ]),
      );
}

class AdminRuleGroup {
  const AdminRuleGroup(this.title, this.items, {this.subtitle = '', this.head});

  final String title;
  final String subtitle;

  /// Claves de [adminRuleTexts] o piezas propias del módulo.
  final List<Object> items;

  /// Controles que van primero en la misma tarjeta.
  final AdminRuleExtras? head;
}

typedef AdminRuleExtras = List<Widget> Function(
    BuildContext context, AdminRulesController rules, String environment);

/// Página de reglas de un módulo: interruptores de la ciudad y entorno elegidos.
class AdminRulesPage extends StatefulWidget {
  const AdminRulesPage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.channel,
    required this.zoneId,
    required this.canEdit,
    this.icon = Icons.tune_rounded,
    this.groups = const [],
    this.before,
    this.after,
    this.lead = const [],
    this.pickEnvironment = false,
    this.allowPreview = true,
    this.controller,
    this.embedded = false,
    this.showPlaceNote = true,
  });

  /// La maqueta no lleva la nota de «cambian solo…» en algunas pantallas.
  final bool showPlaceNote;

  /// Dentro de otra pantalla: sin título ni desplazamiento propio.
  final bool embedded;

  final String title;
  final String subtitle;
  final IconData icon;
  final String channel;

  /// Sin zona (módulos globales) se muestran todas las ciudades a la vez.
  final String? zoneId;
  final bool canEdit;
  final List<AdminRuleGroup> groups;
  final AdminRuleExtras? before;
  final AdminRuleExtras? after;

  /// Contenido de la pantalla que va antes de sus reglas.
  final List<Widget> lead;

  /// Para módulos sin filtro Producción/Prueba arriba.
  final bool pickEnvironment;
  final bool allowPreview;
  final AdminRulesController? controller;

  @override
  State<AdminRulesPage> createState() => _AdminRulesPageState();
}

class _AdminRulesPageState extends State<AdminRulesPage> {
  late final AdminRulesController rules = widget.controller ?? AdminRulesController();
  late String environment = widget.channel;

  @override
  void initState() {
    super.initState();
    rules.load();
  }

  @override
  void didUpdateWidget(covariant AdminRulesPage old) {
    super.didUpdateWidget(old);
    if (old.channel != widget.channel) environment = widget.channel;
  }

  @override
  void dispose() {
    if (widget.controller == null) rules.dispose();
    super.dispose();
  }

  String get _place {
    if (environment == 'preview') return 'las cuentas de Prueba';
    for (final z in rules.zones) {
      if (z['id']?.toString() == widget.zoneId) return '${z['name']} · Producción';
    }
    return 'Producción';
  }

  Future<void> _set(String key, String env, String? zoneId, bool value) async {
    try {
      await rules.set(env, zoneId, {key: value});
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('No se pudo guardar: ${friendlyError(e)}')));
    }
  }

  /// Todas las ciudades en Producción y, aparte, las cuentas de Prueba.
  List<Widget> _places(String key) => [
        for (final z in rules.zones)
          AdminRuleSwitchRow(
            title: '${z['name']} · Producción',
            help: rules.enabled(key, 'production', z['id'].toString()) ? 'Encendido' : 'Apagado',
            value: rules.enabled(key, 'production', z['id'].toString()),
            showState: false,
            onChanged: widget.canEdit && !rules.busy ? (v) => _set(key, 'production', z['id'].toString(), v) : null,
          ),
        if (widget.allowPreview)
          AdminRuleSwitchRow(
            title: 'Cuentas de Prueba',
            help: rules.enabled(key, 'preview', widget.zoneId) ? 'Encendido' : 'Apagado',
            value: rules.enabled(key, 'preview', widget.zoneId),
            showState: false,
            onChanged: widget.canEdit && !rules.busy ? (v) => _set(key, 'preview', widget.zoneId, v) : null,
          ),
      ];

  void _showPlaces(String key) => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          titlePadding: adminTitlePadding(context), title: AdminDialogHeader(child: Text(adminRuleTitle(key))),
          content: SizedBox(
            width: 420,
            child: ListenableBuilder(
              listenable: rules,
              builder: (_, __) => SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  ..._places(key),
                  const Text('Las apps lo notan en segundos.', style: TextStyle(fontSize: 12.5, color: adminUiMuted)),
                ]),
              ),
            ),
          ),
          actions: [FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Listo'))],
        ),
      );

  Widget _item(Object item) {
    if (item is Widget) return item;
    final key = item as String;
    final text = adminRuleTexts[key]!;
    if (widget.zoneId == null && environment != 'preview') {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(text.$1, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: adminUiInk)),
        Text(text.$2, style: const TextStyle(fontSize: 12.5, color: adminUiMuted)),
        ..._places(key),
      ]);
    }
    return AdminRuleSwitchRow(
      key: ValueKey('rule-$key'),
      title: text.$1,
      help: text.$2,
      value: rules.enabled(key, environment, widget.zoneId),
      onChanged: widget.canEdit && !rules.busy ? (v) => _set(key, environment, widget.zoneId, v) : null,
      onPlaces: () => _showPlaces(key),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: rules,
        builder: (context, _) {
          final all = widget.zoneId == null && environment != 'preview';
          final children = <Widget>[
              ...widget.lead,
              if (!widget.embedded && widget.title.isNotEmpty) Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(widget.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: adminUiInk)),
                  if (widget.subtitle.isNotEmpty)
                    Text(widget.subtitle, style: const TextStyle(fontSize: 13, color: adminUiMuted)),
                ]),
              ),
              if (widget.pickEnvironment && widget.allowPreview)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Wrap(spacing: 8, children: [
                    for (final e in const {'production': 'Producción', 'preview': 'Prueba'}.entries)
                      AdminPillChoice(
                        label: e.value,
                        selected: environment == e.key,
                        onSelected: (_) => setState(() => environment = e.key),
                      ),
                  ]),
                ),
              if (!rules.loaded && rules.error == null)
                const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()))
              else if (rules.error != null)
                AdminRuleCard(title: 'No se pudieron cargar las reglas', children: [
                  Text(friendlyError(rules.error)),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                        onPressed: rules.load, icon: const Icon(Icons.refresh_rounded), label: const Text('Reintentar')),
                  ),
                ])
              else ...[
                if (!all && widget.showPlaceNote) AdminRuleNote('Los interruptores cambian solo $_place.'),
                if (!widget.canEdit)
                  const AdminRuleNote('Solo el administrador central puede cambiarlos.', icon: Icons.lock_outline_rounded),
                ...?widget.before?.call(context, rules, environment),
                for (final g in widget.groups)
                  AdminRuleCard(title: g.title, subtitle: g.subtitle, children: [
                    ...?g.head?.call(context, rules, environment),
                    ...g.items.map(_item),
                  ]),
                ...?widget.after?.call(context, rules, environment),
              ],
          ];
          return widget.embedded
              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)
              : ListView(
                  padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 700 ? 12 : 22), children: children);
        },
      );
}

class AdminModuleTab {
  const AdminModuleTab(this.label, this.icon, this.builder, {this.count, this.header = false});

  final String label;
  final IconData icon;
  final WidgetBuilder builder;

  /// Lo que espera respuesta en esa pestaña.
  final int? count;

  /// Su página tiene cabecera y va encima de las pestañas.
  final bool header;
}

/// Pestañas de un módulo: la primera es su pantalla de siempre y luego sus reglas.
class AdminModuleTabs extends StatelessWidget {
  const AdminModuleTabs({super.key, required this.tabs, required this.selected, required this.onSelected, this.atTop = false});

  /// La barra es lo primero de la pantalla: lleva el margen de arriba de la página.
  final bool atTop;

  final List<AdminModuleTab> tabs;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final current = selected < tabs.length ? selected : 0;
    final page = KeyedSubtree(key: ValueKey('module-tab-$current'), child: tabs[current].builder(context));
    if (tabs.length == 1) return page;
    final narrow = MediaQuery.sizeOf(context).width < 700;
    final header = tabs[current].header;
    final bar = Padding(
      padding: EdgeInsets.fromLTRB(narrow ? 12 : 22, !header && atTop ? (narrow ? 12 : 20) : 6, narrow ? 12 : 22, 0),
      child: CountTabs(
        tabs: [for (final (i, t) in tabs.indexed) ('$i', t.label, t.count)],
        value: '$current',
        onChanged: (v) => onSelected(int.parse(v)),
      ),
    );
    if (header) return AdminTabsScope(bar: bar, child: page);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      bar,
      Expanded(child: AdminTabsScope(child: page)),
    ]);
  }
}
