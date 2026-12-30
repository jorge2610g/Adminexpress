import 'package:flutter/material.dart';
import 'admin_services_dialogs.dart' show SvNote;
import 'admin_services_model.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_friendly_labels.dart';
import 'core/admin_dropdown_field.dart';

import 'core/supabase_client.dart';

/// Precio por tramos de distancia de un servicio. Prueba y Producción guardan los suyos.
class AdminDistanceFaresEditor extends StatefulWidget {
  const AdminDistanceFaresEditor({
    super.key,
    required this.channel,
    required this.zone,
    required this.services,
    this.onSaved,
  });
  final String channel;
  final Map<String, dynamic> zone;
  final List<Map<String, dynamic>> services;

  /// Avisa qué escalones quedaron guardados para el servicio.
  final void Function(String service, List<Map<String, dynamic>> steps)? onSaved;

  @override
  State<AdminDistanceFaresEditor> createState() =>
      _AdminDistanceFaresEditorState();
}

class _Step {
  _Step({required double upToKm, required double fare})
      : km = TextEditingController(text: _format(upToKm)),
        amount = TextEditingController(text: _format(fare));
  final TextEditingController km;
  final TextEditingController amount;

  static String _format(double n) => n == n.roundToDouble()
      ? n.toStringAsFixed(0)
      : n.toStringAsFixed(2);

  void dispose() {
    km.dispose();
    amount.dispose();
  }
}

class _AdminDistanceFaresEditorState extends State<AdminDistanceFaresEditor> {
  final List<_Step> _steps = <_Step>[];
  String? _service;
  String? _error;

  // El aviso va dentro de la ventana: abajo en la pantalla quedaba tapado por ella.
  String? _saved;
  bool _loading = true;
  bool _saving = false;
  int _revision = 0;

  List<String> get _services {
    final keys = widget.services
        .map((s) => (s['service_key'] ?? '').toString())
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList()..sort();
    return keys;
  }

  @override
  void initState() {
    super.initState();
    _service = _services.isNotEmpty ? _services.first : null;
    _load();
  }

