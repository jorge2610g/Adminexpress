import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'admin_extras_demand.dart';
import 'admin_extras_geometry.dart';
import 'admin_extras_map.dart';
import 'admin_extras_model.dart';
import 'admin_module_ui.dart';
import 'admin_pricing_model.dart';
import 'admin_services_dialogs.dart' show SvNote;
import 'admin_services_model.dart';
import 'core/admin_controls.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_money.dart';
import 'core/admin_ui.dart';
import 'core/supabase_client.dart';

/// Lo que la pestaña le pide al servidor. Se puede reemplazar en las pruebas.
class AdminExtrasApi {
  const AdminExtrasApi();

  Future<Json> get(String zoneId, String channel) =>
      _rpc('admin_zone_extras_get_v1', {'p_zone_id': zoneId, 'p_channel': channel});

  Future<Json> save(String zoneId, String channel, Json config) =>
      _rpc('admin_zone_extras_save_v1', {'p_zone_id': zoneId, 'p_channel': channel, 'p_config': config});

  Future<Json> demand(String zoneId, String channel) =>
      _rpc('admin_zone_extras_demand_v1', {'p_zone_id': zoneId, 'p_channel': channel});

  Future<Json> stopDemand(String eventId) => _rpc('admin_zone_extras_demand_stop_v1', {'p_event_id': eventId});

  Future<Json> _rpc(String name, Json params) async {
    final found = await supabase.rpc(name, params: params);
    if (found is! Map) throw const ExtrasIncomplete();
    return Map<String, dynamic>.from(found);
  }

  Future<void> setPlaceActive(String placeId, bool active) =>
      supabase.rpc('admin_zone_extras_place_set_v1', params: {'p_place_id': placeId, 'p_active': active});

  Future<void> setEnabled(String zoneId, String channel, bool enabled) =>
      supabase.rpc('admin_feature_switch_scope_set_v1', params: {
        'p_key': 'driver_zone_extras_enabled',
        'p_environment': channel,
        'p_country_code': null,
        'p_zone_id': zoneId,
        'p_enabled': enabled,
      });
}

const _dayNames = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
const _refreshEvery = Duration(seconds: 30);

String _slotLabel(ExtrasSlot s) => '${extrasClock(s.start)} a ${extrasClock(s.end)}';
num _plain(num n) => n == n.roundToDouble() ? n.toInt() : n;

/// «Servicios y precios › Adicionales»: monto extra por barrio que Express paga al conductor,
/// por horario o solo cuando faltan conductores.
class AdminPricingExtrasTab extends StatefulWidget {
  const AdminPricingExtrasTab({
    super.key,
    required this.zoneId,
    required this.zoneName,
    required this.channel,
    this.canEdit = true,
    this.canSwitch = true,
    this.api = const AdminExtrasApi(),
    this.tiles,
    this.clock = DateTime.now,
  });

  final String zoneId;
  final String zoneName;
  final String channel;
  final bool canEdit;

  /// El interruptor de la función es solo del principal.
  final bool canSwitch;
  final AdminExtrasApi api;

  /// Fondo del mapa; por defecto, el mismo de los demás mapas del panel.
  final Widget? tiles;
  final DateTime Function() clock;

  @override
  State<AdminPricingExtrasTab> createState() => _AdminPricingExtrasTabState();
}

class _AdminPricingExtrasTabState extends State<AdminPricingExtrasTab> with WidgetsBindingObserver {
  Object? error;
  Object? saveError;
  bool loaded = false, busy = false, dirty = false, enabled = false;
  int _load = 0;

  String currency = 'BOB';
  int version = 0;
  LatLng center = const LatLng(-14.8333, -64.9);
  LatLng? city;
  Json today = const {};
  List<ExtrasPlace> places = [];

  /// Barrios que ya existen en el servidor: solo esos se pueden encender o apagar.
  Set<String> stored = {};
  List<ExtrasSlot> slots = [];
  Set<int> days = {};
  bool paysRides = true, paysParcels = false;
  bool demandOn = false, savedDemandOn = false;
  Map<String, num> demand = {}, savedDemand = {};
  final cap = TextEditingController(), driverMax = TextEditingController();

  bool byDemand = false;
  int slot = 0;
  String? selected;
  ExtrasDraft? draft;

  ExtrasLive? live;
  Object? liveError;
  Timer? _timer;
  bool _asking = false;
  AppLifecycleState _life = AppLifecycleState.resumed;

