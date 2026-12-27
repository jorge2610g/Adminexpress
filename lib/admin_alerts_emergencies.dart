import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import 'admin_alerts_module.dart';
import 'admin_drivers_board.dart' show driverVehicleName;
import 'admin_module_ui.dart';
import 'core/admin_map_tiles.dart';
import 'core/admin_controls.dart';
import 'admin_people_board.dart';
import 'admin_services_dialogs.dart' show SvNote;
import 'admin_services_model.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_friendly_labels.dart';
import 'core/admin_money.dart';
import 'core/admin_ui.dart';
import 'core/admin_zone_clock.dart';

// Emergencias SOS abiertas: cada una con su gente, su viaje y el punto en el mapa.

String _text(Object? value, String fallback) {
  final text = svText(value).trim();
  return text.isEmpty ? fallback : text;
}

Map<String, dynamic> _map(Object? value) => value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

double? _toDouble(Object? value) => value == null ? null : double.tryParse(value.toString());

String _date(Object? raw) {
  final d = zoneParse(raw);
  if (d == null) return '—';
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year} · ${two(d.hour)}:${two(d.minute)}';
}

String _ago(Object? raw) {
  final at = zoneParse(raw);
  if (at == null) return '';
  final minutes = zoneNow().difference(at).inMinutes;
  if (minutes < 1) return 'ahora';
  if (minutes < 60) return 'hace $minutes min';
  if (minutes < 60 * 24) return 'hace ${minutes ~/ 60} h';
  return _date(raw);
}

/// «Viaje en moto», «Envío» o nada si la alerta no tiene viaje.
/// Un viaje «sin destino» es el único que llega sin destino.
String _noDestination(Map<String, dynamic> trip) =>
    trip.containsKey('destination') && trip['destination'] == null ? rideNoDestination : '—';

String emergencyService(Map<String, dynamic> detail) {
  final trip = _map(detail['trip']);
  if (trip.isNotEmpty) {
    final vehicle = driverVehicleName(trip['category']);
    return const {'Moto', 'Auto', 'XL'}.contains(vehicle) ? 'Viaje en ${vehicle.toLowerCase()}' : 'Viaje';
  }
  return _map(detail['delivery']).isEmpty ? '' : 'Envío';
}

Future<void> openEmergencyMap(BuildContext context, double lat, double lng) async {
  final uri = Uri.parse('https://www.google.com/maps?q=$lat,$lng');
  var opened = false;
  try {
    opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    opened = false;
  }
  if (!opened && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No se pudo abrir el mapa.')));
  }
}

/// Pestaña «Emergencias». La lista la trae [AdminAlertsFrame].
class AdminEmergenciesTab extends StatefulWidget {
  final Future<Map<String, dynamic>> Function(String id) loadDetail;
  final Future<bool> Function(String id) onResolve;
  final void Function(String id) onOpen;
  final bool canResolve;

  /// Escribir por Soporte; `null` si la cuenta no puede.
  final void Function(String userId, String name)? onChat;

  const AdminEmergenciesTab({
    super.key,
    required this.loadDetail,
    required this.onResolve,
    required this.onOpen,
    required this.canResolve,
    this.onChat,
  });

  @override
  State<AdminEmergenciesTab> createState() => _AdminEmergenciesTabState();
}

class _AdminEmergenciesTabState extends State<AdminEmergenciesTab> {
  final _details = <String, Map<String, dynamic>>{};
  final _errors = <String>{};
  final _asked = <String, int>{};
  final _resolving = <String>{};
  List<Map<String, dynamic>>? _rows;

