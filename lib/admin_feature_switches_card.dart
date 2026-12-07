import 'package:flutter/material.dart';

import 'core/admin_friendly_error.dart';
import 'core/supabase_client.dart';

/// Interruptores de las funciones recientes de la app. Valen para toda la
/// plataforma (Prueba y Producción) y cada cambio queda en el registro.
class AdminFeatureSwitchesCard extends StatefulWidget {
  const AdminFeatureSwitchesCard({super.key});

  @override
  State<AdminFeatureSwitchesCard> createState() => _AdminFeatureSwitchesCardState();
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
    _Sw('passenger_home_top_banner_enabled', 'Pasajero', 'Banner arriba del mapa',
        'Muestra el banner superior en el inicio.'),
    _Sw('passenger_home_loyalty_bar_enabled', 'Pasajero', 'Barra de fidelidad',
        'Barra de progreso del viaje gratis en el inicio.'),
    _Sw('passenger_home_sheet_collapsible_enabled', 'Pasajero', 'Tarjeta de inicio plegable',
        'Permite achicar y agrandar la tarjeta de inicio.'),
    _Sw('passenger_service_carousel_enabled', 'Pasajero', 'Carrusel de servicios',
        'Selector de tipo de servicio en carrusel.'),
    _Sw('passenger_demand_meter_enabled', 'Pasajero', 'Medidor de demanda',
        'Indicador de demanda en la solicitud.'),
    _Sw('map_follow_cards_enabled', 'Pasajero y conductor', 'El mapa sigue a las tarjetas',
        'El mapa se reajusta cuando una tarjeta se achica o agranda.'),
    _Sw('passenger_offer_card_v2_enabled', 'Pasajero', 'Tarjeta de oferta nueva',
        'Nuevo diseño de la tarjeta de ofertas.'),
    _Sw('passenger_sliding_card_enabled', 'Pasajero', 'Tarjeta deslizable',
        'Tarjeta que se desliza durante el viaje.'),
    _Sw('moto_offer_unified_enabled', 'Pasajero', 'Oferta Moto unificada',
        'Moto Express y Moto Plus en una sola oferta.'),
    _Sw('motocar_coming_soon_enabled', 'Pasajero', 'Motocar · Muy pronto',
        'Muestra la tarjeta Motocar tachada con «Muy pronto». Apágalo cuando Motocar ya esté activo en la zona.'),
    _Sw('auto_coming_soon_enabled', 'Pasajero', 'Auto · Muy pronto',
        'Muestra la tarjeta Auto tachada con «Muy pronto» y no se puede elegir. Apagado, los autos funcionan como siempre.'),
    _Sw('auto_trip_messages_enabled', 'Pasajero y conductor', 'Mensajes automáticos del viaje',
        'Mensajes del sistema durante el viaje.'),
  ],
  'Cupones': [
    _Sw('passenger_available_coupons_enabled', 'Pasajero', 'Lista de cupones disponibles',
        'Muestra al pasajero los cupones que puede usar.'),
    _Sw('coupon_in_offer_mode_enabled', 'Pasajero', 'Cupón en viajes de ofertas',
        'Permite usar cupón también cuando el pasajero negocia el precio.'),
    _Sw('coupon_sequential_dispatch_enabled', 'Conductor', 'Cupón: un conductor a la vez',
        'Los viajes con cupón se ofrecen a un conductor por vez.'),
    _Sw('coupons_window_enforced', 'Pasajero', 'Respetar horario de los cupones',
        'Si lo apagas, los cupones funcionan a cualquier hora aunque tengan horario.'),
  ],
  'Verificación de WhatsApp': [
    _Sw('whatsapp_verification_enabled', 'Pasajero y conductor', 'Verificar WhatsApp en cuentas nuevas',
        'Las cuentas creadas desde que lo enciendes deben confirmar su número con un código por WhatsApp. Las cuentas que ya existen siguen entrando igual.'),
    _Sw('whatsapp_verification_critical_enabled', 'Pasajero y conductor', 'WhatsApp crítico (todas las cuentas)',
        'Exige a TODAS las cuentas, también las que ya existen, verificar su WhatsApp para seguir usando la app. Enciéndelo solo cuando el envío de códigos ya funcione.'),
  ],
  'Verificación facial (piloto)': [
    _Sw('luxand_face_pilot_enabled', 'Solo cuentas de Prueba', 'Piloto de verificación facial (Luxand)',
        'Muestra «Probar verificación facial» a las cuentas de Prueba: compara la selfie con la foto del carnet y comprueba que sea una persona real. Es solo una medición: no reemplaza la revisión manual ni a Didit. Cada prueba gasta 2 llamadas del plan de Luxand (tope mensual en la tarjeta de abajo). Apagado, nada se envía.'),
  ],
  'Verificación del pasajero (carnet y selfie)': [
    _Sw('passenger_identity_verification_enabled', 'Pasajero', 'Pedir carnet y selfie al pedir viaje',
        'La primera vez el pasajero acepta los términos y sube su carnet y una selfie; los días siguientes solo una selfie. Se lee y se compara igual que a los conductores, y la foto verificada aparece en la oferta con «Pasajero verificado». Nunca bloquea: si no pasa solo, queda en revisión manual y se le vuelve a pedir. Reemplaza la verificación anterior mientras esté encendido. Apagado, no se pide nada.'),
  ],
  'Tarifas · lluvia': [
    _Sw('rain_surcharge_enabled', 'Solo cuentas de Prueba', 'Cobrar adicional por lluvia (Trinidad)',
        'Cuando llueve cerca de Trinidad se suma Bs 0,50 por km (tope Bs 5) al precio del pasajero, también en viajes de precio fijo. Es para el conductor: Express no cobra comisión sobre ese adicional ni lo paga. El pasajero ve «Adicional por lluvia + Bs X» y el conductor lo ve en la oferta. Mientras se prueba solo aplica a cuentas de Prueba. Apagado, no se cobra nada.'),
  ],
  'Pruebas · lluvia': [
    _Sw('rain_simulation_iquique_enabled', 'Solo cuentas de Prueba', 'Lluvia simulada en Iquique',
        'Para probar: las cuentas de Prueba a menos de 40 km de Iquique ven el aviso de lluvia y pagan el adicional como si lloviera (necesita también «Cobrar adicional por lluvia»). Taxi Producción no se toca. Apague este interruptor al terminar la prueba.'),
  ],
  'Documentos de conductores (revisión)': [
    _Sw('doc_review_shadow_enabled', 'Solo cuentas de Prueba', 'Leer carnets y licencias de conductores (modo sombra)',
        'Cuando un conductor de Prueba sube su cédula o licencia, se lee la foto en segundo plano (Gemini, unos centavos por lectura) y el panel anota qué habría marcado. No afecta a nadie. Apagado, no se lee nada.'),
    _Sw('doc_review_enforce_enabled', 'Solo cuentas de Prueba', 'Mandar duplicados a revisión',
        'Solo funciona con el modo sombra encendido. El conductor ve «Estamos revisando tus documentos»; si su número está repetido en otra cuenta no puede ponerse en línea hasta que alguien lo resuelva en «Documentos por revisar». Los demás motivos no bloquean. Antes de encenderlo, resuelve los casos pendientes del modo sombra.'),
  ],
  'Aprobación automática de conductores': [
    _Sw('auto_approval_shadow_enabled', 'Solo cuentas de Prueba', 'Aprobación automática de conductores (modo sombra)',
        'El sistema decide si habría aprobado al conductor o lo mandaría a revisión manual, y lo anota en «Aprobación automática». Una persona sigue aprobando. Necesita encendido «Leer carnets y licencias de conductores». Apagado, no decide nada.'),
    _Sw('auto_approval_real_enabled', 'Solo cuentas de Prueba', 'Aprobación automática de conductores (modo real)',
        'Solo funciona con el modo sombra encendido y solo en cuentas de Prueba. Aprueba solo cuando el carné, la licencia y la foto de perfil coinciden en todo; si hay cualquier duda lo deja en revisión manual. Nunca rechaza. Producción no se ve afectada.'),
  ],
  'Conductor': [
    _Sw('driver_floating_offer_enabled', 'Conductor', 'Burbuja flotante de ofertas',
        'Muestra las ofertas sobre otras apps.'),
    _Sw('driver_zone_policy_enabled', 'Conductor', 'Política de zonas del conductor',
        'Aplica las reglas de zona al conductor.'),
    _Sw('driver_in_app_navigation_enabled', 'Conductor', 'Navegación dentro de la app',
        'Botón «Navegar» en el viaje del conductor: franja de giros, voz en español y ruta sin salir de Express. Apagado, solo queda Waze.'),
    _Sw('driver_vector_map_test_enabled', 'Conductor', 'Prueba: mapa vectorial (web)',
        'Solo web, en el inicio del conductor: dibuja el mapa con datos vectoriales (Mapbox GL) en vez de imágenes y muestra en pantalla cuánto tardó en cargar. Apagado, el mapa es el de siempre.'),
    _Sw('simulated_drivers_move_enabled', 'Pasajero', 'Conductores simulados se mueven',
        'Los conductores de demostración se mueven en el mapa.'),
  ],
};

