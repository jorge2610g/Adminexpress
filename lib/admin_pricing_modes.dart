import 'package:flutter/material.dart';

import 'admin_module_ui.dart';
import 'admin_people_board.dart';
import 'admin_pricing_model.dart';
import 'admin_services_dialogs.dart' show SvChip, SvNote;
import 'admin_services_model.dart';
import 'core/admin_controls.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_money.dart';
import 'core/admin_ui.dart';
import 'core/supabase_client.dart';

// «Ofertado y precio fijo»: el conductor elige cómo trabaja (maqueta R42 a R44).

/// Lo que la pestaña le pide al servidor. Se puede reemplazar en las pruebas.
class AdminModesApi {
  const AdminModesApi();

  Future<Json> get(String zoneId, String channel) =>
      _map('admin_driver_work_get_v1', {'p_zone_id': zoneId, 'p_channel': channel});

  Future<Json> save(String zoneId, String channel, int version, Json settings) => _map('admin_driver_work_save_v1',
      {'p_zone_id': zoneId, 'p_channel': channel, 'p_version': version, 'p_settings': settings});

  Future<List<Json>> people(String zoneId, String channel, String group) async => rowList(await supabase
      .rpc('admin_driver_work_people_v1', params: {'p_zone_id': zoneId, 'p_channel': channel, 'p_group': group}));

  Future<void> setEnabled(String zoneId, String channel, bool enabled) =>
      supabase.rpc('admin_feature_switch_scope_set_v1', params: {
        'p_key': 'driver_work_modes_enabled',
        'p_environment': channel,
        'p_country_code': null,
        'p_zone_id': zoneId,
        'p_enabled': enabled,
      });

  Future<Json> _map(String name, Json params) async =>
      Map<String, dynamic>.from(await supabase.rpc(name, params: params) as Map);
}

/// Viaje y cupón del ejemplo, en la moneda de la ciudad.
(num, num) modesExampleAmounts(String currency) => currency == 'CLP' ? (3500, 1000) : (7, 2);

/// La cuenta del servidor: comisión sobre el valor completo, a 2 decimales (0 en CLP);
/// a Express le queda la comisión menos el cupón.
({num commission, num driver, num express}) modesExample(
    {required num fare, required num coupon, required num percent, required String currency}) {
  final cents = (fare * percent).round(); // valor × % ya está en centavos
  final num commission = currency == 'CLP' ? (cents / 100).round() : cents / 100;
  num round(num v) => (v * 100).round() / 100;
  return (commission: commission, driver: round(fare - commission), express: round(commission - coupon));
}

/// Porcentaje escrito a mano; `null` si no está entre 0 y 30.
num? modesPercent(String text) {
  final v = num.tryParse(text.trim().replaceAll(',', '.'));
  return v == null || !(v >= 0 && v <= 30) ? null : (v * 100).round() / 100;
}

num _plain(num n) => n == n.roundToDouble() ? n.toInt() : n;
String _numText(Object? v) => v is num ? '${_plain(v)}'.replaceAll('.', ',') : '';

/// «Semanal · 4 días»; «Sin plan» si no tiene uno vigente.
String modesPlanText(Object? plan, DateTime now) {
  if (plan is! Map) return 'Sin plan';
  final name = '${plan['name'] ?? 'Plan'}'.replaceFirst(RegExp(r'^Plan\s+', caseSensitive: false), '');
  final ends = DateTime.tryParse('${plan['expires_at']}');
  if (ends == null) return name;
  final days = ends.difference(now).inDays;
  return '$name · ${days < 1 ? 'vence hoy' : '$days ${days == 1 ? 'día' : 'días'}'}';
}

const _groups = [
  ('offered', 'Solo ofertado', Icons.swap_vert_rounded),
  ('fixed', 'Solo precio fijo', Icons.sell_outlined),
  ('both', 'Los dos', Icons.done_all_rounded),
  ('paused', 'En pausa por saldo', Icons.schedule_rounded),
];

