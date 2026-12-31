import 'package:flutter/material.dart';

import 'core/admin_controls.dart';
import 'admin_module_ui.dart';
import 'admin_pricing_model.dart';
import 'admin_services_dialogs.dart' show SvNote;
import 'admin_services_model.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_ui.dart';
import 'core/supabase_client.dart';

/// Precio por demanda. Los nombres guardados de cada multiplicador están corridos un nivel:
/// `elevated_multiplier` es «Elevada», `high_multiplier` «Media», `critical_multiplier` «Alta»
/// y `max_multiplier` «Crítica» (y el tope).
class AdminPricingDemandTab extends StatefulWidget {
  const AdminPricingDemandTab(
      {super.key, required this.zoneId, this.showSummary = false, this.channel = 'production', this.readOnly = false});

  /// Operador de zona: los ajustes valen para todas las ciudades, solo se miran.
  final bool readOnly;

  final String? zoneId;

  /// Prueba y Producción guardan sus propios ajustes de demanda.
  final String channel;

  /// Conteo de 30 días de la ciudad.
  final bool showSummary;

  @override
  State<AdminPricingDemandTab> createState() => _AdminPricingDemandTabState();
}

class _AdminPricingDemandTabState extends State<AdminPricingDemandTab> {
  Json? settings;
  Json? summary;
  Object? error;
  Object? summaryError;
  bool saving = false;
  // Cada carga lleva su número: lo que llega tarde de otra ciudad se descarta.
  int _settingsLoad = 0, _summaryLoad = 0;

  @override
  void initState() {
    super.initState();
    _load();
    _loadSummary();
  }

  @override
  void didUpdateWidget(covariant AdminPricingDemandTab old) {
    super.didUpdateWidget(old);
    if (old.zoneId != widget.zoneId || old.channel != widget.channel || old.showSummary != widget.showSummary) {
      settings = null;
      error = null;
      _load();
      _loadSummary();
    }
  }

  Future<void> _loadSummary() async {
    final load = ++_summaryLoad;
    if (!widget.showSummary) return;
    setState(() {
      summary = null;
      summaryError = null;
    });
    try {
      final raw = await supabase
          .rpc('admin_demand_summary_v1', params: {'p_channel': widget.channel, 'p_zone_id': widget.zoneId, 'p_days': 30});
      final found = Map<String, dynamic>.from(raw as Map);
      if (mounted && load == _summaryLoad) setState(() => summary = found);
    } catch (e) {
      if (mounted && load == _summaryLoad) setState(() => summaryError = e);
    }
  }

  Widget _summary(Json s) => AdminCard(title: 'Qué pasó en 30 días', children: [
        if (summaryError != null) ...[
          SvNote(friendlyError(summaryError), svRed, Icons.cloud_off_rounded),
          Center(child: TextButton(onPressed: _loadSummary, child: const Text('Reintentar'))),
        ] else if (summary == null)
          const LinearProgressIndicator()
        else
          AdminFigures([
            ('Pedidos', '${summary!['total'] ?? '—'}', null),
            ('Con precio normal', '${summary!['normal'] ?? '—'}', null),
            ('Subieron', '${summary!['raised'] ?? '—'}', svAmber),
            ('Bajaron', '${summary!['lowered'] ?? '—'}', null),
          ], inCard: true),
      ]);

  Future<void> _load() async {
    final load = ++_settingsLoad;
    if (error != null) setState(() => error = null);
    try {
      final raw = await supabase.rpc('admin_dynamic_pricing_qa_state_scoped',
          params: {'p_zone_id': widget.zoneId, 'p_channel': widget.channel});
      final found = raw is Map && raw['settings'] is Map ? Map<String, dynamic>.from(raw['settings'] as Map) : null;
      // Sin todos los ajustes del servidor no se muestra ni se guarda nada.
      if (found == null ||
          found['enabled'] is! bool ||
          _demandFields.any((g) => g.$2.any((f) => numOf(found[f.$1]) == null))) {
        throw 'El servidor no envió los ajustes de demanda.';
      }
      if (mounted && load == _settingsLoad) {
        setState(() {
          settings = found;
          error = null;
        });
      }
    } catch (e) {
      if (mounted && load == _settingsLoad) {
        setState(() {
          settings = null;
          error = e;
        });
      }
    }
  }

