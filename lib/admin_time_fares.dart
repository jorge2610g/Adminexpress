import 'package:flutter/material.dart';

import 'admin_b_ui.dart';
import 'admin_module_ui.dart';
import 'core/admin_dropdown_field.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_friendly_labels.dart';
import 'core/admin_money.dart';
import 'core/supabase_client.dart';

const List<String> _kDayLabels = [
  'Lun',
  'Mar',
  'Mié',
  'Jue',
  'Vie',
  'Sáb',
  'Dom',
];

/// Resume los días de una tarifa por horario: «Todos los días», «Lun a Vie»
/// o la lista de días.
String timeFareDaysLabel(List<int> days) {
  final sorted = days.toSet().toList()..sort();
  if (sorted.length == 7) return 'Todos los días';
  if (sorted.length >= 3) {
    var consecutive = true;
    for (var i = 1; i < sorted.length; i++) {
      if (sorted[i] != sorted[i - 1] + 1) consecutive = false;
    }
    if (consecutive) {
      return '${_kDayLabels[sorted.first - 1]} a ${_kDayLabels[sorted.last - 1]}';
    }
  }
  return sorted.map((d) => _kDayLabels[d - 1]).join(', ');
}

/// Tarifas por horario de una zona (tarifa nocturna, de madrugada, etc.).
///
/// Cada tarifa tiene nombre, franja de horas, días y precios. Dentro de la
/// franja reemplaza a la tarifa normal de la zona y el servicio; fuera de toda
/// franja se usa la tarifa normal. Solo se guarda en Producción.
class AdminTimeFaresEditor extends StatefulWidget {
  const AdminTimeFaresEditor({
    super.key,
    required this.channel,
    required this.zone,
    required this.services,
  });

  final String channel;
  final Map<String, dynamic> zone;
  final List<Map<String, dynamic>> services;

  @override
  State<AdminTimeFaresEditor> createState() => _AdminTimeFaresEditorState();
}

class _AdminTimeFaresEditorState extends State<AdminTimeFaresEditor> {
  final List<Map<String, dynamic>> _rules = <Map<String, dynamic>>[];
  String? _error;
  String _timezone = 'America/La_Paz';
  bool _loading = true;
  int _revision = 0;

  bool get _isPreview => widget.channel == 'preview';

  List<String> get _services => widget.services
      .map((s) => (s['service_key'] ?? '').toString())
      .where((s) => s.isNotEmpty)
      .toSet()
      .toList()
    ..sort();

  String get _currency => (widget.zone['currency_code'] ?? 'BOB').toString();