/// «Servicios y precios › Ofertado y precio fijo».
class AdminPricingModesTab extends StatefulWidget {
  const AdminPricingModesTab({
    super.key,
    required this.zoneId,
    required this.zoneName,
    required this.channel,
    this.canEdit = true,
    this.api = const AdminModesApi(),
    this.onOpenPlans,
    this.onOpenDriver,
  });

  final String zoneId;
  final String zoneName;
  final String channel;
  final bool canEdit;
  final AdminModesApi api;
  final VoidCallback? onOpenPlans;
  final Future<void> Function(String driverId)? onOpenDriver;

  @override
  State<AdminPricingModesTab> createState() => _AdminPricingModesTabState();
}

class _AdminPricingModesTabState extends State<AdminPricingModesTab> {
  final percent = TextEditingController(), minimum = TextEditingController(), low = TextEditingController();
  Object? error, saveError;
  bool loaded = false, busy = false, enabled = false, parcels = false;
  String currency = 'BOB';
  int version = 0;
  Json counts = const {};
  int _load = 0;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  @override
  void didUpdateWidget(covariant AdminPricingModesTab old) {
    super.didUpdateWidget(old);
    if (old.zoneId != widget.zoneId || old.channel != widget.channel) {
      loaded = false;
      busy = false;
      _fetch();
    }
  }

  @override
  void dispose() {
    percent.dispose();
    minimum.dispose();
    low.dispose();
    super.dispose();
  }

  Future<void> _fetch() async {
    final load = ++_load;
    setState(() {
      error = null;
      saveError = null;
    });
    try {
      final data = await widget.api.get(widget.zoneId, widget.channel);
      if (mounted && load == _load) setState(() => _apply(data));
    } catch (e) {
      if (mounted && load == _load) {
        setState(() {
          error = e;
          loaded = false;
        });
      }
    }
  }

  void _apply(Json data) {
    final settings = Map<String, dynamic>.from(data['settings'] as Map);
    currency = '${data['currency']}'.toUpperCase();
    version = (data['version'] as num).toInt();
    enabled = data['enabled'] == true;
    counts = Map<String, dynamic>.from(data['counts'] as Map);
    percent.text = _numText(settings['percent']);
    minimum.text = _numText(settings['min_balance']);
    low.text = _numText(settings['low_balance']);
    parcels = settings['parcels_commission'] == true;
    loaded = true;
    error = null;
    saveError = null;
  }

  void _say(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  String get _where => '${widget.zoneName} · ${widget.channel == 'preview' ? 'Prueba' : 'Producción'}';

  Future<void> _toggle(bool value) async {
    if (widget.channel == 'production') {
      final ok = await adminConfirm(context,
          title: '${value ? 'Encender' : 'Apagar'} en $_where',
          text: '«El conductor elige cómo trabaja». ${value ? 'Los conductores reales podrán elegir Ofertado, '
              'Precio fijo o los dos.' : 'Todos los conductores vuelven a trabajar como hoy.'}',
          action: value ? 'Encender' : 'Apagar',
          danger: !value);
      if (!ok || !mounted) return;
    }
    final load = _load;
    setState(() => busy = true);
    try {
      await widget.api.setEnabled(widget.zoneId, widget.channel, value);
      // Solo se relee el estado: lo que está sin guardar no se pisa.
      var now = value;
      try {
        now = (await widget.api.get(widget.zoneId, widget.channel))['enabled'] == true;
      } catch (_) {}
      if (mounted && load == _load) {
        setState(() => enabled = now);
        _say('«El conductor elige cómo trabaja»: ${now ? 'encendido' : 'apagado'} en $_where.');
      }
    } catch (e) {
      if (mounted && load == _load) _say('No se pudo guardar: ${friendlyError(e)}');
    }
    if (mounted && load == _load) setState(() => busy = false);
  }

  /// Tope de los saldos, el mismo del servidor.
  num get _maxBalance => currency == 'CLP' ? 100000 : 1000;

