import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import 'admin_hex_grid.dart';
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

  Future<Json> get(String zoneId, String channel) async => Map<String, dynamic>.from(
      await supabase.rpc('admin_zone_extras_get_v1', params: {'p_zone_id': zoneId, 'p_channel': channel}) as Map);

  Future<Json> save(String zoneId, String channel, Json config) async =>
      Map<String, dynamic>.from(await supabase.rpc('admin_zone_extras_save_v1',
          params: {'p_zone_id': zoneId, 'p_channel': channel, 'p_config': config}) as Map);

  Future<void> setEnabled(String zoneId, String channel, bool enabled) =>
      supabase.rpc('admin_feature_switch_scope_set_v1', params: {
        'p_key': 'driver_zone_extras_enabled',
        'p_environment': channel,
        'p_country_code': null,
        'p_zone_id': zoneId,
        'p_enabled': enabled,
      });
}

const _maxSlots = 12, _maxZones = 20, _maxCells = 2000;
const _dayNames = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
const _fills = [Color(0xFFA9C5F8), Color(0xFF5F95EE), Color(0xFF1D5FD6)];
const _lines = [Color(0xFF5F95EE), Color(0xFF1D5FD6), Color(0xFF0B3E91)];

class _Zone {
  _Zone(this.name, this.amount, this.cells);
  String name;
  num amount;
  final Set<String> cells;
}

class _Slot {
  _Slot(this.start, this.end, this.zones);
  int start, end;
  List<_Zone> zones;
}

String _clock(int minutes) => '${minutes ~/ 60}:${'${minutes % 60}'.padLeft(2, '0')}';
String _slotLabel(_Slot s) => '${_clock(s.start)} a ${_clock(s.end)}';
String _squares(int n) => n == 1 ? '1 cuadrito' : '$n cuadritos';
num _plain(num n) => n == n.roundToDouble() ? n.toInt() : n;

/// «Servicios y precios › Adicionales»: monto extra por zona y hora que Express paga al conductor.
class AdminPricingExtrasTab extends StatefulWidget {
  const AdminPricingExtrasTab({
    super.key,
    required this.zoneId,
    required this.zoneName,
    required this.channel,
    this.canEdit = true,
    this.api = const AdminExtrasApi(),
    this.tiles,
  });

  final String zoneId;
  final String zoneName;
  final String channel;
  final bool canEdit;
  final AdminExtrasApi api;

  /// Fondo del mapa; por defecto, el mismo de los demás mapas del panel.
  final Widget? tiles;

  @override
  State<AdminPricingExtrasTab> createState() => _AdminPricingExtrasTabState();
}

class _AdminPricingExtrasTabState extends State<AdminPricingExtrasTab> {
  Object? error;
  Object? saveError;
  bool loaded = false, busy = false, dirty = false, enabled = false;
  int _load = 0;

  String currency = 'BOB';
  int version = 0;
  HexGrid grid = const HexGrid(0, 0);

  /// El origen tal como llegó: se devuelve igual al guardar (la base rechaza cualquier cambio).
  Json origin = const {};
  Json today = const {};
  List<_Slot> slots = [];
  Set<int> days = {};
  bool paysRides = true, paysParcels = false;
  final cap = TextEditingController(), driverMax = TextEditingController();

  int slot = 0;
  int? selected;

  /// Puntos marcados mientras se dibuja; `null` si no se está dibujando.
  List<String>? drawing;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  @override
  void didUpdateWidget(covariant AdminPricingExtrasTab old) {
    super.didUpdateWidget(old);
    if (old.zoneId != widget.zoneId || old.channel != widget.channel) {
      loaded = false;
      busy = false;
      slot = 0;
      _fetch();
    }
  }