  /// Al abrir y con cada refresco de la lista se vuelve a pedir cada detalle.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final rows = AdminAlertsFeed.of(context).rows;
    if (identical(rows, _rows)) return;
    _rows = rows;
    final ids = {for (final row in rows ?? const <Map<String, dynamic>>[]) svText(row['id'])};
    _details.removeWhere((id, _) => !ids.contains(id));
    _errors.removeWhere((id) => !ids.contains(id));
    ids.forEach(_load);
  }

  /// Lo anterior se sigue viendo mientras llega lo nuevo; una respuesta vieja se descarta.
  Future<void> _load(String id) async {
    final ask = _asked[id] = (_asked[id] ?? 0) + 1;
    try {
      final detail = await widget.loadDetail(id);
      if (!mounted || _asked[id] != ask) return;
      setState(() {
        _details[id] = detail;
        _errors.remove(id);
      });
    } catch (_) {
      if (!mounted || _asked[id] != ask) return;
      setState(() => _errors.add(id));
    }
  }

  Future<void> _resolve(String id) async {
    setState(() => _resolving.add(id));
    await widget.onResolve(id);
    if (mounted) setState(() => _resolving.remove(id));
  }

  @override
  Widget build(BuildContext context) {
    final feed = AdminAlertsFeed.of(context);
    final rows = feed.rows;
    return AdminModulePage(children: [
      if (rows == null && feed.error != null)
        AdminCard(children: [
          SvNote(friendlyError(feed.error), svRed, Icons.cloud_off_rounded),
          Center(child: TextButton(onPressed: feed.retry, child: const Text('Reintentar'))),
        ])
      else if (rows == null)
        const AdminCard(children: [PeopleSkeleton()])
      else if (rows.isEmpty)
        const AdminCard(children: [PeopleEmpty('No hay emergencias.', icon: Icons.task_alt_rounded)])
      else
        for (final row in rows) _card(row),
    ]);
  }

  Widget _card(Map<String, dynamic> row) {
    final id = svText(row['id']);
    return Builder(
      key: ValueKey('sos-$id'),
      builder: (context) {
        final detail = _details[id] ?? const <String, dynamic>{};
        final failed = !_details.containsKey(id) && _errors.contains(id);
        final passenger = _map(detail['passenger']), driver = _map(detail['driver']);
        final trip = _map(detail['trip']), delivery = _map(detail['delivery']);
        final ride = trip.isNotEmpty ? trip : delivery;
        final name = _text(passenger['name'], _text(row['user_name'], 'Usuario Express'));
        final service = emergencyService(detail);
        final driverName = _text(driver['name'], '');
        final subtitle = [
          if (service.isNotEmpty) driverName.isEmpty ? service : '$service con $driverName',
          _ago(row['created_at']),
        ].where((e) => e.isNotEmpty).join(' · ');
        final phone = _text(passenger['phone'], ''), driverPhone = _text(driver['phone'], '');
        final lat = _toDouble(row['latitude']), lng = _toDouble(row['longitude']);
        final located = lat != null && lng != null;
        final contact = <Widget>[
          if (personPhoneDigits(phone).isNotEmpty) ...[
            IconButton(tooltip: 'Llamar a $name', onPressed: () => callPerson(phone), icon: const Icon(Icons.call_outlined, size: 20, color: svBlue)),
            IconButton(tooltip: 'WhatsApp a $name', onPressed: () => openPersonWhatsApp(phone), icon: const Icon(Icons.chat_outlined, size: 20, color: svGreen)),
          ],
          if (widget.onChat != null && svText(passenger['id']).isNotEmpty)
            IconButton(
                tooltip: 'Escribir por Soporte a $name',
                onPressed: () => widget.onChat!(svText(passenger['id']), name),
                icon: const Icon(Icons.support_agent_rounded, size: 20, color: svBlue)),
        ];
        final info = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (failed) ...[
            const Text('No se pudo cargar el detalle de la alerta.', style: TextStyle(fontWeight: FontWeight.w800)),
            TextButton(
                onPressed: () {
                  setState(() => _errors.remove(id));
                  _load(id);
                },
                child: const Text('Reintentar')),
          ] else if (!_details.containsKey(id))
            const LinearProgressIndicator()
          else
            AdminInfoGrid([
              ('Desde', ride.isEmpty ? '' : friendlyAddress(_text(ride['origin'], '—'))),
              ('Hasta', ride.isEmpty ? '' : friendlyAddress(_text(ride['destination'], _noDestination(trip)))),
              ('Conductor', driverName.isEmpty ? 'Sin conductor asignado' : driverName),
              ('Vehículo', [_text(driver['vehicle'], ''), _text(driver['plate'], '')].where((e) => e.isNotEmpty).join(' · ')),
            ]),
          const SizedBox(height: 12),
          AdminSmallButtons(child: Wrap(spacing: 8, runSpacing: 8, children: [
            if (personPhoneDigits(driverPhone).isNotEmpty)
              OutlinedButton.icon(onPressed: () => callPerson(driverPhone), icon: const Icon(Icons.call_outlined, size: 18), label: const Text('Llamar al conductor')),
            if (located)
              OutlinedButton.icon(onPressed: () => openEmergencyMap(context, lat, lng), icon: const Icon(Icons.map_outlined, size: 18), label: const Text('Abrir en Google Maps')),
            OutlinedButton.icon(onPressed: () => widget.onOpen(id), icon: const Icon(Icons.visibility_outlined, size: 18), label: const Text('Ver todo')),
          ])),
        ]);
        final map = ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: 170,
            child: !located
                ? const ColoredBox(color: Color(0xFFF1F5F9), child: Center(child: Text('Sin ubicación enviada', style: TextStyle(color: svGray))))
                : FlutterMap(
                    options: MapOptions(initialCenter: LatLng(lat, lng), initialZoom: 15),
                    children: [
                      const AdminMapTiles(),
                      MarkerLayer(markers: [
                        Marker(
                            point: LatLng(lat, lng),
                            width: 36,
                            height: 36,
                            child: Container(
                              decoration: BoxDecoration(color: svRed, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3)),
                              child: const Icon(Icons.sos_rounded, size: 18, color: Colors.white),
                            )),
                      ]),
                      const AdminMapAttribution(),
                    ],
                  ),
          ),
        );
        return AdminCard(outline: svRed, children: [
          LayoutBuilder(builder: (_, box) {
            final wide = box.maxWidth >= 640;
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                const Icon(Icons.sos_rounded, size: 30, color: svRed),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: adminUiInk)),
                    Text(subtitle, style: const TextStyle(fontSize: 12.5, color: adminUiMuted)),
                  ]),
                ),
                ...contact,
              ]),
              const SizedBox(height: 12),
              if (wide)
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: map),
                  const SizedBox(width: 14),
                  Expanded(child: info),
                ])
              else ...[map, const SizedBox(height: 10), info],
              if (widget.canResolve) ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _resolving.contains(id) ? null : () => _resolve(id),
                  icon: const Icon(Icons.check_circle_outline_rounded),
                  label: const Text('Resolver emergencia'),
                ),
              ],
            ]);
          }),
        ]);
      },
    );
  }
}

