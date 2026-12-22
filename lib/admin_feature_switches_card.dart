import 'package:flutter/material.dart';

import 'core/admin_friendly_error.dart';
import 'core/supabase_client.dart';

/// Interruptores de las funciones de la app, POR ALCANCE: cada uno se enciende
/// para Prueba o Producción y, dentro de Producción, puede limitarse a un país o a
/// una zona. Sin regla = apagado. Cada cambio queda en el registro.
class AdminFeatureSwitchesCard extends StatefulWidget {
  const AdminFeatureSwitchesCard({super.key});

  @override
  State<AdminFeatureSwitchesCard> createState() =>
      _AdminFeatureSwitchesCardState();
}

class _Sw {
  const _Sw(this.key, this.who, this.title, this.help);
  final String key;
  final String who;
  final String title;
  final String help;
}

const _groups = <String, List<_Sw>>{
  'Pasajero · inicio': [
    _Sw(
        'auto_trip_messages_enabled',
        'Pasajero y conductor',
        'Mensajes automáticos del viaje',
        'Mensajes del sistema durante el viaje.'),
  ],
  'Cupones': [
    _Sw(
        'passenger_available_coupons_enabled',
        'Pasajero',
        'Lista de cupones disponibles',
        'Muestra al pasajero los cupones que puede usar.'),
    _Sw(
        'coupon_sequential_dispatch_enabled',
        'Conductor',
        'Cupón: un conductor a la vez',
        'Los viajes con cupón se ofrecen a un conductor por vez.'),
    _Sw(
        'coupons_window_enforced',
        'Pasajero',
        'Respetar horario de los cupones',
        'Si lo apagas, los cupones funcionan a cualquier hora aunque tengan horario.'),
  ],
  'Verificación de WhatsApp': [
    _Sw(
        'whatsapp_verification_enabled',
        'Pasajero y conductor',
        'Verificar WhatsApp en cuentas nuevas',
        'Las cuentas creadas desde que lo enciendes deben confirmar su número con un código por WhatsApp. Las cuentas que ya existen siguen entrando igual.'),
    _Sw(
        'whatsapp_verification_critical_enabled',
        'Pasajero y conductor',
        'WhatsApp crítico (todas las cuentas)',
        'Exige a TODAS las cuentas, también las que ya existen, verificar su WhatsApp para seguir usando la app. Enciéndelo solo cuando el envío de códigos ya funcione.'),
  ],
  'Verificación facial (piloto)': [
    _Sw(
        'luxand_face_pilot_enabled',
        'Conductor y pasajero',
        'Piloto de verificación facial (Luxand)',
        'Muestra «Probar verificación facial»: compara la selfie con la foto del carnet y comprueba que sea una persona real. Es solo una medición: no reemplaza la revisión manual ni a Didit. Cada prueba gasta 2 llamadas del plan de Luxand (tope mensual en la tarjeta de abajo). Apagado, nada se envía.'),
  ],
  'Verificación del pasajero (carnet y selfie)': [
    _Sw(
        'passenger_identity_verification_enabled',
        'Pasajero',
        'Pedir selfie al pedir viaje',
        'En el primer viaje el pasajero se toma una selfie, sin carnet: se comprueba que es una persona real y queda como su foto de perfil. Después, una selfie al día que se compara con esa foto. También le permite cambiar su foto desde el Perfil. Si no coincide, se toma otra; al tercer intento esa foto pasa a ser la de perfil y puede pedir su viaje. Nada queda pendiente de revisión. Nunca bloquea por una falla del servicio. Las apps que no se han actualizado siguen pidiendo el carnet. Apagado, no se pide nada.'),
  ],
  'Tarifas · lluvia': [
    _Sw(
        'rain_surcharge_enabled',
        'Pasajero y conductor',
        'Cobrar adicional por lluvia (Trinidad)',
        'Cuando llueve cerca de Trinidad se suma Bs 0,50 por km (tope Bs 5) al precio del pasajero, también en viajes de precio fijo. Es para el conductor: Express no cobra comisión sobre ese adicional ni lo paga. El pasajero ve «Adicional por lluvia + Bs X» y el conductor lo ve en la oferta. Apagado, no se cobra nada.'),
  ],
  'Pruebas · lluvia': [
    _Sw(
        'rain_simulation_iquique_enabled',
        'Pasajero',
        'Lluvia simulada en Iquique',
        'Para probar: las cuentas a menos de 40 km de Iquique ven el aviso de lluvia y pagan el adicional como si lloviera (necesita también «Cobrar adicional por lluvia»). Enciéndelo solo en Prueba. Apague este interruptor al terminar la prueba.'),
  ],
  'Documentos de conductores (revisión)': [
    _Sw(
        'doc_review_shadow_enabled',
        'Conductor',
        'Leer carnets y licencias de conductores (modo sombra)',
        'Cuando un conductor sube su cédula o licencia, se lee la foto en segundo plano (Gemini, unos centavos por lectura) y el panel anota qué habría marcado. No afecta a nadie. Apagado, no se lee nada.'),
    _Sw(
        'didit_id_reader_enabled',
        'Conductor',
        'Leer el carnet con Didit',
        'El carnet del conductor lo lee Didit (unos \$0,20 por carnet, del crédito de Didit) en vez de Gemini. Si Didit falla, lee Gemini como siempre. La cara y la prueba de vida siguen con Luxand. Apagado, solo lee Gemini.'),
    _Sw(
        'doc_review_enforce_enabled',
        'Conductor',
        'Mandar duplicados a revisión',
        'Solo funciona con el modo sombra encendido. El conductor ve «Estamos revisando tus documentos»; si su número está repetido en otra cuenta no puede ponerse en línea hasta que alguien lo resuelva en «Documentos por revisar». Los demás motivos no bloquean. Antes de encenderlo, resuelve los casos pendientes del modo sombra.'),
  ],
  'Aprobación automática de conductores': [
    _Sw(
        'auto_approval_shadow_enabled',
        'Conductor',
        'Aprobación automática de conductores (modo sombra)',
        'El sistema decide si habría aprobado al conductor o lo mandaría a revisión manual, y lo anota en «Aprobación automática». Una persona sigue aprobando. Necesita encendido «Leer carnets y licencias de conductores». Apagado, no decide nada.'),
    _Sw(
        'auto_approval_real_enabled',
        'Conductor',
        'Aprobación automática de conductores (modo real)',
        'Solo funciona con el modo sombra encendido. Aprueba solo cuando el carné, la licencia y la foto de perfil coinciden en todo; si hay cualquier duda lo deja en revisión manual. Nunca rechaza.'),
  ],
  'Llamar (viaje y envío)': [
    _Sw(
        'zego_calls_enabled',
        'Pasajero y conductor',
        'Llamada gratis por internet',
        'Opción «Llamada gratis por internet» de la ventana Llamar. Apagada, esa opción no aparece. Necesita la versión de la app que lee este interruptor.'),
    _Sw(
        'call_normal_enabled',
        'Pasajero y conductor',
        'Llamada normal',
        'Opción «Llamada normal» de la ventana Llamar (abre el teléfono del equipo con el número de la otra persona). Apagada, esa opción no aparece y el número no se entrega.'),
    _Sw(
        'call_whatsapp_enabled',
        'Pasajero y conductor',
        'Mensaje por WhatsApp',
        'Opción «Mensaje por WhatsApp» de la ventana Llamar, en taxi y en Envíos. Apagada, esa opción no aparece. Si las tres están apagadas, el botón Llamar desaparece.'),
  ],
  'Pagos': [
    _Sw(
        'mixed_wallet_payment_enabled',
        'Pasajero y conductor',
        'Pago mixto: billetera + efectivo/QR',
        'Permite pagar un viaje en taxi en parte con la billetera Express y el resto en efectivo o QR. El conductor ve cuánto cobrar. Producción debe seguir apagado hasta que todos los conductores tengan la app nueva.'),
    _Sw(
        'driver_withdrawals_enabled',
        'Conductor y panel',
        'Retiro de saldo del conductor',
        'Permite al conductor retirar el saldo que Express le carga por cupones y viajes gratis de pasajeros. Recargas y bonos no se retiran. Las reglas (mínimo, límites, comisión) se fijan en Billeteras > Retiros.'),
    _Sw(
        'driver_tutorials_required_enabled',
        'Conductor y panel',
        'Videos tutoriales obligatorios',
        'Los conductores que nunca completaron un viaje o delivery deben ver completos los tutoriales marcados como obligatorios para poder conectarse. Los demás conductores no se bloquean. Producción apagado hasta que todos tengan la app con tutoriales.'),
    _Sw(
        'gift_coupons_bulk_enabled',
        'Panel y pasajero',
        'Cupones de regalo en tanda',
        'Permite generar cupones de regalo para imprimir o repartir en redes y cargarlos en la cuenta del pasajero. Cada código se guarda en una sola cuenta. Apagado, no se pueden generar ni cargar.'),
    _Sw(
        'wallet_balance_check_enabled',
        'Pasajero',
        'Revisar saldo al pagar con billetera',
        'Al pedir un viaje con Billetera Express, exige saldo suficiente y muestra el saldo en la lista de pagos. Apagado, se puede pedir con billetera aunque no alcance y el cobro queda pendiente.'),
    _Sw(
        'wallet_fixed_price_enabled',
        'Pasajero',
        'Billetera con precio fijo',
        'Los viajes pagados con la Billetera Express usan precio fijo calculado por el servidor, sin ofertas. Si el saldo no alcanza y el pago mixto está encendido, la billetera paga lo que tiene y el resto va en efectivo. Apagado, la billetera sigue con precio ofertado.'),
    _Sw(
        'scheduled_fixed_price_enabled',
        'Pasajero',
        'Viajes programados con precio fijo',
        'Los viajes programados usan precio fijo calculado por el servidor. Unos minutos antes de la hora salen al conductor más cercano y, cuando lo acepta, el viaje queda asignado sin que el pasajero tenga que elegir una oferta. Apagado, el programado sigue con precio ofertado.'),
    _Sw(
        'passenger_service_bar_enabled',
        'Pasajero',
        'Nuevo inicio con barra de servicios',
        'El inicio del pasajero muestra abajo una barra flotante con Viajes, Restaurante, Envíos y Supermercado; cada uno abre su pantalla de siempre. Un servicio sin cobertura se ve tachado con «Muy pronto». Historial, Pagos y Perfil pasan al botón de cuenta arriba a la derecha. Apagado, el inicio se ve como antes. Producción apagado hasta probarlo en Prueba.'),
  ],
  'Restaurantes y envíos': [
    _Sw(
        'marketplace_courier_live_map_enabled',
        'Restaurante',
        'Mapa en vivo del repartidor',
        'En «Mis solicitudes» del local aparece «Ver en el mapa» mientras el repartidor lleva el pedido: mapa con su posición, tiempo estimado y chat. Se cierra solo al terminar el viaje. Apagado, el botón no aparece y no se entrega ninguna ubicación. Producción apagado hasta probarlo en Prueba.'),
    _Sw(
        'marketplace_pickup_release_enabled',
        'Restaurante',
        'El local libera el pedido al retirar',
        'El repartidor no puede marcar el pedido como recogido hasta que el local lo libere. Si el local cobró (transferencia o Mercado Pago) elige «Ya le pagué el envío» o «El cliente paga en efectivo»; en efectivo, «Liberar pedido». Antes del retiro el local puede cambiar el pago entre transferencia y efectivo. Todo queda en el historial del pedido. Apagado, el retiro funciona como antes con «Ya le pagué». Producción apagado hasta probarlo en Prueba.'),
    _Sw(
        'service_arrival_radius_enabled',
        'Repartidor',
        'Recoger y entregar solo cerca (200 m)',
        'En restaurante, supermercado y envíos, el repartidor debe estar a menos de 200 metros del local o remitente para marcar «Llegué» y recoger, y del cliente para entregar. Si está lejos, la app le dice a qué distancia está. Vale también para las apps ya instaladas. No afecta a los viajes de pasajeros. Apagado, puede hacerlo desde cualquier lugar.'),
  ],
  'Otros': [
    _Sw('driver_phone_test_enabled', 'Conductor', 'Probar mi teléfono',
        'Botón para que el conductor pruebe que le llegan los avisos y suena el teléfono.'),
    _Sw('extra_moto_trips_enabled', 'Pasajero', 'Varios mototaxis a la vez',
        'Permite pedir viajes adicionales en moto pagando con QR.'),
  ],
  'Conductor': [
    _Sw('driver_floating_offer_enabled', 'Conductor',
        'Burbuja flotante de ofertas', 'Muestra las ofertas sobre otras apps.'),
    _Sw(
        'driver_zone_policy_enabled',
        'Conductor',
        'Política de zonas del conductor',
        'Aplica las reglas de zona al conductor.'),
    _Sw(
        'driver_in_app_navigation_enabled',
        'Conductor',
        'Navegación dentro de la app',
        'Botón «Navegar» en el viaje del conductor: franja de giros, voz en español y ruta sin salir de Express. Apagado, solo queda Waze.'),
    _Sw(
        'driver_vector_map_test_enabled',
        'Conductor',
        'Prueba: mapa vectorial (web)',
        'Solo web, en el inicio del conductor: dibuja el mapa con datos vectoriales (Mapbox GL) en vez de imágenes y muestra en pantalla cuánto tardó en cargar. Apagado, el mapa es el de siempre.'),
    _Sw(
        'simulated_drivers_move_enabled',
        'Pasajero',
        'Conductores simulados se mueven',
        'Los conductores de demostración se mueven en el mapa.'),
  ],
};

