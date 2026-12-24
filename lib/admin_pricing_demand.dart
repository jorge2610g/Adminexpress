import 'package:flutter/material.dart';

import 'admin_module_ui.dart';
import 'admin_pricing_model.dart';
import 'admin_services_dialogs.dart' show SvNote;
import 'admin_services_model.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_ui.dart';
import 'core/supabase_client.dart';

// El servidor cotiza siempre con los ajustes de Producción, para todas las ciudades y cuentas.
const _channel = 'production';

/// Precio por demanda. Los nombres guardados de cada multiplicador están corridos un nivel:
/// `elevated_multiplier` es «Elevada», `high_multiplier` «Media», `critical_multiplier` «Alta»
/// y `max_multiplier` «Crítica» (y el tope).
class AdminPricingDemandTab extends StatefulWidget {
  const AdminPricingDemandTab({super.key, required this.zoneId, this.showSummary = false});

  final String? zoneId;

  /// El conteo de 30 días solo lo entrega el servidor al administrador central.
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

  @override
  void initState() {
    super.initState();
    _load();
    _loadSummary();
  }

  @override
  void didUpdateWidget(covariant AdminPricingDemandTab old) {
    super.didUpdateWidget(old);
    if (old.zoneId != widget.zoneId) {
      _load();
      _loadSummary();
    }
  }

  Future<void> _loadSummary() async {
    if (!widget.showSummary) return;
    setState(() {
      summary = null;
      summaryError = null;
    });
    try {
      final raw = await supabase
          .rpc('admin_demand_summary_v1', params: {'p_channel': _channel, 'p_zone_id': widget.zoneId, 'p_days': 30});
      if (mounted) setState(() => summary = Map<String, dynamic>.from(raw as Map));
    } catch (e) {
      if (mounted) setState(() => summaryError = e);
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
    try {
      final raw = await supabase.rpc('admin_dynamic_pricing_qa_state_scoped',
          params: {'p_zone_id': widget.zoneId, 'p_channel': _channel});
      final found = raw is Map && raw['settings'] is Map ? Map<String, dynamic>.from(raw['settings'] as Map) : <String, dynamic>{};
      if (mounted) {
        setState(() {
          settings = found;
          error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = e);
    }
  }

  Future<void> _save(Map<String, dynamic> params, String done) async {
    setState(() => saving = true);
    var message = done;
    try {
      await supabase.rpc('admin_update_dynamic_pricing_settings', params: {'p_channel': _channel, ...params});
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
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(12)),
          child: Column(children: [
            Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: adminUiInk)),
            Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, color: adminUiMuted)),
          ]),
        ),
      );

  /// Pedidos por conductor libre, dicho en palabras.
  String _share(Object? ratio) => numOf(ratio) == .5
      ? 'la mitad de ellos'
      : '${numText(ratio).replaceAll('.', ',')} por conductor';

  Widget _levels(Json s) {
    final max = numOf(s['max_multiplier']);
    double real(Object? m) {
      final v = numOf(m) ?? 1;
      return max != null && v > max ? max : v;
    }

    final levels = [
      ('Normal', 1.0, const Color(0xFFE2E8F0)),
      ('Elevada', real(s['elevated_multiplier']), const Color(0xFFFDE68A)),
      ('Media', real(s['high_multiplier']), const Color(0xFFFDBA74)),
      ('Alta', real(s['critical_multiplier']), const Color(0xFFFB923C)),
      ('Crítica', max ?? 1.0, const Color(0xFFEF4444)),
    ];
    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      for (final (name, multiplier, color) in levels)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Column(children: [
              Container(
                height: 26 + (percentOf(multiplier)! * 1.5).clamp(0, 90),
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
              ),
              const SizedBox(height: 5),
              Text(multiplier == 1 && name == 'Normal' ? name : demandPercent(multiplier),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: adminUiInk)),
              Text(name == 'Normal' ? '0 %' : name, style: const TextStyle(fontSize: 11, color: adminUiMuted)),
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
        SvNote(friendlyError(error), svRed, Icons.cloud_off_rounded)
      else if (s == null)
        const Center(child: CircularProgressIndicator())
      else ...[
        AdminCard(children: [
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: on,
            onChanged: saving
                ? null
                : (v) => _save({'p_enabled': v}, v ? 'Precio por demanda encendido.' : 'Precio por demanda apagado.'),
            title: const Text('Subir el precio cuando hay mucha demanda',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
            subtitle: Text(on ? 'Encendido' : 'Apagado: siempre se cobra el precio normal'),
          ),
        ]),
        AdminCard(
          title: 'Cuándo sube',
          subtitle: 'Cuenta los pedidos que buscan conductor cerca de un mismo punto.',
          trailing: OutlinedButton.icon(
            onPressed: saving ? null : _change,
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text('Cambiar'),
          ),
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
        const SvNote('Vale igual para todas las ciudades.', svGray, Icons.public_rounded),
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

// Campo guardado, etiqueta, valor si falta y si se escribe como porcentaje.
const _demandFields = [
  ('Cuándo sube', [
    ('min_requests', 'Pedidos juntos', 3, false),
    ('radius_km', 'A la redonda · km', .75, false),
    ('window_minutes', 'Ventana · minutos', 5, false),
    ('elevated_ratio', 'Media: pedidos por conductor', 1.2, false),
    ('high_ratio', 'Alta: pedidos por conductor', 2, false),
    ('critical_ratio', 'Crítica: pedidos por conductor', 3, false),
  ]),
  ('Cuánto sube', [
    ('elevated_multiplier', 'Elevada · %', 1.1, true),
    ('high_multiplier', 'Media · %', 1.2, true),
    ('critical_multiplier', 'Alta · %', 1.35, true),
    ('max_multiplier', 'Crítica y tope · %', 1.5, true),
  ]),
  ('Cuándo baja', [
    ('low_min_drivers', 'Conductores libres', 2, false),
    ('low_ratio', 'Pedidos por conductor, como mucho', .5, false),
    ('low_multiplier', 'Baja · %', .9, true),
  ]),
];
const _integerFields = {'min_requests', 'window_minutes', 'low_min_drivers'};

class _DemandDialogState extends State<_DemandDialog> {
  final fields = <String, TextEditingController>{};
  final start = <String, String>{};
  String? error;

  @override
  void initState() {
    super.initState();
    for (final (_, group) in _demandFields) {
      for (final (key, _, fallback, percent) in group) {
        final stored = widget.settings[key] ?? fallback;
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
      for (final (key, label, fallback, percent) in group) {
        final text = fields[key]!.text;
        num? value;
        if (text == start[key]) {
          value = numOf(widget.settings[key]) ?? fallback;
        } else {
          final typed = numOf(text);
          if (typed != null && typed >= 0) {
            value = !percent ? typed : (100 + (key == 'low_multiplier' ? -typed : typed)) / 100;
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
        title: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Precio por demanda'),
          Text('Todas las ciudades', style: TextStyle(fontSize: 12.5, color: adminUiMuted)),
        ]),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (title, group) in _demandFields) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
                ),
                for (final (key, label, _, _) in group)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: TextField(
                      key: ValueKey('demand-$key'),
                      controller: fields[key],
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: label),
                    ),
                  ),
              ],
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