  String _serviceName(String key) =>
      '${widget.services.where((s) => s['service_key'] == key).firstOrNull?['name'] ?? friendlyService(key)}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AdminTimeFaresEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.zone['id']?.toString() != oldWidget.zone['id']?.toString() ||
        widget.channel != oldWidget.channel) {
      _load();
    }
  }

  @override
  void dispose() {
    ++_revision;
    super.dispose();
  }

  Future<void> _load() async {
    final revision = ++_revision;
    final zone = widget.zone['id']?.toString();
    if (_isPreview || zone == null) {
      setState(() {
        _rules.clear();
        _loading = false;
        _error = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final found = <Map<String, dynamic>>[];
      for (final service in _services) {
        final raw = await supabase.rpc('admin_fare_time_rules_list', params: {
          'p_zone_id': zone,
          'p_service_key': service,
          'p_channel': widget.channel,
        });
        if (raw is! Map) throw StateError('Respuesta de tarifas no válida');
        _timezone = (raw['timezone'] ?? _timezone).toString();
        for (final rule in (raw['rules'] as List? ?? []).whereType<Map>()) {
          found.add({...Map<String, dynamic>.from(rule), 'service_key': service});
        }
      }
      if (!mounted || revision != _revision) return;
      setState(() {
        _rules
          ..clear()
          ..addAll(found);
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

  Map<String, dynamic> _params(Map<String, dynamic> row, {required bool active}) => {
        'p_id': row['id'],
        'p_zone_id': widget.zone['id']?.toString(),
        'p_service_key': row['service_key'],
        'p_name': row['name'],
        'p_start_time': row['start_time'],
        'p_end_time': row['end_time'],
        'p_days': row['days_of_week'],
        'p_base_fare': row['base_fare'],
        'p_per_km': row['per_km'],
        'p_per_minute': row['per_minute'],
        'p_minimum_fare': row['minimum_fare'],
        'p_active': active,
        'p_channel': widget.channel,
        'p_price_mode': row['price_mode'] ?? 'both',
      };

  Future<void> _toggle(Map<String, dynamic> row, bool active) async {
    try {
      await supabase.rpc('admin_fare_time_rule_upsert', params: _params(row, active: active));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo guardar: ${friendlyError(error)}')));
      }
    }
    await _load();
  }

  static String _fmt(num n) =>
      n == n.roundToDouble() ? n.toStringAsFixed(0) : n.toStringAsFixed(2);

  static double? _parse(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));

  static TimeOfDay _timeOf(String value) {
    final parts = value.split(':');
    return TimeOfDay(
      hour: int.tryParse(parts.first) ?? 0,
      minute: parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
    );
  }

  static String _hhmm(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _edit([Map<String, dynamic>? row]) async {
    final zone = widget.zone['id']?.toString();
    if (zone == null || _services.isEmpty) return;
    var service = row?['service_key']?.toString() ?? _services.first;

    final name = TextEditingController(text: row?['name']?.toString() ?? '');
    final base = TextEditingController(
        text: row == null ? '' : _fmt((row['base_fare'] as num?) ?? 0));
    final perKm = TextEditingController(
        text: row == null ? '' : _fmt((row['per_km'] as num?) ?? 0));
    final perMinute = TextEditingController(
        text: row == null ? '' : _fmt((row['per_minute'] as num?) ?? 0));
    final minimum = TextEditingController(
        text: row == null ? '' : _fmt((row['minimum_fare'] as num?) ?? 0));
    var start = row?['start_time']?.toString() ?? '22:00';
    var end = row?['end_time']?.toString() ?? '05:00';
    final days = <int>{
      ...((row?['days_of_week'] as List?)?.map((e) => (e as num).toInt()) ??
          [1, 2, 3, 4, 5, 6, 7]),
    };
    var active = row?['active'] != false;
    // Aplica a: both = precio fijo y ofertas, fixed = solo precio fijo, offer = solo ofertas.
    var priceMode = const ['both', 'fixed', 'offer'].contains(row?['price_mode'])
        ? row!['price_mode'].toString()
        : 'both';
    var saving = false;
    String? dialogError;

    Future<void> pickTime(
      BuildContext context,
      String current,
      void Function(String) apply,
    ) async {
      final picked = await showTimePicker(
        context: context,
        initialTime: _timeOf(current),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child ?? const SizedBox.shrink(),
        ),
      );
      if (picked != null) apply(_hhmm(picked));
    }

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text(row == null
              ? 'Nueva tarifa por horario'
              : 'Editar tarifa por horario'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Hora local de la zona: $_timezone',
                    style: const TextStyle(
                        fontSize: 12, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 12),
                  AdminDropdownField<String>(
                    initialValue: service,
                    decoration: const InputDecoration(labelText: 'Servicio', border: OutlineInputBorder()),
                    items: [
                      for (final key in _services) DropdownMenuItem(value: key, child: Text(_serviceName(key))),
                    ],
                    // La tarifa guardada es de su servicio: para otro se crea una nueva.
                    onChanged: row != null || saving ? null : (v) => setLocal(() => service = v ?? service),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: name,
                    maxLength: 60,
                    decoration: const InputDecoration(
                      labelText: 'Nombre (por ejemplo, Tarifa nocturna)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.nightlight_round),
                          label: Text('Desde $start'),
                          onPressed: saving
                              ? null
                              : () => pickTime(context, start,
                                  (v) => setLocal(() => start = v)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.wb_twilight_rounded),
                          label: Text('Hasta $end'),
                          onPressed: saving
                              ? null
                              : () => pickTime(
                                  context, end, (v) => setLocal(() => end = v)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Si «Hasta» es menor que «Desde», la tarifa cruza la '
                    'medianoche (por ejemplo, 22:00 a 05:00).',
                    style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (var d = 1; d <= 7; d++)
                        FilterChip(
                          label: Text(_kDayLabels[d - 1]),
                          selected: days.contains(d),
                          onSelected: saving
                              ? null
                              : (value) => setLocal(() {
                                    if (value) {
                                      days.add(d);
                                    } else {
                                      days.remove(d);
                                    }
                                  }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _field(base, 'Tarifa base ($_currency)')),
                      const SizedBox(width: 10),
                      Expanded(child: _field(perKm, 'Por km ($_currency)')),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                          child: _field(perMinute, 'Por minuto ($_currency)')),
                      const SizedBox(width: 10),
                      Expanded(
                          child: _field(minimum, 'Tarifa mínima ($_currency)')),
                    ],
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: priceMode,
                    decoration: const InputDecoration(
                      labelText: 'Aplica a',
                      border: OutlineInputBorder(),
                      helperText:
                          'Puedes crear una tarifa nocturna para precio fijo y otra distinta para ofertas.',
                      helperMaxLines: 2,
                    ),
                    items: const [
                      DropdownMenuItem(
                          value: 'both', child: Text('Precio fijo y ofertas')),
                      DropdownMenuItem(
                          value: 'fixed', child: Text('Solo precio fijo')),
                      DropdownMenuItem(
                          value: 'offer', child: Text('Solo ofertas')),
                    ],
                    onChanged: saving
                        ? null
                        : (v) => setLocal(() => priceMode = v ?? 'both'),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: active,
                    onChanged:
                        saving ? null : (v) => setLocal(() => active = v),
                    title: const Text('Tarifa activa'),
                  ),
                  if (dialogError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(dialogError!,
                          style: const TextStyle(color: Colors.red)),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            if (row != null)
              TextButton(
                style: TextButton.styleFrom(foregroundColor: const Color(0xFFD92D20)),
                onPressed: saving
                    ? null
                    : () {
                        Navigator.pop(dialogContext, false);
                        _delete(row);
                      },
                child: const Text('Borrar'),
              ),
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (name.text.trim().isEmpty) {
                        setLocal(() => dialogError = 'Escribe un nombre.');
                        return;
                      }
                      if (days.isEmpty) {
                        setLocal(() =>
                            dialogError = 'Elige al menos un día de la semana.');
                        return;
                      }
                      setLocal(() {
                        saving = true;
                        dialogError = null;
                      });
                      try {
                        await supabase
                            .rpc('admin_fare_time_rule_upsert', params: {
                          'p_id': row?['id'],
                          'p_zone_id': zone,
                          'p_service_key': service,
                          'p_name': name.text.trim(),
                          'p_start_time': start,
                          'p_end_time': end,
                          'p_days': (days.toList()..sort()),
                          'p_base_fare': _parse(base.text) ?? 0,
                          'p_per_km': _parse(perKm.text) ?? 0,
                          'p_per_minute': _parse(perMinute.text) ?? 0,
                          'p_minimum_fare': _parse(minimum.text) ?? 0,
                          'p_active': active,
                          'p_channel': widget.channel,
                          'p_price_mode': priceMode,
                        });
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext, true);
                        }
                      } catch (error) {
                        setLocal(() {
                          saving = false;
                          dialogError = friendlyError(error);
                        });
                      }
                    },
              child: Text(saving ? 'Guardando…' : 'Guardar'),
            ),
          ],
        ),
      ),
    );

    name.dispose();
    base.dispose();
    perKm.dispose();
    perMinute.dispose();
    minimum.dispose();

    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tarifa por horario guardada.')),
      );
      await _load();
    }
  }

  Widget _field(TextEditingController controller, String label) => TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
      );

  Future<void> _delete(Map<String, dynamic> row) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Borrar tarifa por horario'),
        content: Text(
            '¿Borrar «${row['name']}»? Fuera de sus horarios no cambia nada; '
            'en esos horarios se usará la tarifa normal.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Borrar'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await supabase.rpc('admin_fare_time_rule_delete', params: {
        'p_id': row['id'],
        'p_channel': widget.channel,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tarifa por horario borrada.')),
      );
      await _load();
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'No se pudo borrar: ${friendlyError(error)}');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      title: 'Horarios con precio propio',
      trailing: _isPreview || _services.isEmpty
          ? null
          : OutlinedButton.icon(
              style: adminSmallButton(context),
              onPressed: () => _edit(),
              icon: const Icon(Icons.add_alarm_rounded, size: 18),
              label: const Text('Agregar horario'),
            ),
      children: [
        const Divider(height: 1),
        if (_isPreview)
          const Text('Las tarifas por horario se administran con una cuenta de Producción.')
        else if (_loading)
          const LinearProgressIndicator()
        else if (_rules.isEmpty && _error == null)
          const Text('No hay horarios.'),
        for (final rule in _rules)
          AdminRow(
            icon: Icons.nightlight_round,
            title: (rule['name'] ?? 'Tarifa por horario').toString(),
            subtitle: '${_serviceName('${rule['service_key']}')} · '
                '${timeFareDaysLabel(((rule['days_of_week'] as List?) ?? const []).map((e) => (e as num).toInt()).toList()).toLowerCase()} · '
                '${rule['start_time']} a ${rule['end_time']} · '
                '${adminMoney(rule['base_fare'], _currency)} + ${adminMoney(rule['per_km'], _currency)} por km'
                '${rule['price_mode'] == 'fixed' ? ' · solo precio fijo' : rule['price_mode'] == 'offer' ? ' · solo ofertas' : ''}',
            // Borrar está dentro de «Editar».
            value: Row(mainAxisSize: MainAxisSize.min, children: [
              Semantics(
                label: 'Activa',
                child: Switch(value: rule['active'] != false, onChanged: (v) => _toggle(rule, v)),
              ),
              const SizedBox(width: 6),
              IconButton(
                  tooltip: 'Editar',
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  onPressed: () => _edit(rule)),
            ]),
            last: true,
          ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, style: const TextStyle(color: Colors.red)),
          TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh_rounded), label: const Text('Reintentar')),
        ],
      ],
    );
  }
}
