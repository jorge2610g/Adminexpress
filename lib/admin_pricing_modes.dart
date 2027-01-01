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

/// «Debe Bs 3», o `null` si no debe nada.
String? modesDebtText(Object? balance, String currency) =>
    balance is num && balance < 0 ? 'Debe ${adminMoney(-balance, currency)}' : null;

typedef _Group = (String, String, IconData);

const _noPlan = ('no_plan', 'Sin plan', Icons.block_rounded);
const _withPlan = [
  ('offered', 'Solo ofertado', Icons.swap_vert_rounded),
  ('fixed', 'Solo precio fijo', Icons.sell_outlined),
  ('both', 'Los dos', Icons.done_all_rounded),
];
const _paused = ('paused', 'En pausa por deuda', Icons.schedule_rounded);

/// «Servicios y precios › Ofertado y precio fijo».
class AdminPricingModesTab extends StatefulWidget {
  const AdminPricingModesTab({
    super.key,
    required this.zoneId,
    required this.zoneName,
    required this.channel,
    this.canEdit = true,
    this.canSwitch = true,
    this.canSeePeople = true,
    this.api = const AdminModesApi(),
    this.onOpenPlans,
    this.onOpenDriver,
  });

  final String zoneId;
  final String zoneName;
  final String channel;
  final bool canEdit;

  /// El interruptor de la función es solo del principal.
  final bool canSwitch;

  /// Las listas con nombres piden además «Conductores».
  final bool canSeePeople;
  final AdminModesApi api;
  final VoidCallback? onOpenPlans;
  final Future<void> Function(String driverId)? onOpenDriver;

  @override
  State<AdminPricingModesTab> createState() => _AdminPricingModesTabState();
}

class _AdminPricingModesTabState extends State<AdminPricingModesTab> {
  final percent = TextEditingController(), debtLimit = TextEditingController();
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
    debtLimit.dispose();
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
    debtLimit.text = _numText(settings['debt_limit']);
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
          text: '«El conductor elige cómo trabaja». ${value ? 'Los conductores reales con plan eligen Ofertado, '
              'Precio fijo o los dos. Sin plan: reciben todos los viajes, con comisión por viaje.' : 'Todos los conductores vuelven a trabajar como hoy.'}',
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

  /// Tope de la deuda, el mismo del servidor.
  num get _maxDebt => currency == 'CLP' ? 100000 : 1000;

  /// Lo que impide guardar, o `null`.
  String? get _problem {
    if (modesPercent(percent.text) == null) return 'La comisión debe estar entre 0 y 30 %.';
    final limit = parseAdminMoney(debtLimit.text, currency);
    if (limit == null || limit > _maxDebt) {
      return 'Lo que puede deber debe estar entre 0 y ${adminMoney(_maxDebt, currency)}.';
    }
    return null;
  }

  Future<void> _save() async {
    if (_problem != null) return;
    final settings = <String, dynamic>{
      'percent': _plain(modesPercent(percent.text)!),
      'debt_limit': _plain(parseAdminMoney(debtLimit.text, currency)!),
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
                ? 'Encendido en $_where. Con plan el conductor elige. Sin plan: recibe todos los viajes, con comisión por viaje.'
                : 'Apagado en $_where: todo sigue como hoy. Puedes dejar todo preparado.',
            15,
            enabled,
            _edit && widget.canSwitch ? _toggle : null),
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
      title: 'Plan o comisión',
      subtitle: 'Con plan: elige ofertado, precio fijo o los dos, sin comisión.\n'
          'Sin plan: recibe todos los viajes, con comisión por viaje.',
      children: [
        AdminFields([
          _field(percent, 'Comisión de Express · %', 'De 0 a 30, sobre el valor completo del viaje.'),
          _field(debtLimit, 'Cuánto puede deber · $unit', 'Al llegar a este monto deja de recibir viajes hasta recargar.'),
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
      title: 'Ejemplo sin plan',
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
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: const Text('Con plan: se queda con todo, sin comisión.',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: adminUiInk)),
          ),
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

  Widget _countsCard() {
    final debt = counts['debt_total'];
    Widget row(_Group group, {String? dialog}) {
      final (key, label, icon) = group;
      return AdminRow(
        icon: icon,
        title: label,
        onTap: () => _showPeople(key, dialog ?? label),
        value: Row(mainAxisSize: MainAxisSize.min, children: [
          Text('${counts[key] ?? 0}',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: adminUiInk)),
          const Icon(Icons.chevron_right_rounded, size: 20, color: adminUiMuted),
        ]),
      );
    }

    return AdminCard(
      title: 'Conductores',
      subtitle: 'Toca para ver quiénes. «En pausa» también cuenta en «Sin plan».',
      children: [
        _line('Deuda total', adminMoney(debt is num ? debt : 0, currency), total: true),
        row(_noPlan),
        const Padding(
          padding: EdgeInsets.only(top: 10, bottom: 2),
          child: Text('Con plan', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: adminUiMuted)),
        ),
        for (final group in _withPlan) row(group, dialog: 'Con plan: ${group.$2}'),
        row(_paused),
      ],
    );
  }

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

  String _detail(Json p) {
    final plan = p['plan'], balance = p['balance'];
    return [
      // Sin esos datos no se afirma nada; con `has_plan` y sin plan, la ciudad no lo exige.
      if (plan is Map)
        'Plan ${modesPlanText(plan, DateTime.now())}'
      else if (p['has_plan'] == false)
        'Sin plan',
      if (balance is num && balance >= 0) 'Saldo ${adminMoney(balance, widget.currency)}',
    ].join(' · ');
  }

  List<Widget> _flags(Json p) {
    final debt = modesDebtText(p['balance'], widget.currency);
    return [
      if (debt != null) SvChip(debt, svRed),
      if (p['paused'] == true) const SvChip('En pausa', svAmber),
    ];
  }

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
                      chips: _flags(p),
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
    final plan = data['plan'];
    final hasPlan = data['has_plan'] is bool ? data['has_plan'] as bool : plan is Map;
    final offered = data['offered'] == true, fixed = data['fixed'] == true;
    final percent = data['percent'], balance = data['balance'], limit = data['debt_limit'];
    var saldo = balance is num ? adminMoney(balance, currency) : '—';
    final debt = modesDebtText(balance, currency);
    if (debt != null) {
      saldo = !hasPlan && limit is num ? '$debt de ${adminMoney(limit, currency)}' : debt;
    }
    return AdminCard(children: [
      const Row(children: [
        Icon(Icons.swap_horiz_rounded, size: 18, color: adminUiBlue),
        SizedBox(width: 8),
        Expanded(
            child:
                Text('Cómo trabaja', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: adminUiInk))),
      ]),
      const SizedBox(height: 10),
      AdminInfoGrid([
        (
          'Recibe',
          offered && fixed
              ? 'Ofertado y precio fijo'
              : offered
                  ? 'Solo ofertado'
                  : fixed
                      ? 'Solo precio fijo'
                      : 'Nada'
        ),
        (
          'Plan',
          !hasPlan
              ? 'Sin plan${percent is num ? ' · ${_numText(percent)} %' : ''}'
              : plan is Map
                  ? modesPlanText(plan, now ?? DateTime.now())
                  : 'No se exige en la ciudad'
        ),
        if (data.containsKey('balance')) ('Saldo', saldo),
        if (data.containsKey('month_commissions'))
          ('Comisiones este mes', month is num && month != 0 ? adminMoney(month, currency) : '—'),
      ]),
      if (data['paused'] == true) ...[
        const SizedBox(height: 10),
        const SvChip('En pausa por deuda', svRed),
      ],
    ]);
  }
}