  /// Lo que impide guardar, o `null`.
  String? get _problem {
    if (modesPercent(percent.text) == null) return 'La comisión debe estar entre 0 y 30 %.';
    final max = _maxBalance, top = adminMoney(max, currency);
    final min = parseAdminMoney(minimum.text, currency), warn = parseAdminMoney(low.text, currency);
    if (min == null || min > max) return 'El saldo mínimo debe estar entre 0 y $top.';
    if (warn == null || warn < min || warn > max) {
      return 'El aviso debe ser igual o mayor que el saldo mínimo, y como máximo $top.';
    }
    return null;
  }

  Future<void> _save() async {
    if (_problem != null) return;
    final settings = <String, dynamic>{
      'percent': _plain(modesPercent(percent.text)!),
      'min_balance': _plain(parseAdminMoney(minimum.text, currency)!),
      'low_balance': _plain(parseAdminMoney(low.text, currency)!),
      'parcels_commission': parcels,
    };
    final load = _load;
    setState(() {
      busy = true;
      saveError = null;
    });
    try {
      final saved = await widget.api.save(widget.zoneId, widget.channel, version, settings);
      if (!mounted || load != _load) return;
      setState(() {
        _apply(saved);
        busy = false;
      });
      _say('Precio fijo guardado.');
    } catch (e) {
      if (!mounted || load != _load) return;
      setState(() {
        busy = false;
        saveError = e;
      });
    }
  }

  bool get _edit => widget.canEdit && !busy;