class _Rule {
  _Rule(this.key, this.env, this.country, this.zoneId, this.zoneName,
      this.enabled);
  final String key;
  final String env;
  final String? country;
  final String? zoneId;
  final String? zoneName;
  final bool enabled;
}

class _AdminFeatureSwitchesCardState extends State<AdminFeatureSwitchesCard> {
  bool _loading = true;
  final Set<String> _saving = {};
  List<_Rule> _rules = const [];
  List<Map<String, dynamic>> _zones = const [];
  List<Map<String, dynamic>> _countries = const [];
  List<Map<String, dynamic>> _log = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final raw = await supabase.rpc('admin_feature_switch_scopes_v1');
      final data = Map<String, dynamic>.from(raw as Map);
      List<Map<String, dynamic>> list(dynamic v) => ((v as List?) ?? const [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      if (!mounted) return;
      setState(() {
        _rules = list(data['rules'])
            .map((r) => _Rule(
                  '${r['switch_key']}',
                  '${r['environment']}',
                  r['country_code']?.toString(),
                  r['zone_id']?.toString(),
                  r['zone_name']?.toString(),
                  r['enabled'] == true,
                ))
            .toList();
        _zones = list(data['zones']);
        _countries = list(data['countries']);
        _log = list(data['log']);
      });
    } catch (e) {
      _snack('No se pudieron cargar los interruptores: ${friendlyError(e)}');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _set(String key, String env, String? country, String? zoneId,
      bool? value) async {
    final id = '$key|$env|${country ?? ''}|${zoneId ?? ''}';
    setState(() => _saving.add(id));
    try {
      await supabase.rpc('admin_feature_switch_scope_set_v1', params: {
        'p_key': key,
        'p_environment': env,
        'p_country_code': country,
        'p_zone_id': zoneId,
        'p_enabled': value,
      });
      await _load();
    } catch (e) {
      _snack('No se pudo guardar: ${friendlyError(e)}');
    } finally {
      if (mounted) setState(() => _saving.remove(id));
    }
  }

  bool? _envValue(String key, String env) {
    for (final r in _rules) {
      if (r.key == key && r.env == env && r.country == null && r.zoneId == null) {
        return r.enabled;
      }
    }
    return null;
  }

  List<_Rule> _narrow(String key) => _rules
      .where((r) => r.key == key && (r.country != null || r.zoneId != null))
      .toList();

  String _title(String key) {
    for (final list in _groups.values) {
      for (final sw in list) {
        if (sw.key == key) return sw.title;
      }
    }
    return key;
  }

  String _envName(String env) => env == 'preview' ? 'Prueba' : 'Producción';

  String _scopeName(_Rule r) {
    if (r.zoneId != null) return 'Zona ${r.zoneName ?? r.zoneId}';
    for (final c in _countries) {
      if (c['country_code'] == r.country) return 'País ${c['name']}';
    }
    return 'País ${r.country}';
  }

  String _date(String? iso) {
    final d = DateTime.tryParse(iso ?? '')?.toLocal();
    if (d == null) return '—';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)} ${two(d.hour)}:${two(d.minute)}';
  }