  MapController _map = MapController();
  GlobalKey _mapKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _life = WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed;
    _fetch();
  }

  @override
  void didUpdateWidget(covariant AdminPricingExtrasTab old) {
    super.didUpdateWidget(old);
    if (old.zoneId != widget.zoneId || old.channel != widget.channel) {
      loaded = false;
      busy = false;
      slot = 0;
      live = null;
      liveError = null;
      _asking = false;
      _map = MapController();
      _mapKey = GlobalKey();
      _fetch();
      if (byDemand) _refresh();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final was = _life;
    _life = state;
    if (byDemand && state == AppLifecycleState.resumed && was != state) _refresh();
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    cap.dispose();
    driverMax.dispose();
    super.dispose();
  }

  Future<void> _fetch() async {
    final load = ++_load;
    setState(() {
      error = null;
      saveError = null;
    });
    try {
      final found = ExtrasData.parse(await widget.api.get(widget.zoneId, widget.channel));
      if (mounted && load == _load) setState(() => _apply(found));
    } catch (e) {
      if (mounted && load == _load) {
        setState(() {
          error = e;
          loaded = false;
        });
      }
    }
  }

  /// Lo que responde el servidor reemplaza todo; se conserva el horario que se estaba mirando.
  void _apply(ExtrasData data) {
    final at = slot < slots.length ? slots[slot].start : null;
    currency = data.currency;
    version = data.version;
    enabled = data.enabled;
    city = data.center;
    center = data.center ?? (data.places.isEmpty ? center : data.places.first.points.first);
    today = data.today;
    cap.text = numText(data.dailyCap);
    driverMax.text = numText(data.driverMax);
    days = {...data.days};
    paysRides = data.paysRides;
    paysParcels = data.paysParcels;
    demandOn = savedDemandOn = data.demandOn;
    demand = {...data.demand};
    savedDemand = data.demand;
    places = data.places;
    stored = {for (final p in data.places) p.id};
    slots = data.slots;
    final same = slots.indexWhere((s) => s.start == at);
    slot = same < 0 ? 0 : same;
    selected = null;
    draft = null;
    dirty = false;
    loaded = true;
    error = null;
    saveError = null;
  }

  void _say(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  void _change(VoidCallback change) => setState(() {
        change();
        dirty = true;
      });

  bool get _edit => widget.canEdit && !busy;

  // ---------------------------------------------------------------- demanda en vivo

  void _show(bool demandTab) {
    if (byDemand == demandTab) return;
    setState(() {
      byDemand = demandTab;
      selected = null;
    });
    _timer?.cancel();
    _timer = null;
    if (!demandTab) return;
    _refresh();
    _timer = Timer.periodic(_refreshEvery, (_) => _refresh());
  }

  /// Solo se pregunta con la pestaña a la vista y la página activa.
  bool get _visible =>
      mounted &&
      byDemand &&
      _life == AppLifecycleState.resumed &&
      TickerMode.valuesOf(context).enabled &&
      (ModalRoute.of(context)?.isCurrent ?? true);

  Future<void> _refresh() async {
    if (_asking || !_visible) return;
    _asking = true;
    final zone = widget.zoneId, channel = widget.channel;
    bool same() => mounted && zone == widget.zoneId && channel == widget.channel;
    try {
      final found = ExtrasLive.parse(await widget.api.demand(zone, channel));
      if (same()) {
        setState(() {
          live = found;
          liveError = null;
        });
      }
    } catch (e) {
      // Se conserva lo último.
      if (same()) setState(() => liveError = e);
    }
    if (same()) _asking = false;
  }

  Future<void> _stop(ExtrasActive zone) async {
    final ok = await adminConfirm(context,
        title: '¿Apagar el adicional de ${zone.name}?',
        text: 'No se vuelve a encender en ese barrio durante 60 minutos. Los viajes ya tomados conservan su adicional.',
        action: 'Apagar',
        danger: true);
    if (!ok || !mounted) return;
    final channel = widget.channel, zoneId = widget.zoneId;
    try {
      final found = ExtrasLive.parse(await widget.api.stopDemand(zone.eventId));
      if (!mounted || zoneId != widget.zoneId || channel != widget.channel) return;
      setState(() {
        live = found;
        liveError = null;
      });
      _say('${zone.name} apagado.');
    } catch (e) {
      if (!mounted) return;
      _say('No se pudo apagar: ${extrasError(e)}');
      _refresh();
    }
  }

  Future<void> _why(ExtrasActive zone) async {
    final stop = await showExtrasWhy(context,
        zone: zone,
        live: live!,
        demand: savedDemand,
        currency: currency,
        now: widget.clock(),
        canStop: widget.canEdit);
    if (stop == true && mounted) await _stop(zone);
  }

  // ---------------------------------------------------------------- interruptor

  Future<void> _toggle(bool value) async {
    if (value && widget.channel == 'production') {
      final ok = await adminConfirm(context,
          title: '¿Encender los adicionales en ${widget.zoneName}?',
          text: 'Express empezará a pagar a los conductores de ${widget.zoneName} un adicional por cada servicio '
              'recogido en los barrios que correspondan. Es dinero real.',
          action: 'Encender');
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
      if (mounted && load == _load) setState(() => enabled = now);
    } catch (e) {
      if (mounted && load == _load) _say('No se pudo guardar: ${friendlyError(e)}');
    }
    if (mounted && load == _load) setState(() => busy = false);
  }

  Future<void> _toggleDemand(bool value) async {
    if (value && widget.channel == 'production') {
      final ok = await adminConfirm(context,
          title: '¿Encender el adicional por demanda en ${widget.zoneName}?',
          text: 'Al guardar, Express pagará un adicional solo donde falten conductores. Es dinero real.',
          action: 'Encender');
      if (!ok || !mounted) return;
    }
    _change(() => demandOn = value);
  }

  Future<void> _setActive(String id, bool value) async {
    final load = _load;
    setState(() => busy = true);
    try {
      await widget.api.setPlaceActive(id, value);
      // Sin releer: lo que está sin guardar no se pisa.
      if (mounted && load == _load) {
        setState(() => places = [for (final p in places) p.id == id ? p.copyWith(active: value) : p]);
        if (byDemand) _refresh();
      }
    } catch (e) {
      if (mounted && load == _load) _say('No se pudo guardar: ${friendlyError(e)}');
    }
    if (mounted && load == _load) setState(() => busy = false);
  }

  // ---------------------------------------------------------------- guardar

  Future<void> _save() async {
    final total = parseAdminMoney(cap.text, currency);
    final perDriver = int.tryParse(driverMax.text.trim());
    if (total == null) return _say('Revisa «Tope por día».');
    if (perDriver == null || perDriver < 0) return _say('Revisa «Máximo por conductor al día».');
    if (demand['min_amount']! > demand['max_amount']!) {
      return _say('En la demanda, el mínimo no puede ser mayor que el máximo.');
    }
    if (demand['start_minute']! >= demand['end_minute']!) {
      return _say('El horario de la demanda es inválido: el inicio debe ser antes del final');
    }
    for (final p in places) {
      final bad = extrasPolygonError(p.name, p.points, city: city);
      if (bad != null) return _say(bad);
    }
    final ids = {for (final p in places) p.id};
    final config = <String, dynamic>{
      'version': version,
      'settings': {
        'daily_cap': _plain(total),
        'driver_daily_max': perDriver,
        'days': days.toList()..sort(),
        'pays_rides': paysRides,
        'pays_parcels': paysParcels,
      },
      'demand': {'on': demandOn, for (final k in extrasDemandKeys) k: _plain(demand[k]!)},
      'places': [for (final p in places) p.toJson()],
      'slots': [
        for (final s in slots)
          {
            'start': s.start,
            'end': s.end,
            'zones': [
              for (final e in s.amounts.entries)
                if (ids.contains(e.key)) {'place_id': e.key, 'amount': _plain(e.value)},
            ],
          },
      ],
    };
    final load = _load;
    setState(() {
      busy = true;
      saveError = null;
    });
    try {
      final answer = await widget.api.save(widget.zoneId, widget.channel, config);
      if (!mounted || load != _load) return;
      final ExtrasData saved;
      try {
        saved = ExtrasData.parse(answer);
      } on ExtrasIncomplete {
        // Se guardó, pero la respuesta no se entiende: se vuelve a leer.
        setState(() => busy = false);
        _say('Guardado. Vuelve a cargar para verlo.');
        return await _fetch();
      }
      setState(() {
        _apply(saved);
        busy = false;
      });
      _say(enabled ? 'Adicionales guardados. Los conductores ya los ven.' : 'Adicionales guardados.');
      if (byDemand) _refresh();
    } catch (e) {
      if (!mounted || load != _load) return;
      setState(() {
        busy = false;
        saveError = e;
      });
    }
  }

  // ---------------------------------------------------------------- horarios

  Future<void> _editSlot([ExtrasSlot? editing]) async {
    if (editing == null && slots.length >= extrasMaxSlots) return _say('Hay un máximo de $extrasMaxSlots horarios.');
    final picked = await showDialog<(int, int)>(
        context: context,
        builder: (_) => _SlotDialog(
            editing: editing, others: [for (final s in slots) if (s != editing) (s.start, s.end)]));
    if (picked == null || !mounted) return;
    _change(() {
      final s = editing ?? ExtrasSlot(0, 0, {});
      s.start = picked.$1;
      s.end = picked.$2;
      if (editing == null) slots.add(s);
      slots.sort((a, b) => a.start.compareTo(b.start));
      slot = slots.indexOf(s);
      selected = null;
    });
  }

  Future<void> _deleteSlot() async {
    final s = slots[slot];
    final ok = await adminConfirm(context,
        title: '¿Borrar el horario ${_slotLabel(s)}?',
        text: 'Se borran también sus montos; los barrios se quedan. Se aplica al guardar.',
        action: 'Borrar',
        danger: true);
    if (!ok || !mounted) return;
    _change(() {
      slots.remove(s);
      slot = 0;
      selected = null;
    });
  }

  Future<void> _copyPrevious() async {
    final current = slots[slot], previous = slots[(slot - 1 + slots.length) % slots.length];
    if (previous.amounts.isEmpty) return _say('El horario ${_slotLabel(previous)} no tiene montos.');
    if (current.amounts.isNotEmpty) {
      final ok = await adminConfirm(context,
          title: '¿Reemplazar los montos de ${_slotLabel(current)}?',
          text: 'Se cambian por los de ${_slotLabel(previous)}.',
          action: 'Reemplazar',
          danger: true);
      if (!ok || !mounted) return;
    }
    _change(() => current.amounts = {...previous.amounts});
    _say('Copiado del horario anterior.');
  }

  // ---------------------------------------------------------------- barrios

  List<num> get _presets => currency == 'CLP' ? const [100, 200, 300] : const [1, 2, 3];
  String _extra(num amount) => '+ ${adminMoney(amount, currency)}';
  ExtrasPlace? _place(String? id) {
    for (final p in places) {
      if (p.id == id) return p;
    }
    return null;
  }

  // Un solo nodo: si no, el nombre se lo queda la fila y el interruptor queda sin nombre.
  Widget _placeSwitch(ExtrasPlace place) => MergeSemantics(
        child: Semantics(
          label: 'Adicional de ${place.name}',
          child: AdminSwitch(
              value: place.active,
              onChanged: _edit && stored.contains(place.id) ? (v) => _setActive(place.id, v) : null),
        ),
      );

  String _placeText(ExtrasPlace place, num? amount) {
    if (amount == null) return place.active ? 'Sin adicional' : 'Apagado';
    return place.active ? _extra(amount) : 'Apagado · ${_extra(amount)}';
  }

  Future<String?> _askName(String title, String start) async {
    final name = await showDialog<String>(
        context: context,
        builder: (_) => _TextDialog(title: title, label: 'Nombre del barrio', start: start, maxLength: 60));
    return name == null || name.isEmpty ? null : name;
  }

  Future<void> _newPlace() async {
    if (places.length >= extrasMaxPlaces) return _say('Máximo $extrasMaxPlaces barrios');
    var n = places.length + 1;
    while (places.any((p) => p.name == 'Barrio $n')) {
      n++;
    }
    final name = await _askName('Nuevo barrio', 'Barrio $n');
    if (name == null || !mounted) return;
    setState(() {
      draft = ExtrasDraft.create(extrasNewId(), name);
      selected = null;
    });
    _showMap();
  }

  void _editContour(ExtrasPlace place) {
    setState(() {
      draft = ExtrasDraft.edit(place);
      selected = null;
    });
    _showMap(fit: place.points);
  }

  /// Lleva la pantalla al mapa (y el mapa al barrio).
  void _showMap({List<LatLng>? fit}) => WidgetsBinding.instance.addPostFrameCallback((_) {
        final at = _mapKey.currentContext;
        if (!mounted || at == null) return;
        Scrollable.ensureVisible(at, alignment: .3, duration: const Duration(milliseconds: 250));
        if (fit != null) {
          _map.fitCamera(CameraFit.coordinates(coordinates: fit, padding: const EdgeInsets.all(50), maxZoom: 17));
        }
      });

  void _finishDrawing() {
    final d = draft!;
    final bad = extrasPolygonError(d.name, d.points, city: city);
    if (bad != null) return _say(bad);
    _change(() {
      final at = places.indexWhere((p) => p.id == d.id);
      final place = at < 0 ? ExtrasPlace(d.id, d.name, d.points) : places[at].copyWith(points: d.points);
      places = at < 0 ? [...places, place] : ([...places]..[at] = place);
      selected = d.editing ? null : d.id;
      draft = null;
    });
  }

  Future<void> _rename(ExtrasPlace place) async {
    final name = await _askName('Nombre del barrio', place.name);
    if (name == null || !mounted) return;
    _change(() => places = [for (final p in places) p.id == place.id ? p.copyWith(name: name) : p]);
  }

  Future<void> _deletePlace(ExtrasPlace place) async {
    final used = [for (final s in slots) if (s.amounts.containsKey(place.id)) _slotLabel(s)];
    final ok = await adminConfirm(context,
        title: '¿Borrar el barrio ${place.name}?',
        text: '${used.isEmpty ? '' : 'Tiene monto en: ${used.join(', ')}. También se quita de ahí. '}'
            'Si está encendido por demanda, se apaga. Se aplica al guardar.',
        action: 'Borrar',
        danger: true);
    if (!ok || !mounted) return;
    _change(() {
      places = [for (final p in places) if (p.id != place.id) p];
      for (final s in slots) {
        s.amounts.remove(place.id);
      }
      if (selected == place.id) selected = null;
      if (draft?.id == place.id) draft = null;
    });
  }

  Future<void> _otherAmount(String id) async {
    final max = extrasMaxAmount(currency);
    final now = slots[slot].amounts[id];
    final text = await showDialog<String>(
        context: context,
        builder: (_) => _TextDialog(
            title: 'Otro monto', label: 'Monto en $currency', start: now == null ? '' : numText(now)));
    if (text == null || !mounted) return;
    final value = parseAdminMoney(text, currency);
    if (value == null || value <= 0 || value > max) {
      return _say('El monto va de más de 0 hasta ${adminMoney(max, currency)}.');
    }
    _change(() => slots[slot].amounts[id] = value);
  }

  void _tapPlace(String? id) {
    if (byDemand) {
      final active = live?.active.where((a) => a.placeId == id);
      if (active != null && active.isNotEmpty) {
        _why(active.first);
        return;
      }
    }
    setState(() => selected = selected == id ? null : id);
  }

  // ---------------------------------------------------------------- pantalla

  @override
  Widget build(BuildContext context) => AdminModulePage(children: [
        if (error != null) ...[
          SvNote(extrasError(error), svRed, Icons.cloud_off_rounded),
          Center(child: TextButton(onPressed: _fetch, child: const Text('Reintentar'))),
        ] else if (!loaded)
          const Center(child: CircularProgressIndicator())
        else ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              AdminPillChoice(label: 'Por horario', selected: !byDemand, onSelected: (_) => _show(false)),
              AdminPillChoice(label: 'Por demanda', selected: byDemand, onSelected: (_) => _show(true)),
            ]),
          ),
          _switchCard(),
          if (byDemand) _demandSwitchCard(),
          LayoutBuilder(builder: (context, box) {
            final wide = box.maxWidth >= 760;
            final left = byDemand
                ? [_nowCard(), if (live != null) _historyCard(), _placesCard()]
                : [_slotCard()];
            final right = byDemand
                ? [_whenCard(), _paysCard(), _daysCard(), _countsCard(), _saveBlock()]
                : [_placesCard(), _todayCard(), _limitsCard(), _daysCard(), _countsCard()];
            Widget column(List<Widget> c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: c);
            if (!wide) return column([...left, ...right]);
            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(flex: byDemand ? 1 : 19, child: column(left)),
              const SizedBox(width: 14),
              Expanded(flex: byDemand ? 1 : 10, child: column(right)),
            ]);
          }),
        ],
      ]);

  Widget _bigSwitch(String title, String text, String label, bool value, ValueChanged<bool>? onChanged) =>
      AdminCard(children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: adminUiInk)),
              Text(text, style: const TextStyle(fontSize: 12, color: adminUiMuted)),
            ]),
          ),
          const SizedBox(width: 12),
          Semantics(label: label, child: AdminSwitch(value: value, onChanged: onChanged)),
        ]),
      ]);

  String get _where => '${widget.zoneName} · ${widget.channel == 'preview' ? 'Prueba' : 'Producción'}';

  Widget _switchCard() => _bigSwitch(
      'Pagar adicionales por barrio',
      enabled
          ? 'Encendido en $_where. Si coinciden horario y demanda, se paga solo el mayor.'
          : 'El interruptor está apagado en $_where: no se paga nada y los conductores no ven los barrios. '
              'Puedes dejar todo preparado.',
      'Pagar adicionales',
      enabled,
      _edit && widget.canSwitch ? _toggle : null);

  Widget _demandSwitchCard() => _bigSwitch(
      'Encender solo donde falten conductores',
      '${demandOn ? 'Encendido' : 'Apagado'} en $_where.'
          '${demandOn != savedDemandOn ? ' Falta guardar.' : ''}'
          '${demandOn && !enabled ? ' No hará nada mientras el interruptor de arriba esté apagado.' : ''}',
      'Encender por demanda',
      demandOn,
      _edit ? _toggleDemand : null);

  Widget _heading(String title, String subtitle, {Widget? trailing}) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: adminUiInk)),
              Text(subtitle, style: const TextStyle(fontSize: 12.5, color: adminUiMuted)),
            ]),
          ),
          if (trailing != null) trailing,
        ]),
      );

  /// El mapa y, debajo, los botones de dibujo. Es el mismo en las dos subpestañas.
  Widget _mapBlock(Map<String, num> all) {
    final d = draft;
    final amounts = {for (final e in all.entries) if (_place(e.key)?.active ?? true) e.key: e.value};
    return Column(key: _mapKey, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (d != null)
        _heading(
            d.editing ? 'Corrige el contorno de ${d.name}' : 'Dibuja ${d.name}: toca el mapa para marcar los bordes',
            d.editing
                ? 'Arrastra un punto, o tócalo y luego toca dónde va. Toca un punto chico o el mapa para añadir otro.'
                : '${d.points.length == 1 ? '1 punto' : '${d.points.length} puntos'}. '
                    'Cerca de un barrio vecino se pega a su borde. Con 3 o más, toca «Listo» o el primer punto.'),
      ExtrasMap(
        places: places,
        currency: currency,
        center: center,
        controller: _map,
        height: adminNarrow(context) ? 340 : 440,
        tiles: widget.tiles,
        amounts: amounts,
        labels: {for (final e in amounts.entries) e.key: _extra(e.value)},
        selected: selected,
        draft: d,
        onDraft: _edit ? () => setState(() {}) : null,
        onClose: _finishDrawing,
        onPlace: _tapPlace,
      ),
      if (widget.canEdit)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: AdminSmallButtons(
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              if (d != null) ...[
                FilledButton(
                    onPressed: _edit && d.points.length >= extrasMinPoints ? _finishDrawing : null,
                    child: const Text('Listo')),
                OutlinedButton(
                    onPressed: _edit && d.canUndo ? () => setState(d.undo) : null, child: const Text('Deshacer')),
                OutlinedButton(
                    onPressed: _edit && d.picked != null ? () => setState(d.removePicked) : null,
                    child: const Text('Quitar punto')),
                TextButton(onPressed: () => setState(() => draft = null), child: const Text('Cancelar')),
              ] else
                FilledButton.tonalIcon(
                    onPressed: _edit ? _newPlace : null,
                    icon: const Icon(Icons.draw_outlined, size: 18),
                    label: const Text('Dibujar barrio')),
              if (d == null && !byDemand && slots.length > 1)
                OutlinedButton(
                    onPressed: _edit ? _copyPrevious : null, child: const Text('Copiar del horario anterior')),
            ]),
          ),
        ),
    ]);
  }

  Widget _saveBlock() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (dirty) const SvNote('Tienes cambios sin guardar.', svAmber, Icons.edit_note_rounded),
        if (saveError != null) ...[
          SvNote(extrasError(saveError), svRed, Icons.error_outline_rounded),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: busy ? null : _fetch,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Recargar (se pierde lo no guardado)'),
            ),
          ),
        ],
        if (draft == null && widget.canEdit)
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 14),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: busy ? null : _save,
                icon: const Icon(Icons.save_outlined, size: 18),
                label: const Text('Guardar'),
              ),
            ),
          ),
      ]);

  Widget _slotCard() {
    final current = slots.isEmpty ? null : slots[slot];
    final place = _place(selected);
    final amount = current?.amounts[selected];
    final paying = current?.amounts.keys.where((id) => _place(id)?.active ?? false).length ?? 0;
    return AdminCard(
      title: 'Horario',
      subtitle: 'Cada horario tiene sus propios montos.',
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (_edit && current != null)
          PopupMenuButton<bool>(
            tooltip: 'Editar o borrar el horario',
            icon: const Icon(Icons.more_vert_rounded, size: 20),
            onSelected: (delete) => delete ? _deleteSlot() : _editSlot(current),
            itemBuilder: (_) => const [
              PopupMenuItem(value: false, child: Text('Editar horario')),
              PopupMenuItem(value: true, child: Text('Borrar horario', style: TextStyle(color: svRed))),
            ],
          ),
        OutlinedButton.icon(
          onPressed: _edit ? () => _editSlot() : null,
          icon: const Icon(Icons.add_alarm_rounded, size: 18),
          label: const Text('Agregar horario'),
        ),
      ]),
      children: [
        if (current == null)
          const SvNote('Todavía no hay horarios. Agrega uno para poner montos a los barrios.', svGray,
              Icons.schedule_rounded)
        else
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (i, s) in slots.indexed)
              AdminPillChoice(
                label: _slotLabel(s),
                selected: i == slot,
                onSelected: (_) => setState(() {
                  slot = i;
                  selected = null;
                }),
              ),
          ]),
        if (draft == null) ...[
          if (places.isEmpty)
            _heading('Todavía no hay barrios', 'Toca «Dibujar barrio» y marca sus bordes en el mapa.')
          else if (current != null && place != null) ...[
            _heading(
                place.name,
                !place.active
                    ? amount == null
                        ? 'Apagado. No paga nada.'
                        : 'Apagado. Guarda ${_extra(amount)} para cuando lo enciendas.'
                    : amount == null
                        ? 'No paga adicional a esta hora. Elige cuánto.'
                        : 'Paga ${_extra(amount)} por viaje.',
                trailing: _placeSwitch(place)),
            if (_edit)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final preset in _presets)
                    AdminPillChoice(
                      label: _extra(preset),
                      selected: amount == preset,
                      onSelected: (_) => _change(() => current.amounts[place.id] = preset),
                    ),
                  AdminPillChoice(
                    label: amount == null || _presets.contains(amount) ? 'Otro monto' : _extra(amount),
                    selected: amount != null && !_presets.contains(amount),
                    onSelected: (_) => _otherAmount(place.id),
                  ),
                  if (amount != null)
                    AdminPillChoice(
                      label: 'Quitar monto',
                      selected: false,
                      onSelected: (_) => _change(() => current.amounts.remove(place.id)),
                    ),
                ]),
              ),
          ] else if (current != null)
            _heading(
                '$paying ${paying == 1 ? 'barrio' : 'barrios'} '
                    'con adicional de ${_slotLabel(current)}',
                'Toca un barrio para poner o quitar su monto.')
          else
            const SizedBox(height: 12),
        ],
        _mapBlock(current?.amounts ?? const {}),
        _saveBlock(),
      ],
    );
  }

  Widget _placesCard() {
    final amounts = byDemand
        ? {for (final a in live?.active ?? const <ExtrasActive>[]) a.placeId: a.amount}
        : slots.isEmpty
            ? const <String, num>{}
            : slots[slot].amounts;
    return AdminCard(title: 'Barrios', subtitle: 'Los mismos para horario y demanda.', children: [
      if (places.isEmpty)
        const Text('Todavía no hay barrios.', style: TextStyle(fontSize: 12.5, color: adminUiMuted)),
      for (final (i, p) in places.indexed)
        AdminRow(
          key: ValueKey('extras-place-${p.id}'),
          leading: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
                color: amounts[p.id] == null || !p.active ? adminUiLine : extrasBlue,
                borderRadius: BorderRadius.circular(10)),
          ),
          title: p.name,
          subtitle: _placeText(p, amounts[p.id]),
          value: Row(mainAxisSize: MainAxisSize.min, children: [
            _placeSwitch(p),
            if (widget.canEdit)
              PopupMenuButton<String>(
                enabled: _edit,
                tooltip: 'Opciones de ${p.name}',
                icon: const Icon(Icons.more_vert_rounded, size: 20),
                onSelected: (v) => switch (v) {
                  'name' => _rename(p),
                  'contour' => _editContour(p),
                  _ => _deletePlace(p),
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'name', child: Text('Cambiar nombre')),
                  PopupMenuItem(value: 'contour', child: Text('Editar contorno')),
                  PopupMenuItem(value: 'delete', child: Text('Borrar barrio', style: TextStyle(color: svRed))),
                ],
              ),
          ]),
          onTap: () => setState(() {
            selected = p.id;
            _showMap(fit: p.points);
          }),
          last: i == places.length - 1,
        ),
    ]);
  }

  Widget _nowCard() => ExtrasNowCard(
        live: live,
        failure: liveError,
        on: savedDemandOn,
        enabled: enabled,
        currency: currency,
        now: widget.clock(),
        map: _mapBlock({for (final a in live?.active ?? const <ExtrasActive>[]) a.placeId: a.amount}),
        onStop: widget.canEdit ? _stop : null,
        onWhy: _why,
        onRetry: _refresh,
      );

  Widget _historyCard() => ExtrasHistoryCard(live: live!, currency: currency, now: widget.clock());

  Widget _step(String key, String label, String Function(num) text, num min, num max, num step) => ExtrasStepper(
        id: key,
        label: label,
        value: demand[key]!,
        text: text(demand[key]!),
        min: min,
        max: max,
        step: step,
        onChanged: _edit ? (v) => _change(() => demand[key] = v) : null,
      );

  Widget _hour(String key, String label, int from, int to) {
    final value = demand[key]!.toInt();
    return DropdownButtonFormField<int>(
      key: ValueKey('extras-$key-$value'),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        for (var m = from; m <= to; m += 30) DropdownMenuItem(value: m, child: Text(extrasClock(m))),
        if (value % 30 != 0) DropdownMenuItem(value: value, child: Text(extrasClock(value))),
      ],
      onChanged: _edit ? (v) => _change(() => demand[key] = v!) : null,
    );
  }

  Widget _whenCard() => AdminCard(title: 'Cuándo se enciende', children: [
        _step('min_passengers', 'Pasajeros distintos pidiendo', numText, 1, 50, 1),
        _step('window_minutes', 'En los últimos', (v) => '${numText(v)} min', 5, 60, 5),
        _step('radius_m', 'Conductores a la redonda', (v) => '${numText(v)} m', 200, 5000, 100),
        const SizedBox(height: 6),
        const Text('Se enciende si además hay menos conductores libres que pasajeros.',
            style: TextStyle(fontSize: 12.5, color: adminUiMuted)),
        const SizedBox(height: 12),
        AdminFields([
          _hour('start_minute', 'Desde las', 0, 1410),
          _hour('end_minute', 'Hasta las', 30, 1440),
        ]),
        const SvNote('Cuenta personas, no solicitudes: si alguien pide cinco veces, cuenta una.', svGray,
            Icons.people_alt_outlined),
      ]);

  Widget _paysCard() {
    final max = extrasMaxAmount(currency);
    final step = currency == 'CLP' ? 100 : .5;
    final capStep = currency == 'CLP' ? 1000 : 10;
    String money(num v) => adminMoney(v, currency);
    final perDriver = int.tryParse(driverMax.text.trim()) ?? 0;
    return AdminCard(title: 'Cuánto paga', subtitle: 'Sube cuando faltan más conductores.', children: [
      _step('min_amount', 'Mínimo por viaje', money, step, max, step),
      _step('max_amount', 'Máximo por viaje', money, step, max, step),
      if (demand['min_amount']! > demand['max_amount']!)
        const SvNote('El mínimo no puede ser mayor que el máximo.', svRed, Icons.error_outline_rounded),
      _step('hold_minutes', 'Encendido al menos', (v) => '${numText(v)} min', 5, 120, 5),
      _step('daily_cap', 'Tope del día por demanda', money, 0, 9999999999, capStep),
      ExtrasStepper(
        id: 'driver_max',
        label: 'Máximo por conductor al día (horario y demanda)',
        value: perDriver,
        text: '$perDriver viajes',
        min: 0,
        max: 100000,
        step: 1,
        onChanged: _edit ? (v) => _change(() => driverMax.text = '$v') : null,
      ),
      const SvNote(
          'Se suma aparte: no cambia la oferta ni lo que paga el pasajero. Lo paga Express, va a la billetera del '
          'conductor y no se puede retirar. El viaje ya tomado lo conserva.',
          svGray,
          Icons.account_balance_wallet_outlined),
    ]);
  }

  Widget _todayCard() => AdminCard(title: 'Hoy', children: [
        AdminFigures([
          ('Pagado hoy', adminMoney(today['paid'] ?? 0, currency), null),
          ('Viajes con adicional', numText(today['count'] ?? 0), null),
          ('Conductores', numText(today['drivers'] ?? 0), null),
        ], inCard: true, compact: true, margin: EdgeInsets.zero),
      ]);

  Widget _limit(Key key, TextEditingController controller, String label, {String? help}) => TextField(
        key: key,
        controller: controller,
        enabled: _edit,
        keyboardType: TextInputType.number,
        onChanged: (_) => _change(() {}),
        decoration: InputDecoration(labelText: label, helperText: help),
      );

  Widget _limitsCard() => AdminCard(
        title: 'Límites por horario',
        subtitle: 'Al llegar al tope del día, los adicionales por horario se apagan hasta mañana.',
        children: [
          const SizedBox(height: 4),
          _limit(const ValueKey('extras-cap'), cap, 'Tope por día'),
          const SizedBox(height: 14),
          _limit(const ValueKey('extras-driver-max'), driverMax, 'Máximo por conductor al día',
              help: 'Viajes con adicional (horario y demanda)'),
        ],
      );

  Widget _daysCard() => AdminCard(title: 'Días', subtitle: 'Valen para horario y demanda.', children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (i, name) in _dayNames.indexed)
            AdminPillChoice(
              label: name,
              selected: days.contains(i + 1),
              onSelected: (_) {
                if (_edit) _change(() => days.remove(i + 1) ? null : days.add(i + 1));
              },
            ),
        ]),
      ]);

  Widget _counts(String label, bool value, ValueChanged<bool> set) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Expanded(
              child: Text(label,
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: adminUiInk))),
          Semantics(
            label: label,
            child: AdminSwitch(value: value, onChanged: _edit ? (v) => _change(() => set(v)) : null),
          ),
        ]),
      );

  Widget _countsCard() => AdminCard(
        title: 'Qué cuenta',
        subtitle: 'Vale para horario y demanda. Ofertados: solo si el conductor no elige cómo trabaja.',
        children: [
          _counts('Viajes', paysRides, (v) => paysRides = v),
          _counts('Envíos', paysParcels, (v) => paysParcels = v),
          if (!byDemand)
            const SvNote('Lo paga Express, no el pasajero. Va a la billetera del conductor y no se puede retirar.',
                svGray, Icons.account_balance_wallet_outlined),
        ],
      );
}