  @override
  Widget build(BuildContext context) => AdminModulePage(children: [
        if (error != null) ...[
          SvNote(friendlyError(error), svRed, Icons.cloud_off_rounded),
          Center(child: TextButton(onPressed: _fetch, child: const Text('Reintentar'))),
        ] else if (!loaded)
          const Center(child: CircularProgressIndicator())
        else ...[
          _switchCard(),
          LayoutBuilder(builder: (context, box) {
            final left = [_fixedCard(), _offerCard()], right = [_exampleCard(), _countsCard()];
            Widget column(List<Widget> c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: c);
            if (box.maxWidth < 760) return column([...left, ...right]);
            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: column(left)),
              const SizedBox(width: 14),
              Expanded(child: column(right)),
            ]);
          }),
        ],
      ]);

  Widget _switchRow(String title, String text, double size, bool value, ValueChanged<bool>? onChanged) =>
      Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(fontSize: size, fontWeight: FontWeight.w700, color: adminUiInk)),
            Text(text, style: const TextStyle(fontSize: 12, color: adminUiMuted)),
          ]),
        ),
        const SizedBox(width: 12),
        Semantics(label: title, child: AdminSwitch(value: value, onChanged: onChanged)),
      ]);

  Widget _switchCard() => AdminCard(children: [
        _switchRow(
            'El conductor elige cómo trabaja',
            enabled
                ? 'Encendido en $_where. Cada conductor activa Ofertado, Precio fijo o los dos.'
                : 'Apagado en $_where: todo sigue como hoy. Puedes dejar todo preparado.',
            15,
            enabled,
            _edit ? _toggle : null),
      ]);

  Widget _field(TextEditingController controller, String label, String help) => TextField(
        controller: controller,
        enabled: _edit,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => setState(() => saveError = null),
        decoration: InputDecoration(labelText: label, helperText: help, helperMaxLines: 3),
      );

  Widget _fixedCard() {
    final unit = currency == 'CLP'
        ? 'CLP'
        : currency == 'BOB'
            ? 'Bs'
            : currency;
    final problem = _problem;
    return AdminCard(
      title: 'Precio fijo',
      subtitle: 'Sin plan. Recarga antes y la comisión se descuenta al terminar cada viaje.',
      children: [
        _field(percent, 'Comisión de Express · %', 'De 0 a 30, sobre el valor completo del viaje.'),
        const SizedBox(height: 14),
        AdminFields([
          _field(minimum, 'Saldo mínimo para recibir · $unit', 'Con menos, queda en pausa hasta recargar.'),
          _field(low, 'Avisar cuando queden · $unit', 'Aviso de saldo bajo al conductor.'),
        ]),
        const SizedBox(height: 10),
        _switchRow(
            'Envíos con comisión',
            parcels
                ? 'Encendido: los envíos de precio fijo pagan comisión.'
                : 'Apagado: los envíos siguen como hoy, sin comisión.',
            13.5,
            parcels,
            _edit ? (v) => setState(() => parcels = v) : null),
        if (problem != null) SvNote(problem, svRed, Icons.error_outline_rounded),
        if (saveError != null) ...[
          SvNote(friendlyError(saveError), svRed, Icons.error_outline_rounded),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: busy ? null : _fetch,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Recargar (se pierde lo no guardado)'),
            ),
          ),
        ],
        if (widget.canEdit)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: busy || problem != null ? null : _save,
                icon: const Icon(Icons.save_outlined, size: 18),
                label: const Text('Guardar'),
              ),
            ),
          ),
      ],
    );
  }

  Widget _offerCard() => AdminCard(title: 'Ofertado', subtitle: 'Paga su plan. Sin cupones ni adicionales.', children: [
        if (widget.onOpenPlans != null)
          Align(
            alignment: Alignment.centerLeft,
            child: AdminSmallButtons(
              child: OutlinedButton.icon(
                onPressed: widget.onOpenPlans,
                icon: const Icon(Icons.workspace_premium_outlined, size: 17),
                label: const Text('Ver los planes'),
              ),
            ),
          ),
      ]);

  String _money(num value) => '${value < 0 ? '− ' : ''}${adminMoney(value.abs(), currency)}';

  Widget _line(String label, String value, {bool total = false}) {
    final style = TextStyle(
        fontSize: total ? 14.5 : 13, fontWeight: total ? FontWeight.w800 : FontWeight.w600, color: adminUiInk);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: adminUiLine))),
      child: Row(children: [
        Expanded(child: Text(label, style: style)),
        const SizedBox(width: 10),
        Text(value, style: style.copyWith(fontWeight: FontWeight.w800)),
      ]),
    );
  }

  Widget _exampleCard() {
    final (fare, coupon) = modesExampleAmounts(currency);
    final pc = modesPercent(percent.text);
    final sum = pc == null ? null : modesExample(fare: fare, coupon: coupon, percent: pc, currency: currency);
    return AdminCard(
      title: 'Ejemplo',
      subtitle: 'Viaje de ${_money(fare)} con cupón de ${_money(coupon)}, sin adicionales.',
      children: [
        if (sum == null)
          const Text('Corrige la comisión para ver la cuenta.', style: TextStyle(fontSize: 12.5, color: adminUiMuted))
        else ...[
          _line('Valor del viaje', _money(fare)),
          _line('El pasajero paga', _money(fare - coupon)),
          _line('Express pone (cupón)', _money(coupon)),
          _line('Comisión Express ${_numText(pc)} %', _money(-sum.commission)),
          _line('El conductor gana', _money(sum.driver), total: true),
          SvNote(
              'A Express le queda: comisión ${_money(sum.commission)} − cupón ${_money(coupon)} = '
              '${_money(sum.express)}.\n'
              '${sum.express < 0 ? 'Express pone ${_money(-sum.express)} en este viaje.' : sum.express > 0 ? 'Express gana ${_money(sum.express)} en este viaje.' : 'Express no gana ni pone en este viaje.'}',
              sum.express < 0 ? svAmber : svGreen,
              Icons.info_outline_rounded),
        ],
      ],
    );
  }

  Widget _countsCard() => AdminCard(
        title: 'Qué eligieron los conductores',
        subtitle: 'Toca para ver quiénes. «En pausa» también cuenta en su modo.',
        children: [
          for (final (key, label, icon) in _groups)
            AdminRow(
              icon: icon,
              title: label,
              onTap: () => _showPeople(key, label),
              value: Row(mainAxisSize: MainAxisSize.min, children: [
                Text('${counts[key] ?? 0}',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: adminUiInk)),
                const Icon(Icons.chevron_right_rounded, size: 20, color: adminUiMuted),
              ]),
            ),
        ],
      );

  Future<void> _showPeople(String group, String title) => showDialog<void>(
        context: context,
        builder: (_) => _PeopleDialog(
          title: title,
          where: _where,
          currency: currency,
          load: () => widget.api.people(widget.zoneId, widget.channel, group),
          onOpenDriver: widget.onOpenDriver,
        ),
      );
}