  Future<void> _addRule(_Sw sw) async {
    String env = 'production';
    String kind = 'zone';
    String? pick;
    bool enabled = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text('Regla para «${sw.title}»'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Cuenta'),
                DropdownButton<String>(
                  isExpanded: true,
                  value: env,
                  items: const [
                    DropdownMenuItem(
                        value: 'production', child: Text('Producción')),
                    DropdownMenuItem(value: 'preview', child: Text('Prueba')),
                  ],
                  onChanged: (v) => setD(() => env = v ?? env),
                ),
                const SizedBox(height: 8),
                const Text('Alcance'),
                DropdownButton<String>(
                  isExpanded: true,
                  value: kind,
                  items: const [
                    DropdownMenuItem(
                        value: 'zone', child: Text('Una zona (ciudad)')),
                    DropdownMenuItem(value: 'country', child: Text('Un país')),
                  ],
                  onChanged: (v) => setD(() {
                    kind = v ?? kind;
                    pick = null;
                  }),
                ),
                DropdownButton<String>(
                  isExpanded: true,
                  hint:
                      Text(kind == 'zone' ? 'Elige la zona' : 'Elige el país'),
                  value: pick,
                  items: kind == 'zone'
                      ? [
                          for (final z in _zones)
                            DropdownMenuItem(
                                value: '${z['id']}',
                                child: Text(
                                    '${z['name']} · ${z['country_code'] ?? ''}')),
                        ]
                      : [
                          for (final c in _countries)
                            DropdownMenuItem(
                                value: '${c['country_code']}',
                                child: Text('${c['name']}')),
                        ],
                  onChanged: (v) => setD(() => pick = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(enabled ? 'Encendido ahí' : 'Apagado ahí'),
                  value: enabled,
                  onChanged: (v) => setD(() => enabled = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar')),
            FilledButton(
                onPressed: pick == null ? null : () => Navigator.pop(ctx, true),
                child: const Text('Guardar')),
          ],
        ),
      ),
    );
    if (ok == true && pick != null) {
      await _set(sw.key, env, kind == 'country' ? pick : null,
          kind == 'zone' ? pick : null, enabled);
    }
  }

