import 'package:flutter/material.dart';

import 'core/admin_friendly_error.dart';
import 'core/supabase_client.dart';

/// Texto simple del estado de la lluvia que ve el pasajero (solo lectura).
String rainStatusHeadline(Map<String, dynamic> weather) {
  if (weather['stale'] == true) {
    return 'Sin dato reciente del clima';
  }
  if (weather['raining_now'] == true) return 'Está lloviendo ahora';
  if (weather['rain_soon'] == true) return 'Se espera lluvia pronto';
  return 'Sin lluvia';
}

/// Resumen del interruptor del adicional por lluvia en un entorno.
String rainSwitchLabel(List<Map<String, dynamic>> rules, String key, String env) {
  final base = rules.where((r) =>
      r['key'] == key &&
      r['environment'] == env &&
      r['country_code'] == null &&
      r['zone_id'] == null);
  final narrow = rules.where((r) =>
      r['key'] == key &&
      r['environment'] == env &&
      (r['country_code'] != null || r['zone_id'] != null));
  final on = base.isNotEmpty && base.first['enabled'] == true;
  final extra = narrow.isEmpty ? '' : ' (+${narrow.length} regla por país o zona)';
  return '${on ? 'Encendido' : 'Apagado'}$extra';
}

/// Estado de la lluvia: lo último que sabe el clima (MET Norway, Trinidad) y si
/// el adicional por lluvia está encendido. Solo informa; no cambia nada.
class AdminRainStatusCard extends StatefulWidget {
  const AdminRainStatusCard({super.key, this.loader});

  final Future<Map<String, dynamic>> Function()? loader;

  @override
  State<AdminRainStatusCard> createState() => _AdminRainStatusCardState();
}

class _AdminRainStatusCardState extends State<AdminRainStatusCard> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _data = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final custom = widget.loader;
      if (custom == null) {
        // Pide el clima al proveedor si el dato guardado tiene más de 15 minutos.
        try {
          await supabase.functions.invoke('weather-rain');
        } catch (_) {}
      }
      final raw = custom != null
          ? await custom()
          : Map<String, dynamic>.from(
              (await supabase.rpc('admin_rain_status_v1')) as Map);
      if (!mounted) return;
      setState(() => _data = raw);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _ago(num? minutes) {
    if (minutes == null) return 'sin dato';
    if (minutes < 1) return 'hace menos de 1 minuto';
    if (minutes < 60) return 'hace ${minutes.round()} min';
    return 'hace ${(minutes / 60).toStringAsFixed(1)} h';
  }

  @override
  Widget build(BuildContext context) {
    final weather = Map<String, dynamic>.from((_data['weather'] as Map?) ?? {});
    final rules = ((_data['rules'] as List?) ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final stale = weather['stale'] == true;
    final raining = weather['raining_now'] == true;
    final soon = weather['rain_soon'] == true;
    final charging = _data['charging_now_if_enabled'] == true;
    final color = stale
        ? Colors.grey
        : raining
            ? Colors.blue
            : soon
                ? Colors.orange
                : Colors.green;
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text('Lluvia en Trinidad',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                ),
                IconButton(
                  tooltip: 'Actualizar',
                  onPressed: _loading ? null : _load,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: LinearProgressIndicator(),
              )
            else if (_error != null)
              Text('No se pudo cargar: $_error')
            else ...[
              Row(
                children: [
                  Icon(Icons.water_drop, color: color),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(rainStatusHeadline(weather),
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Lluvia ahora: ${raining ? 'sí' : 'no'} · '
                'Pronóstico próximas 2 horas: ${soon ? 'lluvia' : 'sin lluvia'}\n'
                'Última hora medida: ${weather['precipitation_mm'] ?? 0} mm '
                '(llueve desde 0,2 mm por hora)\n'
                'Dato guardado ${_ago(weather['age_minutes'] as num?)} · '
                'fuente ${weather['source'] ?? 'sin dato'}'
                '${stale ? '\nEl dato tiene más de 30 minutos: mientras tanto no se cobra adicional.' : ''}',
                style: const TextStyle(fontSize: 13),
              ),
              const Divider(height: 24),
              Text(
                'Adicional por lluvia (Bs ${_data['surcharge_per_km'] ?? '-'} por km, tope Bs ${_data['surcharge_max'] ?? '-'})',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                'Prueba: ${rainSwitchLabel(rules, 'rain_surcharge_enabled', 'preview')}\n'
                'Producción: ${rainSwitchLabel(rules, 'rain_surcharge_enabled', 'production')}\n'
                'Lluvia simulada en Iquique: Prueba ${rainSwitchLabel(rules, 'rain_simulation_iquique_enabled', 'preview').toLowerCase()} · '
                'Producción ${rainSwitchLabel(rules, 'rain_simulation_iquique_enabled', 'production').toLowerCase()}',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 6),
              Text(
                charging
                    ? 'Ahora mismo, donde el interruptor está encendido, el adicional SÍ se está cobrando (cerca de Trinidad).'
                    : 'Ahora mismo NO se cobra adicional por lluvia.',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              const Text(
                'El aviso «se espera lluvia» solo informa; el adicional se cobra únicamente cuando ya está lloviendo.',
                style: TextStyle(fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