/// R43: quiénes están en el grupo.
class _PeopleDialog extends StatefulWidget {
  const _PeopleDialog(
      {required this.title, required this.where, required this.currency, required this.load, this.onOpenDriver});

  final String title, where, currency;
  final Future<List<Json>> Function() load;
  final Future<void> Function(String driverId)? onOpenDriver;

  @override
  State<_PeopleDialog> createState() => _PeopleDialogState();
}

class _PeopleDialogState extends State<_PeopleDialog> {
  late Future<List<Json>> people = widget.load();

  String _detail(Json p) => [
        // `plan` llega con la lista; sin ese dato no se afirma nada.
        if (p['offered'] == true && p.containsKey('plan'))
          p['plan'] is Map ? 'Plan ${modesPlanText(p['plan'], DateTime.now())}' : 'Sin plan',
        if (p['fixed'] == true && p['balance'] is num) 'Saldo ${adminMoney(p['balance'], widget.currency)}',
        if (p['paused'] == true) 'En pausa',
      ].join(' · ');

  @override
  Widget build(BuildContext context) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        titlePadding: adminTitlePadding(context),
        title: AdminDialogHeader(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.title),
            Text(widget.where, style: const TextStyle(fontSize: 12.5, color: adminUiMuted)),
          ]),
        ),
        content: SizedBox(
          width: 472,
          child: FutureBuilder<List<Json>>(
            future: people,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const SizedBox(height: 60, child: Center(child: CircularProgressIndicator()));
              }
              if (snapshot.hasError) {
                return Column(mainAxisSize: MainAxisSize.min, children: [
                  SvNote(friendlyError(snapshot.error), svRed, Icons.cloud_off_rounded),
                  TextButton(onPressed: () => setState(() => people = widget.load()), child: const Text('Reintentar')),
                ]);
              }
              final rows = snapshot.data!;
              if (rows.isEmpty) return const Text('Nadie en esta lista.');
              return SingleChildScrollView(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (final p in rows)
                    AdminRow(
                      leading: PersonAvatar('${p['name'] ?? 'Conductor'}'),
                      title: '${p['name'] ?? 'Conductor'}',
                      subtitle: _detail(p),
                      last: p == rows.last,
                      onTap: widget.onOpenDriver == null ? null : () => widget.onOpenDriver!('${p['driver_id']}'),
                    ),
                ]),
              );
            },
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar'))],
      );
}

/// R44: «Cómo trabaja», en el Resumen de la ficha del conductor. Solo lectura.
/// Con el interruptor apagado (`enabled: false`) no muestra nada.
class AdminDriverWorkCard extends StatelessWidget {
  const AdminDriverWorkCard(this.data, {super.key, this.now});

  final Json data;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    if (data['enabled'] != true) return const SizedBox.shrink();
    final currency = '${data['currency'] ?? ''}';
    final month = data['month_commissions'];
    Widget chip(String label, bool on) => SvChip('$label: ${on ? 'sí' : 'no'}', on ? svGreen : svGray);
    return AdminCard(children: [
      const Row(children: [
        Icon(Icons.swap_horiz_rounded, size: 18, color: adminUiBlue),
        SizedBox(width: 8),
        Expanded(
            child:
                Text('Cómo trabaja', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: adminUiInk))),
      ]),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        chip('Ofertado', data['offered'] == true),
        chip('Precio fijo', data['fixed'] == true),
      ]),
      const SizedBox(height: 10),
      AdminInfoGrid([
        ('Plan vigente', modesPlanText(data['plan'], now ?? DateTime.now())),
        if (data.containsKey('balance')) ('Saldo', adminMoney(data['balance'], currency)),
        if (data.containsKey('month_commissions'))
          ('Comisiones este mes', month is num && month != 0 ? adminMoney(month, currency) : '—'),
      ]),
    ]);
  }
}