  Widget _envRow(_Sw sw, String env) {
    final v = _envValue(sw.key, env);
    final id = '${sw.key}|$env||';
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(env == 'preview'
          ? 'Prueba (todas las zonas)'
          : 'Producción (todas las zonas)'),
      subtitle: Text(
          v == null ? 'Sin regla: apagado' : (v ? 'Encendido' : 'Apagado')),
      value: v ?? false,
      onChanged:
          _saving.contains(id) ? null : (x) => _set(sw.key, env, null, null, x),
    );
  }

  Widget _switchTile(_Sw sw) {
    final prod = _envValue(sw.key, 'production') ?? false;
    final prev = _envValue(sw.key, 'preview') ?? false;
    final narrow = _narrow(sw.key);
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(left: 8, bottom: 8),
      title: Text(sw.title),
      subtitle: Text(
          'Prueba: ${prev ? 'sí' : 'no'} · Producción: ${prod ? 'sí' : 'no'}'
          '${narrow.isEmpty ? '' : ' · ${narrow.length} regla(s) por zona o país'}'),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Align(
            alignment: Alignment.centerLeft,
            child: Text('${sw.help} · ${sw.who}')),
        _envRow(sw, 'preview'),
        _envRow(sw, 'production'),
        for (final r in narrow)
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text('${_envName(r.env)} · ${_scopeName(r)}'),
            subtitle: Text(r.enabled ? 'Encendido ahí' : 'Apagado ahí'),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              Switch(
                value: r.enabled,
                onChanged: (x) => _set(r.key, r.env, r.country, r.zoneId, x),
              ),
              IconButton(
                tooltip: 'Quitar la regla',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _set(r.key, r.env, r.country, r.zoneId, null),
              ),
            ]),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => _addRule(sw),
            icon: const Icon(Icons.add_location_alt_outlined),
            label: const Text('Regla para una zona o un país'),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Funciones de la app (interruptores)',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          const Text(
            'Cada función se enciende por separado para Prueba y para Producción, y en '
            'Producción puedes limitarla a un país o a una zona (la regla más específica '
            'gana). Sin regla, la función está apagada. Se nota en segundos, sin generar '
            'otra versión de la app. Solo el administrador central puede cambiarlas.',
          ),
          if (_loading && _rules.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            for (final group in _groups.entries) ...[
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Text(group.key,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, color: Color(0xFF475569))),
              ),
              for (final sw in group.value) _switchTile(sw),
            ],
            const SizedBox(height: 12),
            const Text('Últimos cambios',
                style: TextStyle(fontWeight: FontWeight.w800)),
            if (_log.isEmpty)
              const Text('Todavía no hay cambios hechos desde el panel.')
            else
              for (final l in _log)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '${_date(l['created_at']?.toString())} · ${l['who']} '
                    '${l['enabled'] == true ? 'encendió' : 'apagó'} «${_title('${l['switch_key']}')}»'
                    '${l['scope_environment'] == null ? '' : ' (${_envName('${l['scope_environment']}')}'
                        '${l['scope_zone_name'] != null ? ' · zona ${l['scope_zone_name']}' : l['scope_country_code'] != null ? ' · país ${l['scope_country_code']}' : ''})'}',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
          ],
        ],
      ),
    );
  }
}