/// Inicio y fin de un horario, en horas o medias horas, sin cruzarse con los demás.
class _SlotDialog extends StatefulWidget {
  const _SlotDialog({this.editing, required this.others});

  final ExtrasSlot? editing;
  final List<(int, int)> others;

  @override
  State<_SlotDialog> createState() => _SlotDialogState();
}

class _SlotDialogState extends State<_SlotDialog> {
  late int start = widget.editing?.start ?? 7 * 60;
  late int end = widget.editing?.end ?? 9 * 60;
  String? error;

  Widget _pick(String label, int value, int from, int to, ValueChanged<int> set) => DropdownButtonFormField<int>(
        key: ValueKey('slot-$label'),
        initialValue: value,
        decoration: InputDecoration(labelText: label),
        items: [
          for (var m = from; m <= to; m += 30) DropdownMenuItem(value: m, child: Text(extrasClock(m))),
          // Un horario guardado con otros minutos se puede dejar como está.
          if (value % 30 != 0) DropdownMenuItem(value: value, child: Text(extrasClock(value))),
        ],
        onChanged: (v) => set(v!),
      );

  void _done() {
    if (start >= end) return setState(() => error = 'El fin tiene que ser después del inicio.');
    if (widget.others.any((o) => start < o.$2 && o.$1 < end)) {
      return setState(() => error = 'Se cruza con otro horario.');
    }
    Navigator.pop(context, (start, end));
  }