  @override
  void didUpdateWidget(covariant AdminDistanceFaresEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.zone['id']?.toString() != oldWidget.zone['id']?.toString()
        || widget.channel != oldWidget.channel) {
      _saved = null;
      _load();
    } else if (!_services.contains(_service)) {
      _service = _services.isNotEmpty ? _services.first : null;
      _load();
    }
  }

  void _replaceSteps(List<_Step> next) {
    for (final step in _steps) {
      step.dispose();
    }
    _steps..clear()..addAll(next);
  }

  Future<void> _load() async {
    final revision = ++_revision;
    final service = _service;
    final zone = widget.zone['id']?.toString();
    setState(() {
      _loading = true;
      _error = null;
    });
    if (service == null || zone == null) {
      if (mounted && revision == _revision) {
        setState(() {
          _replaceSteps([]);
          _loading = false;
        });
      }
      return;
    }
    try {
      final raw = await supabase.rpc('admin_distance_fare_steps_get', params: {
        'p_channel': widget.channel,
        'p_zone_id': zone,
        'p_service_key': service,
      });
      if (!mounted || revision != _revision) return;
      if (raw is! Map) throw StateError('Respuesta de tarifas no válida');
      final data = Map<String, dynamic>.from(raw);
      final rows = (data['steps'] as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      setState(() {
        _replaceSteps(rows.map((row) => _Step(
          upToKm: (row['up_to_km'] as num).toDouble(),
          fare: (row['fare'] as num).toDouble(),
        )).toList());
        _loading = false;
      });
    } catch (error) {
      if (mounted && revision == _revision) {
        setState(() {
          _loading = false;
          _error = 'No se pudieron cargar las tarifas: ${friendlyError(error)}';
        });
      }
    }
  }

  Future<void> _save() async {
    final zone = widget.zone['id']?.toString();
    final service = _service;
    if (zone == null || service == null || _saving) return;
    setState(() => _saved = null);
    final steps = <Map<String, num>>[];
    double previousKm = 0;
    double previousFare = 0;
    for (final step in _steps) {
      final km = double.tryParse(step.km.text.trim().replaceAll(',', '.'));
      final fare =
          double.tryParse(step.amount.text.trim().replaceAll(',', '.'));
      if (km == null || fare == null || !km.isFinite || !fare.isFinite
          || km <= previousKm || fare <= 0 || fare < previousFare) {
        setState(() => _error =
            'Ordena las distancias de menor a mayor y no disminuyas el precio.');
        return;
      }
      steps.add({'up_to_km': km, 'fare': fare});
      previousKm = km;
      previousFare = fare;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await supabase.rpc('admin_distance_fare_steps_replace', params: {
        'p_channel': widget.channel,
        'p_zone_id': zone,
        'p_service_key': service,
        'p_steps': steps,
      });
      widget.onSaved?.call(service, steps);
      if (!mounted) return;
      final where = widget.channel == 'preview' ? 'Prueba' : 'Producción';
      setState(() => _saved = steps.isEmpty
          ? 'Guardado en $where. Sin escalones: vuelve a cobrar el precio base.'
          : 'Guardado en $where. Este servicio ya cobra por escalones.');
      await _load();
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'No se pudo guardar: ${friendlyError(error)}');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Lo que se está cambiando ya no es lo guardado.
  void _edited() {
    if (_saved != null) setState(() => _saved = null);
  }

  @override
  void dispose() {
    ++_revision;
    _replaceSteps([]);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currency = (widget.zone['currency_code'] ?? 'BOB').toString();
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.stacked_line_chart_rounded,
                    color: Color(0xFF2563EB)),
                SizedBox(width: 10),
                Expanded(child: Text('Tarifa escalonada por distancia',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17))),
              ],
            ),
            const SizedBox(height: 8),
            Text('Configura cuánto cuesta cada tramo en $currency. '
                'Los límites son inclusivos: 3 km = primer tramo, '
                'más de 3 km = siguiente tramo. '
                'Para distancias superiores al último escalón se prolonga '
                'el incremento final. Sin escalones se conserva la tarifa actual.',
              style: const TextStyle(color: Color(0xFF64748B))),
            const SizedBox(height: 12),
            if (_services.isEmpty)
              const Text('No hay servicios configurados en esta zona.')
            else
              AdminDropdownField<String>(
                key: ValueKey('step-service-${widget.zone['id']}-$_service'),
                initialValue: _services.contains(_service) ? _service : null,
                decoration: const InputDecoration(
                  labelText: 'Servicio', border: OutlineInputBorder()),
                items: _services.map((service) => DropdownMenuItem(
                  value: service, child: Text(friendlyService(service)))).toList(),
                onChanged: _saving ? null : (service) {
                  if (service == null) return;
                  _service = service;
                  _saved = null;
                  _load();
                },
              ),
            const SizedBox(height: 12),
            if (_loading)
              const LinearProgressIndicator()
            else ...[
              if (_steps.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Text('No hay escalones: se conserva la tarifa existente.'),
                ),
              for (var index = 0; index < _steps.length; index++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _steps[index].km,
                          onChanged: (_) => _edited(),
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Hasta km', border: OutlineInputBorder()),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _steps[index].amount,
                          onChanged: (_) => _edited(),
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                          decoration: InputDecoration(
                            labelText: 'Precio ($currency)',
                            border: const OutlineInputBorder()),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Eliminar escalón',
                        onPressed: _saving ? null : () => setState(() {
                          _saved = null;
                          _steps.removeAt(index).dispose();
                        }),
                        icon: const Icon(Icons.delete_outline_rounded,
                          color: Colors.red),
                      ),
                    ],
                  ),
                ),
              // En el teléfono no caben los dos en una línea: el segundo baja.
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.add),
                      label: const Text('Agregar escalón'),
                      onPressed: _saving || _service == null ? null : () {
                        final last = _steps.isEmpty ? null : _steps.last;
                        final previousKm = double.tryParse(
                            last?.km.text.replaceAll(',', '.') ?? '') ?? 2;
                        final previousFare = double.tryParse(
                            last?.amount.text.replaceAll(',', '.') ?? '') ?? 4;
                        setState(() {
                          _saved = null;
                          _steps.add(_Step(
                            upToKm: previousKm + 1,
                            fare: previousFare + 1));
                        });
                      },
                    ),
                    FilledButton.icon(
                      icon: const Icon(Icons.save_outlined),
                      label: Text(_saving ? 'Guardando…' : 'Guardar escalones'),
                      onPressed: _saving || _service == null ? null : _save,
                    ),
                  ],
                ),
              ),
            ],
            if (_error != null) SvNote(_error!, svRed, Icons.error_outline_rounded),
            if (_saved != null) SvNote(_saved!, svGreen, Icons.check_circle_outline_rounded),
          ],
        ),
      ),
    );
  }
}