  @override
  void dispose() {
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
      final found = await widget.api.get(widget.zoneId, widget.channel);
      if (mounted && load == _load) setState(() => _apply(found));
    } catch (e) {
      if (mounted && load == _load) setState(() => error = e);
    }
  }

  /// Lo que responde el servidor reemplaza todo; se conserva el horario que se estaba mirando.
  void _apply(Json data) {
    final at = slot < slots.length ? slots[slot].start : null;
    final g = data['grid'] as Map;
    final settings = data['settings'] as Map;
    grid = HexGrid(numOf(g['lat'])!, numOf(g['lng'])!, radius: numOf(g['radius']) ?? 150);
    origin = {'lat': g['lat'], 'lng': g['lng']};
    currency = '${data['currency'] ?? 'BOB'}';
    version = numOf(data['version'])?.toInt() ?? 0;
    enabled = data['enabled'] == true;
    today = Map<String, dynamic>.from(data['today'] as Map? ?? const {});
    cap.text = numText(settings['daily_cap']);
    driverMax.text = numText(settings['driver_daily_max']);
    days = {for (final d in settings['days'] as List? ?? const []) numOf(d)!.toInt()};
    paysRides = settings['pays_rides'] == true;
    paysParcels = settings['pays_parcels'] == true;
    slots = [
      for (final s in rowList(data['slots']))
        _Slot(numOf(s['start'])!.toInt(), numOf(s['end'])!.toInt(), [
          for (final z in rowList(s['zones']))
            _Zone('${z['name'] ?? ''}', numOf(z['amount'])!, {for (final c in z['cells'] as List) '$c'}),
        ]),
    ]..sort((a, b) => a.start.compareTo(b.start));
    final same = slots.indexWhere((s) => s.start == at);
    slot = same < 0 ? 0 : same;
    selected = null;
    drawing = null;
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

  // ---------------------------------------------------------------- interruptor

  Future<void> _toggle(bool value) async {
    if (value && widget.channel == 'production') {
      final ok = await adminConfirm(context,
          title: '¿Encender los adicionales en ${widget.zoneName}?',
          text: 'Express empezará a pagar a los conductores de ${widget.zoneName} un adicional por cada servicio '
              'a precio fijo recogido en las zonas guardadas. Es dinero real.',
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

  // ---------------------------------------------------------------- guardar

  Future<void> _save() async {
    final total = parseAdminMoney(cap.text, currency);
    final perDriver = int.tryParse(driverMax.text.trim());
    if (total == null) return _say('Revisa «Tope por día».');
    if (perDriver == null || perDriver < 0) return _say('Revisa «Máximo por conductor al día».');
    for (final s in slots) {
      for (final z in s.zones) {
        if (z.cells.isEmpty) return _say('«${z.name}» no tiene cuadritos.');
      }
    }
    final config = <String, dynamic>{
      'version': version,
      'grid': origin,
      'settings': {
        'daily_cap': _plain(total),
        'driver_daily_max': perDriver,
        'days': days.toList()..sort(),
        'pays_rides': paysRides,
        'pays_parcels': paysParcels,
      },
      'slots': [
        for (final s in slots)
          {
            'start': s.start,
            'end': s.end,
            'zones': [
              for (final z in s.zones) {'name': z.name, 'amount': _plain(z.amount), 'cells': z.cells.toList()},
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
      final saved = await widget.api.save(widget.zoneId, widget.channel, config);
      if (!mounted || load != _load) return;
      setState(() {
        _apply(saved);
        busy = false;
      });
      _say(enabled ? 'Adicionales guardados. Los conductores ya los ven.' : 'Adicionales guardados.');
    } catch (e) {
      if (!mounted || load != _load) return;
      setState(() {
        busy = false;
        saveError = e;
      });
    }
  }

  // ---------------------------------------------------------------- horarios

  Future<void> _editSlot([_Slot? editing]) async {
    if (editing == null && slots.length >= _maxSlots) return _say('Hay un máximo de $_maxSlots horarios.');
    final picked = await showDialog<(int, int)>(
        context: context,
        builder: (_) => _SlotDialog(
            editing: editing, others: [for (final s in slots) if (s != editing) (s.start, s.end)]));
    if (picked == null || !mounted) return;
    _change(() {
      final s = editing ?? _Slot(0, 0, []);
      s.start = picked.$1;
      s.end = picked.$2;
      if (editing == null) slots.add(s);
      slots.sort((a, b) => a.start.compareTo(b.start));
      slot = slots.indexOf(s);
      selected = null;
      drawing = null;
    });
  }

  Future<void> _deleteSlot() async {
    final s = slots[slot];
    final ok = await adminConfirm(context,
        title: '¿Borrar el horario ${_slotLabel(s)}?',
        text: 'Se borran también sus zonas. Se aplica al guardar.',
        action: 'Borrar',
        danger: true);
    if (!ok || !mounted) return;
    _change(() {
      slots.remove(s);
      slot = 0;
      selected = null;
      drawing = null;
    });
  }

  Future<void> _copyPrevious() async {
    final current = slots[slot], previous = slots[(slot - 1 + slots.length) % slots.length];
    if (previous.zones.isEmpty) return _say('El horario ${_slotLabel(previous)} no tiene zonas.');
    if (current.zones.isNotEmpty) {
      final ok = await adminConfirm(context,
          title: '¿Reemplazar las zonas de ${_slotLabel(current)}?',
          text: 'Se cambian por las de ${_slotLabel(previous)}.',
          action: 'Reemplazar',
          danger: true);
      if (!ok || !mounted) return;
    }
    _change(() {
      current.zones = [for (final z in previous.zones) _Zone(z.name, z.amount, {...z.cells})];
      selected = null;
      drawing = null;
    });
    _say('Copiado del horario anterior.');
  }

  // ---------------------------------------------------------------- zonas

  List<num> get _presets => currency == 'CLP' ? const [100, 200, 300] : const [1, 2, 3];
  int _level(num amount) => ((amount / _presets.first).round() - 1).clamp(0, 2);
  String _extra(num amount) => '+ ${adminMoney(amount, currency)}';

  /// Cuadritos del dibujo que no son de otra zona; `null` si el polígono es enorme.
  Set<String>? _drawn() {
    final all = grid.fill(drawing!);
    if (all == null) return null;
    final taken = {for (final z in slots[slot].zones) ...z.cells};
    return all.difference(taken);
  }

  void _tapCell(String key) {
    if (!widget.canEdit || busy) return;
    if (drawing != null) {
      setState(() => drawing = [...drawing!, key]);
      return;
    }
    final zones = slots[slot].zones;
    final at = zones.indexWhere((z) => z.cells.contains(key));
    final s = selected;
    if (s == null || (at >= 0 && at != s)) {
      setState(() => selected = at < 0 ? null : at);
      return;
    }
    if (at < 0 && zones[s].cells.length >= _maxCells) return _say('Una zona admite hasta $_maxCells cuadritos.');
    _change(() {
      if (at == s) {
        zones[s].cells.remove(key);
        if (zones[s].cells.isEmpty) {
          zones.removeAt(s);
          selected = null;
        }
      } else {
        zones[s].cells.add(key);
      }
    });
  }

  void _startDrawing() {
    if (slots[slot].zones.length >= _maxZones) return _say('Hay un máximo de $_maxZones zonas por horario.');
    setState(() {
      drawing = [];
      selected = null;
    });
  }

  void _finishDrawing() {
    final cells = _drawn();
    if (cells == null || cells.length > _maxCells) {
      return _say('La zona es demasiado grande: admite hasta $_maxCells cuadritos.');
    }
    if (cells.isEmpty) {
      setState(() => drawing = null);
      return _say('Esos cuadritos ya son de otra zona.');
    }
    final zones = slots[slot].zones;
    var n = zones.length + 1;
    while (zones.any((z) => z.name == 'Zona $n')) {
      n++;
    }
    _change(() {
      zones.add(_Zone('Zona $n', _presets.first, cells));
      selected = zones.length - 1;
      drawing = null;
    });
  }

  void _openZone(int i) => setState(() {
        drawing = null;
        selected = selected == i ? null : i;
      });

  Future<void> _rename(_Zone zone) async {
    final name = await showDialog<String>(
        context: context,
        builder: (_) => _TextDialog(title: 'Nombre de la zona', label: 'Nombre', start: zone.name, maxLength: 40));
    if (name == null || name.isEmpty || !mounted) return;
    _change(() => zone.name = name);
  }

  Future<void> _otherAmount(_Zone zone) async {
    final max = currency == 'BOB' ? 20 : 2000;
    final text = await showDialog<String>(
        context: context,
        builder: (_) => _TextDialog(title: 'Otro monto', label: 'Monto en $currency', start: numText(zone.amount)));
    if (text == null || !mounted) return;
    final value = parseAdminMoney(text, currency);
    if (value == null || value <= 0 || value > max) {
      return _say('El monto va de más de 0 hasta ${adminMoney(max, currency)}.');
    }
    _change(() => zone.amount = value);
  }

  // ---------------------------------------------------------------- pantalla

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
            final side = [_zonesCard(), _todayCard(), _limitsCard(), _daysCard(), _countsCard()];
            if (box.maxWidth < 760) {
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [_mapCard(), ...side]);
            }
            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(flex: 19, child: _mapCard()),
              const SizedBox(width: 14),
              Expanded(flex: 10, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: side)),
            ]);
          }),
        ],
      ]);

  Widget _switchCard() => AdminCard(children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Pagar adicionales por zona y hora',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: adminUiInk)),
              Text(
                  enabled
                      ? 'Encendido en ${widget.zoneName} · ${widget.channel == 'preview' ? 'Prueba' : 'Producción'}. '
                          'Solo para precio fijo. Los conductores ven las zonas en su mapa.'
                      : 'Apagado: los conductores no ven las zonas.',
                  style: const TextStyle(fontSize: 12, color: adminUiMuted)),
            ]),
          ),
          const SizedBox(width: 12),
          Semantics(
            label: 'Pagar adicionales',
            child: AdminSwitch(value: enabled, onChanged: widget.canEdit && !busy ? _toggle : null),
          ),
        ]),
      ]);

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

  Widget _mapCard() {
    final edit = widget.canEdit && !busy;
    final current = slots.isEmpty ? null : slots[slot];
    final zone = current != null && selected != null ? current.zones[selected!] : null;
    final drawn = drawing == null ? null : _drawn() ?? <String>{};
    final editing = drawing != null || zone != null;
    return AdminCard(
      title: 'Horario',
      subtitle: 'Cada horario tiene sus propias zonas.',
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (edit && current != null)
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
          onPressed: edit ? () => _editSlot() : null,
          icon: const Icon(Icons.add_alarm_rounded, size: 18),
          label: const Text('Agregar horario'),
        ),
      ]),
      children: [
        if (current == null) ...[
          const SvNote('Todavía no hay horarios. Agrega uno para dibujar sus zonas.', svGray, Icons.schedule_rounded),
          const SizedBox(height: 12),
        ] else ...[
          Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            for (final (i, s) in slots.indexed)
              AdminPillChoice(
                label: _slotLabel(s),
                selected: i == slot,
                onSelected: (_) => setState(() {
                  slot = i;
                  selected = null;
                  drawing = null;
                }),
              ),
          ]),
          if (drawn != null)
            _heading(
                'Toca el mapa para marcar los bordes',
                drawing!.length < 3
                    ? 'Punto ${drawing!.length + 1}. Con 3 puntos o más se rellena sola.'
                    : '${_squares(drawn.length)} en la zona. Sigue marcando o toca «Listo».')
          else if (zone != null) ...[
            _heading('${zone.name} · ${_squares(zone.cells.length)}',
                'Elige cuánto paga toda la zona. Toca un cuadrito para agregarlo o quitarlo.',
                trailing: edit
                    ? IconButton(
                        tooltip: 'Cambiar nombre',
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        onPressed: () => _rename(zone),
                      )
                    : null),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                for (final amount in _presets)
                  AdminPillChoice(
                    label: _extra(amount),
                    selected: zone.amount == amount,
                    dotColor: _fills[_level(amount)],
                    onSelected: (_) {
                      if (edit) _change(() => zone.amount = amount);
                    },
                  ),
                AdminPillChoice(
                  label: _presets.contains(zone.amount) ? 'Otro monto' : _extra(zone.amount),
                  selected: !_presets.contains(zone.amount),
                  onSelected: (_) {
                    if (edit) _otherAmount(zone);
                  },
                ),
              ]),
            ),
          ] else
            _heading('${current.zones.length} ${current.zones.length == 1 ? 'zona' : 'zonas'} de ${_slotLabel(current)}',
                'Toca una zona para cambiar su monto o su forma.'),
        ],
        _map(current, drawn),
        const SizedBox(height: 12),
        if (current != null && widget.canEdit)
          AdminSmallButtons(
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              if (drawing != null) ...[
                FilledButton(
                    onPressed: edit && drawing!.length >= 3 ? _finishDrawing : null, child: const Text('Listo')),
                OutlinedButton(
                    onPressed: drawing!.isEmpty
                        ? null
                        : () => setState(() => drawing = drawing!.sublist(0, drawing!.length - 1)),
                    child: const Text('Deshacer punto')),
                TextButton(onPressed: () => setState(() => drawing = null), child: const Text('Cancelar')),
              ] else if (zone != null) ...[
                FilledButton(onPressed: () => setState(() => selected = null), child: const Text('Terminar')),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                      foregroundColor: svRed, side: const BorderSide(color: Color(0xFFFECDCA))),
                  onPressed: edit
                      ? () => _change(() {
                            current.zones.removeAt(selected!);
                            selected = null;
                          })
                      : null,
                  child: const Text('Borrar zona'),
                ),
              ] else ...[
                FilledButton.icon(
                    onPressed: edit ? _startDrawing : null,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Dibujar zona')),
                OutlinedButton(
                    onPressed: edit && slots.length > 1 ? _copyPrevious : null,
                    child: const Text('Copiar del horario anterior')),
              ],
            ]),
          ),
        if (dirty) const SvNote('Tienes cambios sin guardar.', svAmber, Icons.edit_note_rounded),
        if (saveError != null) ...[
          SvNote(friendlyError(saveError), svRed, Icons.error_outline_rounded),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _fetch,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Recargar (se pierde lo no guardado)'),
            ),
          ),
        ],
        if (!editing && widget.canEdit)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: busy ? null : _save,
                icon: const Icon(Icons.save_outlined, size: 18),
                label: const Text('Guardar'),
              ),
            ),
          ),
      ],
    );
  }

  Widget _map(_Slot? current, Set<String>? drawn) {
    final phone = adminNarrow(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: phone ? 330 : 380,
        child: FlutterMap(
          key: ValueKey('extras-map-${widget.zoneId}'),
          options: MapOptions(
            initialCenter: grid.center('0,0'),
            initialZoom: phone ? 13.5 : 14,
            // Sin doble toque: cada toque marca al instante.
            interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate & ~InteractiveFlag.doubleTapZoom),
            onTap: (_, point) {
              if (current != null) _tapCell(grid.cellAt(point));
            },
          ),
          children: [
            widget.tiles ??
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.express.delivery.admin',
                ),
            if (current != null) ..._zoneLayers(current, drawn),
            const AdminMapAttribution(),
          ],
        ),
      ),
    );
  }

  List<Widget> _zoneLayers(_Slot current, Set<String>? drawn) {
    final editing = drawing != null || selected != null;
    Polygon cell(String key, Color fill, Color line, double width) =>
        Polygon(points: grid.vertices(key), color: fill, borderColor: line, borderStrokeWidth: width);
    final taken = {for (final z in current.zones) ...z.cells, ...?drawn};
    final points = [for (final k in drawing ?? const <String>[]) grid.center(k)];
    return [
      // La rejilla vacía, solo al dibujar o editar y solo lo que está a la vista.
      if (editing)
        Builder(builder: (context) {
          final camera = MapCamera.of(context), view = camera.visibleBounds;
          final empty = camera.zoom < 13
              ? null
              : grid.cellsWithin(view.south, view.west, view.north, view.east, limit: 1800);
          if (empty == null) {
            return const Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: EdgeInsets.all(8),
                child: AdminStatusPill(label: 'Acerca el mapa para ver los cuadritos', color: svGray),
              ),
            );
          }
          return PolygonLayer(polygons: [
            for (final k in empty)
              if (!taken.contains(k)) cell(k, const Color(0x40FFFFFF), const Color(0xFF94A3B8), .7),
          ]);
        }),
      PolygonLayer(polygons: [
        for (final (i, z) in current.zones.indexed)
          for (final k in z.cells)
            cell(k, _fills[_level(z.amount)].withValues(alpha: editing && i != selected ? .4 : .75), Colors.white, 1.4),
        for (final k in drawn ?? const <String>{})
          cell(k, const Color(0xFFF59E0B).withValues(alpha: .55), Colors.white, 1.4),
      ]),
      PolylineLayer(polylines: [
        for (final (i, z) in current.zones.indexed)
          for (final edge in grid.outline(z.cells))
            Polyline(
                points: edge,
                color: i == selected ? adminUiInk : _lines[_level(z.amount)],
                strokeWidth: i == selected ? 3.5 : 2.2),
        if (points.length > 1)
          Polyline(
              points: [...points, if (points.length > 2) points.first],
              color: adminUiInk,
              strokeWidth: 2.5,
              pattern: StrokePattern.dashed(segments: const [6, 5])),
      ]),
      if (points.isNotEmpty)
        MarkerLayer(markers: [
          for (final p in points)
            Marker(
              point: p,
              width: 15,
              height: 15,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                      color: adminUiInk, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2.5)),
                ),
              ),
            ),
        ]),
      if (drawing == null)
        MarkerLayer(markers: [
          for (final (i, z) in current.zones.indexed)
            if (z.cells.isNotEmpty)
              Marker(
                point: grid.middle(z.cells),
                width: currency == 'BOB' ? 66 : 92,
                height: 30,
                child: Semantics(
                  button: true,
                  label: '${z.name}: ${_extra(z.amount)}, ${_squares(z.cells.length)}',
                  excludeSemantics: true,
                  child: GestureDetector(
                    key: ValueKey('extras-label-$i'),
                    onTap: () => _openZone(i),
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(_extra(z.amount),
                            style: const TextStyle(
                                fontSize: 13.5, fontWeight: FontWeight.w800, color: Color(0xFF0F2A5C))),
                      ),
                    ),
                  ),
                ),
              ),
        ]),
    ];
  }

  Widget _zonesCard() {
    final zones = slots.isEmpty ? const <_Zone>[] : slots[slot].zones;
    return AdminCard(title: 'Zonas de este horario', children: [
      if (zones.isEmpty)
        const Text('Ninguna zona paga adicional a esta hora.', style: TextStyle(fontSize: 12.5, color: adminUiMuted)),
      for (final (i, z) in zones.indexed)
        AdminRow(
          key: ValueKey('extras-zone-$i'),
          leading: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: _fills[_level(z.amount)], borderRadius: BorderRadius.circular(11)),
          ),
          title: z.name,
          subtitle: _squares(z.cells.length),
          value: Text(_extra(z.amount),
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: adminUiInk)),
          onTap: () => _openZone(i),
          last: i == zones.length - 1,
        ),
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
        enabled: widget.canEdit && !busy,
        keyboardType: TextInputType.number,
        onChanged: (_) => _change(() {}),
        decoration: InputDecoration(labelText: label, helperText: help),
      );

  Widget _limitsCard() => AdminCard(
        title: 'Límites',
        subtitle: 'Al llegar al tope del día, los adicionales se apagan hasta mañana.',
        children: [
          const SizedBox(height: 4),
          _limit(const ValueKey('extras-cap'), cap, 'Tope por día'),
          const SizedBox(height: 14),
          _limit(const ValueKey('extras-driver-max'), driverMax, 'Máximo por conductor al día',
              help: 'Viajes con adicional'),
        ],
      );

  Widget _daysCard() => AdminCard(title: 'Días', children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (i, name) in _dayNames.indexed)
            AdminPillChoice(
              label: name,
              selected: days.contains(i + 1),
              onSelected: (_) {
                if (widget.canEdit && !busy) _change(() => days.remove(i + 1) ? null : days.add(i + 1));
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
            child: AdminSwitch(value: value, onChanged: widget.canEdit && !busy ? (v) => _change(() => set(v)) : null),
          ),
        ]),
      );

  Widget _countsCard() => AdminCard(
        title: 'Qué cuenta',
        subtitle: 'Solo servicios a precio fijo. Los ofertados no suman adicional.',
        children: [
          _counts('Viajes a precio fijo', paysRides, (v) => paysRides = v),
          _counts('Envíos a precio fijo', paysParcels, (v) => paysParcels = v),
          const SvNote('Lo paga Express, no el pasajero. Va a la billetera del conductor y no se puede retirar.', svGray,
              Icons.account_balance_wallet_outlined),
        ],
      );
}

/// Inicio y fin de un horario, en horas o medias horas, sin cruzarse con los demás.
class _SlotDialog extends StatefulWidget {
  const _SlotDialog({this.editing, required this.others});

  final _Slot? editing;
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
          for (var m = from; m <= to; m += 30) DropdownMenuItem(value: m, child: Text(_clock(m))),
          // Un horario guardado con otros minutos se puede dejar como está.
          if (value % 30 != 0) DropdownMenuItem(value: value, child: Text(_clock(value))),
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