  @override
  Widget build(BuildContext context) => AdminWindow(
        title: widget.editing == null ? 'Agregar horario' : 'Editar horario',
        width: 440,
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(onPressed: _done, child: Text(widget.editing == null ? 'Agregar' : 'Cambiar')),
        ],
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SizedBox(height: 4),
          AdminFields([
            _pick('Desde', start, 0, 1410, (v) => start = v),
            _pick('Hasta', end, 30, 1440, (v) => end = v),
          ]),
          const SvNote('No puede cruzarse con otro horario.', svGray, Icons.info_outline_rounded),
          if (error != null) SvNote(error!, svRed, Icons.error_outline_rounded),
        ]),
      );
}

class _TextDialog extends StatefulWidget {
  const _TextDialog({required this.title, required this.label, required this.start, this.maxLength});

  final String title;
  final String label;
  final String start;
  final int? maxLength;

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  late final field = TextEditingController(text: widget.start);

  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  void _done() => Navigator.pop(context, field.text.trim());

  @override
  Widget build(BuildContext context) => AdminWindow(
        title: widget.title,
        width: 380,
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(onPressed: _done, child: const Text('Aceptar')),
        ],
        child: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: TextField(
            key: const ValueKey('extras-text'),
            controller: field,
            autofocus: true,
            maxLength: widget.maxLength,
            onSubmitted: (_) => _done(),
            decoration: InputDecoration(labelText: widget.label),
          ),
        ),
      );
}