class _AdminFeatureSwitchesCardState extends State<AdminFeatureSwitchesCard> {
  bool _loading = true;
  final Set<String> _saving = {};
  Map<String, bool> _values = {};
  List<Map<String, dynamic>> _log = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final raw = await supabase.rpc('admin_feature_switches_v1');
      final data = Map<String, dynamic>.from(raw as Map);
      if (!mounted) return;
      setState(() {
        _values = {
          for (final e in Map<String, dynamic>.from((data['switches'] as Map?) ?? const {}).entries)
            e.key: e.value == true,
        };
        _log = ((data['log'] as List?) ?? const [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      });
    } catch (e) {
      _snack('No se pudieron cargar los interruptores: ${friendlyError(e)}');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _toggle(_Sw sw, bool value) async {
    setState(() => _saving.add(sw.key));
    try {
      await supabase.rpc('admin_feature_switch_set_v1',
          params: {'p_key': sw.key, 'p_enabled': value});
      await _load();
    } catch (e) {
      _snack('No se pudo guardar: ${friendlyError(e)}');
    } finally {
      if (mounted) setState(() => _saving.remove(sw.key));
    }
  }

  String _title(String key) {
    for (final list in _groups.values) {
      for (final sw in list) {
        if (sw.key == key) return sw.title;
      }
    }
    return key;
  }

  String _date(String? iso) {
    final d = DateTime.tryParse(iso ?? '')?.toLocal();
    if (d == null) return '—';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)} ${two(d.hour)}:${two(d.minute)}';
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
            'Enciende o apaga cada función sin pedírselo a una IA. Vale para toda la '
            'plataforma (Prueba y Producción) y se nota en segundos. Solo el administrador '
            'central puede cambiarlos.',
          ),
          if (_loading && _values.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            for (final group in _groups.entries) ...[
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Text(group.key,
                    style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF475569))),
              ),
              for (final sw in group.value)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(sw.title),
                  subtitle: Text('${sw.help} · ${sw.who}'),
                  value: _values[sw.key] ?? false,
                  onChanged: _saving.contains(sw.key) ? null : (v) => _toggle(sw, v),
                ),
            ],
            const SizedBox(height: 12),
            const Text('Últimos cambios', style: TextStyle(fontWeight: FontWeight.w800)),
            if (_log.isEmpty)
              const Text('Todavía no hay cambios hechos desde el panel.')
            else
              for (final l in _log)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '${_date(l['created_at']?.toString())} · ${l['who']} ${l['enabled'] == true ? 'encendió' : 'apagó'} «${_title('${l['switch_key']}')}»',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
          ],
        ],
      ),
    );
  }
}