  Future<void> _save(Map<String, dynamic> params, String done) async {
    setState(() => saving = true);
    var message = done;
    try {
      await supabase.rpc('admin_update_dynamic_pricing_settings', params: {'p_channel': widget.channel, ...params});
      await _load();
    } catch (e) {
      message = 'No se pudo guardar: ${friendlyError(e)}';
    }
    if (!mounted) return;
    setState(() => saving = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _change() async {
    final params = await showDialog<Map<String, dynamic>>(context: context, builder: (_) => _DemandDialog(settings!));
    if (params != null) await _save(params, 'Demanda actualizada.');
  }

  Widget _rule(String value, String label) => Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(12)),
          child: Column(children: [
            Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: adminUiInk)),
            Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, color: adminUiMuted)),
          ]),
        ),
      );

  /// Pedidos por conductor libre, dicho en palabras.
  String _share(Object? ratio) => numOf(ratio) == .5
      ? 'la mitad de ellos'
      : '${numText(ratio).replaceAll('.', ',')} por conductor';

  Widget _levels(Json s) {
    final max = numOf(s['max_multiplier'])!;
    double real(Object? m) => numOf(m)! > max ? max : numOf(m)!;

    final levels = [
      ('Normal', 1.0, const Color(0xFFE2E8F0)),
      ('Elevada', real(s['elevated_multiplier']), const Color(0xFFFDE68A)),
      ('Media', real(s['high_multiplier']), const Color(0xFFFDBA74)),
      ('Alta', real(s['critical_multiplier']), const Color(0xFFFB923C)),
      ('Crítica', max, const Color(0xFFEF4444)),
    ];
    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      for (final (name, multiplier, color) in levels)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(children: [
              Container(
                height: 26 + (percentOf(multiplier)! * 1.5).clamp(0, 90),
                decoration:
                    BoxDecoration(color: color, borderRadius: const BorderRadius.vertical(top: Radius.circular(8))),
              ),
              const SizedBox(height: 7),
              Text(multiplier == 1 && name == 'Normal' ? name : demandPercent(multiplier),
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: adminUiInk)),
              Text(name == 'Normal' ? '0 %' : name, style: const TextStyle(fontSize: 11.5, color: adminUiMuted)),
            ]),
          ),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final s = settings;
    final on = s?['enabled'] == true;
    final radius = numOf(s?['radius_km']);
    return AdminModulePage(onRefresh: () => Future.wait([_load(), _loadSummary()]), children: [
      if (error != null)
        ...[
          SvNote(error is String ? '$error' : friendlyError(error), svRed, Icons.cloud_off_rounded),
          Center(child: TextButton(onPressed: _load, child: const Text('Reintentar'))),
        ]
      else if (s == null)
        const Center(child: CircularProgressIndicator())
      else ...[
        AdminCard(children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Subir el precio cuando hay mucha demanda',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: adminUiInk)),
                Text(on ? 'Encendido' : 'Apagado: siempre se cobra el precio normal',
                    style: const TextStyle(fontSize: 12, color: adminUiMuted)),
              ]),
            ),
            const SizedBox(width: 12),
            if (!widget.readOnly) Semantics(
              label: 'Precio por demanda',
              child: AdminSwitch(
                value: on,
                onChanged: saving
                    ? null
                    : (v) => _save({'p_enabled': v}, v ? 'Precio por demanda encendido.' : 'Precio por demanda apagado.'),
              ),
            ),
          ]),
        ]),
        AdminCard(
          title: 'Cuándo sube',
          subtitle: 'Cuenta los pedidos que buscan conductor cerca de un mismo punto.',
          trailing: widget.readOnly ? null : AdminSmallButtons(child: OutlinedButton.icon(
            onPressed: saving ? null : _change,
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text('Cambiar'),
          )),
          children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _rule(numText(s['min_requests']), 'pedidos o más'),
              _rule(
                  radius == null ? '—' : radius < 1 ? '${numText(radius * 1000)} m' : '${numText(radius)} km',
                  'a la redonda'),
              _rule('${numText(s['window_minutes'])} min', 'de ventana'),
            ]),
          ],
        ),
        AdminCard(title: 'Cuánto sube', children: [
          _levels(s),
          SvNote(
              'Cuando hay ${numText(s['low_min_drivers'])} o más conductores libres y los pedidos son como mucho '
              '${_share(s['low_ratio'])}, el precio baja ${demandPercent(s['low_multiplier']).replaceFirst('-', '')}.',
              svGray,
              Icons.south_rounded),
          const SvNote('El pasajero puede ofrecer más, pero nunca menos que el precio recomendado.', svGray,
              Icons.lock_outline_rounded),
        ]),
        if (widget.showSummary) _summary(s),
        SvNote(widget.readOnly ? 'Vale igual para todas las ciudades: lo cambia el administrador principal.'
            : 'Vale igual para todas las ciudades.', svGray, Icons.public_rounded),
      ],
    ]);
  }
}