/// Detalle de una alerta SOS. En pantallas de 900 px o más, pasajero a la
/// izquierda y conductor a la derecha; en pantallas pequeñas se apilan con el
/// pasajero primero. Solo muestra datos de admin_emergency_detail_v1 y no guarda
/// nada. «Resolver» llama admin_resolve_emergency_v3.
class AdminEmergencyDetailDialog extends StatefulWidget {
  final Future<Map<String, dynamic>> Function() loadDetail;
  final bool canResolve;
  final Future<bool> Function() onResolve;

  const AdminEmergencyDetailDialog({
    super.key,
    required this.loadDetail,
    required this.canResolve,
    required this.onResolve,
  });

  @override
  State<AdminEmergencyDetailDialog> createState() => _AdminEmergencyDetailDialogState();
}

class _AdminEmergencyDetailDialogState extends State<AdminEmergencyDetailDialog> {
  late Future<Map<String, dynamic>> _future;
  bool _resolving = false;

  @override
  void initState() {
    super.initState();
    _future = widget.loadDetail();
  }

  void _retry() => setState(() {
        _future = widget.loadDetail();
      });

  Future<void> _resolve() async {
    setState(() => _resolving = true);
    final ok = await widget.onResolve();
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
    } else {
      setState(() => _resolving = false);
    }
  }

  Future<void> _copyPhone(String phone) async {
    await Clipboard.setData(ClipboardData(text: phone));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Teléfono copiado.')));
  }

  String _tripStatus(String raw) => raw == 'emergency' ? 'En emergencia' : friendlyStatus(raw);

  /// Tarjeta de una persona o de una sección del detalle (`.sec`).
  Widget _panel(String title, IconData icon, List<Widget> rows) => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: adminUiLine)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, size: 18, color: adminUiBlue),
            const SizedBox(width: 8),
            Text(title, style: const TextStyle(fontSize: 13.5, color: adminUiInk, fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 10),
          ...rows,
        ]),
      );

  /// Datos en columnas, con la etiqueta arriba (`.ig`): 3 en la computadora, 2 en el teléfono.
  Widget _grid(List<(String, String)> items) => LayoutBuilder(builder: (context, box) {
        final columns = box.maxWidth < 450 ? 2 : 3;
        final width = ((box.maxWidth - 14.0 * (columns - 1)) / columns).floorToDouble();
        return Wrap(spacing: 14, runSpacing: 11, children: [
          for (final (label, value) in items)
            SizedBox(
              width: width,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: const TextStyle(fontSize: 11, color: adminUiMuted)),
                Text(value, style: const TextStyle(fontSize: 13, color: adminUiInk, fontWeight: FontWeight.w800)),
              ]),
            ),
        ]);
      });

  Widget _copyLink(String phone) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: TextButton.icon(
            onPressed: () => _copyPhone(phone),
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('Copiar teléfono')),
      );

  Widget _errorBlock(Object? error) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('No se pudo cargar el detalle de la alerta.', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(error == null ? 'La consulta no devolvió datos.' : friendlyError(error)),
          const SizedBox(height: 12),
          OutlinedButton.icon(onPressed: _retry, icon: const Icon(Icons.refresh_rounded), label: const Text('Reintentar')),
        ],
      );

  Widget _body(Map<String, dynamic> detail) {
    final emergency = _map(detail['emergency']);
    final passenger = _map(detail['passenger']);
    final driver = _map(detail['driver']);
    final trip = _map(detail['trip']);
    final delivery = _map(detail['delivery']);
    if (emergency.isEmpty) return _errorBlock(null);

    final lat = _toDouble(emergency['latitude']);
    final lng = _toDouble(emergency['longitude']);
    final passengerPhone = _text(passenger['phone'], '');
    final driverPhone = _text(driver['phone'], '');
    final samePhone = passengerPhone.isNotEmpty && passengerPhone == driverPhone;
    final vehicleType = _text(driver['vehicle_type'], '');
    final rating = _text(driver['rating'], '');

    final sections = <Widget>[
      _panel('Pasajero', Icons.person_outline_rounded, [
        _grid([
          ('Nombre', _text(passenger['name'], 'Usuario Express')),
          ('Teléfono', passengerPhone.isEmpty ? 'Sin teléfono' : passengerPhone),
          ('Correo', _text(passenger['email'], 'Sin correo registrado')),
          ('Zona', _text(emergency['zone_name'], 'Sin zona')),
          ('Estado de cuenta', friendlyStatus(_text(passenger['account_status'], 'Sin dato'))),
        ]),
        if (passengerPhone.isNotEmpty) _copyLink(passengerPhone),
      ]),
      _panel('Conductor', Icons.drive_eta_outlined, [
        if (driver.isEmpty)
          _grid(const [('Asignado', 'Sin conductor asignado')])
        else ...[
          _grid([
            ('Nombre', _text(driver['name'], 'Sin nombre')),
            ('Teléfono', driverPhone.isEmpty ? 'Sin teléfono' : driverPhone),
            ('Vehículo', [if (vehicleType.isNotEmpty) driverVehicleName(vehicleType), _text(driver['vehicle'], vehicleType.isEmpty ? 'No registrado' : '')].where((e) => e.isNotEmpty).join(' · ')),
            ('Placa', _text(driver['plate'], 'No registrada')),
            ('Calificación', rating.isEmpty ? 'Sin calificación' : '${rating.replaceAll('.', ',')} / 5'),
            ('Conexión', friendlyStatus(_text(driver['online_status'], 'Sin dato'))),
            ('Correo', _text(driver['email'], 'Sin correo registrado')),
            ('Estado de cuenta', friendlyStatus(_text(driver['account_status'], 'Sin dato'))),
          ]),
          if (driverPhone.isNotEmpty) _copyLink(driverPhone),
        ],
      ]),
      if (trip.isNotEmpty)
        _panel('Viaje', Icons.route_outlined, [
          _grid([
            ('Estado', _tripStatus(_text(trip['status'], 'Sin estado'))),
            ('Servicio', trip['category'] == null ? '—' : friendlyService(_text(trip['category'], ''))),
            ('Origen', friendlyAddress(_text(trip['origin'], '—'))),
            ('Destino', friendlyAddress(_text(trip['destination'], _noDestination(trip)))),
            ('Tarifa final',
                trip['final_fare'] != null
                    ? adminMoney(trip['final_fare'], _text(trip['currency'], ''))
                    : _noDestination(trip) == rideNoDestination ? rideNoPrice(mode: 'agreed') : 'Sin tarifa final'),
          ]),
        ])
      else if (delivery.isNotEmpty)
        _panel('Envío', Icons.local_shipping_outlined, [
          _grid([
            ('Estado', friendlyStatus(_text(delivery['status'], 'Sin estado'))),
            ('Origen', friendlyAddress(_text(delivery['origin'], '—'))),
            ('Destino', friendlyAddress(_text(delivery['destination'], '—'))),
            ('Paquete', friendlyPackage(_text(delivery['package_type'], ''))),
            ('Tarifa', delivery['fare'] == null ? 'Sin tarifa' : adminMoney(delivery['fare'], _text(delivery['currency'], ''))),
          ]),
        ])
      else
        _panel('Viaje o envío', Icons.info_outline_rounded, [_grid(const [('Asociado', 'Sin viaje asociado')])]),
      _panel('Alerta', Icons.sos_rounded, [
        _grid([
          ('Hora', _date(emergency['created_at'])),
          ('Estado', friendlyStatus(_text(emergency['status'], 'Sin estado'))),
        ]),
      ]),
      _panel('Ubicación', Icons.place_outlined, [
        if (lat != null && lng != null) ...[
          _grid([('Coordenadas', '${lat.toStringAsFixed(6)}, ${lng.toStringAsFixed(6)}')]),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => openEmergencyMap(context, lat, lng),
            icon: const Icon(Icons.map_outlined),
            label: const Text('Abrir en mapa'),
          ),
        ] else
          _grid(const [('Ubicación', 'Sin ubicación enviada')]),
      ]),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (samePhone)
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: Text('Mismo teléfono en ambas cuentas: revisa la cuenta de prueba.',
                style: TextStyle(color: Color(0xFFB54708), fontSize: 12, fontWeight: FontWeight.w800)),
          ),
        for (var i = 0; i < sections.length; i++) ...[if (i > 0) const SizedBox(height: 12), sections[i]],
      ],
    );
  }

  @override
  Widget build(BuildContext context) => AdminWindow(
        title: 'Detalle de alerta SOS',
        width: 700,
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cerrar')),
          if (widget.canResolve)
            FilledButton.icon(
              onPressed: _resolving ? null : _resolve,
              icon: const Icon(Icons.check_circle_outline_rounded),
              label: const Text('Resolver'),
            ),
        ],
        child: FutureBuilder<Map<String, dynamic>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const SizedBox(height: 160, child: Center(child: CircularProgressIndicator()));
            }
            if (snapshot.hasError) return _errorBlock(snapshot.error);
            final detail = snapshot.data ?? const <String, dynamic>{};
            if (detail.isEmpty) return _errorBlock(null);
            return _body(detail);
          },
        ),
      );
}