/// Todos los números de la demanda. Lo que no se toca se manda tal como estaba guardado.
class _DemandDialog extends StatefulWidget {
  const _DemandDialog(this.settings);

  final Json settings;

  @override
  State<_DemandDialog> createState() => _DemandDialogState();
}

// Campo guardado, etiqueta y si se escribe como porcentaje.
const _demandFields = [
  ('Cuándo sube', [
    ('min_requests', 'Pedidos juntos', false),
    ('radius_km', 'A la redonda · km', false),
    ('window_minutes', 'Ventana · minutos', false),
    ('elevated_ratio', 'Media: pedidos por conductor', false),
    ('high_ratio', 'Alta: pedidos por conductor', false),
    ('critical_ratio', 'Crítica: pedidos por conductor', false),
  ]),
  ('Cuánto sube', [
    ('elevated_multiplier', 'Elevada · %', true),
    ('high_multiplier', 'Media · %', true),
    ('critical_multiplier', 'Alta · %', true),
    ('max_multiplier', 'Crítica y tope · %', true),
  ]),
  ('Cuándo baja', [
    ('low_min_drivers', 'Conductores libres', false),
    ('low_ratio', 'Pedidos por conductor, como mucho', false),
    ('low_multiplier', 'Baja · %', true),
  ]),
];
const _integerFields = {'min_requests', 'window_minutes', 'low_min_drivers'};

// Límites que admite la base de datos, en el valor que se guarda.
const _limits = {
  'min_requests': (1.0, 100.0),
  'radius_km': (.25, 5.0),
  'window_minutes': (1.0, 30.0),
  'low_min_drivers': (1.0, 1000.0),
  'low_ratio': (0.0, 1.0),
  'low_multiplier': (.5, 1.0),
};

class _DemandDialogState extends State<_DemandDialog> {
  final fields = <String, TextEditingController>{};
  final start = <String, String>{};
  String? error;

  @override
  void initState() {
    super.initState();
    for (final (_, group) in _demandFields) {
      for (final (key, _, percent) in group) {
        final stored = widget.settings[key];
        // «Baja» se escribe como lo que baja: 0,9 es un 10 %.
        final shown = percent ? percentOf(stored)! * (key == 'low_multiplier' ? -1 : 1) : stored;
        start[key] = numText(shown);
        fields[key] = TextEditingController(text: start[key]);
      }
    }
  }

  @override
  void dispose() {
    for (final c in fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    final params = <String, dynamic>{'p_enabled': widget.settings['enabled'] == true};
    for (final (_, group) in _demandFields) {
      for (final (key, label, percent) in group) {
        final text = fields[key]!.text.trim();
        num? value;
        if (text == start[key]) {
          value = numOf(widget.settings[key]);
        } else {
          // La baja se puede escribir como se muestra, «-10», o solo «10».
          var typed = numOf(text);
          if (key == 'low_multiplier') typed = typed?.abs();
          if (typed != null && typed >= 0) {
            value = !percent ? typed : (100 + (key == 'low_multiplier' ? -typed : typed)) / 100;
          }
          final limit = _limits[key];
          if (value != null && limit != null && (value < limit.$1 || value > limit.$2)) {
            final (min, max) = key == 'low_multiplier' ? (0, 50) : (numText(limit.$1), numText(limit.$2));
            return setState(() => error = '«$label» va de $min a $max.');
          }
        }
        if (value == null || (_integerFields.contains(key) && value != value.roundToDouble())) {
          return setState(() => error = 'Revisa «$label».');
        }
        params['p_$key'] = _integerFields.contains(key) ? value.toInt() : value;
      }
    }
    Navigator.pop(context, params);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        titlePadding: adminTitlePadding(context), title: const AdminDialogHeader(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Precio por demanda'),
          Text('Todas las ciudades', style: TextStyle(fontSize: 12.5, color: adminUiMuted)),
        ])),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (title, group) in _demandFields)
                AdminDialogSection(
                  icon: switch (title) {
                    'Cuándo sube' => Icons.trending_up_rounded,
                    'Cuánto sube' => Icons.percent_rounded,
                    _ => Icons.arrow_downward_rounded,
                  },
                  title: title,
                  children: [
                    AdminFields([
                      for (final (key, label, _) in group)
                        TextField(
                          key: ValueKey('demand-$key'),
                          controller: fields[key],
                          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                          decoration: InputDecoration(labelText: label),
                        ),
                    ]),
                  ],
                ),
              if (error != null) SvNote(error!, svRed, Icons.error_outline_rounded),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(onPressed: _save, child: const Text('Guardar')),
        ],
      );
}
