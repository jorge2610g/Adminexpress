part of 'admin_cities_page.dart';

IconData _riskIcon(Object? type) =>
    type == 'safe' ? Icons.verified_user_outlined : Icons.warning_amber_rounded;

String _currencyName(Object? code) => switch ('${code ?? ''}') {
      'CLP' => 'pesos',
      'BOB' => 'bolivianos',
      '' => '—',
      final other => other,
    };

String _coverageText(Map<String, dynamic> zone) {
  final radius = zone['radius_km'];
  return switch (zone['coverage_mode']) {
    'polygon' => 'Zona dibujada',
    'radius' when radius is num => 'Radio de ${radius == radius.roundToDouble() ? radius.round() : radius} km',
    _ => adminZoneCoverageSummary(zone),
  };
}

LatLng? _point(Object? lat, Object? lng) {
  final y = _double(lat), x = _double(lng);
  return y == null || x == null ? null : LatLng(y, x);
}

/// Mapa fijo, sin gestos: solo para reconocer el sector.
class _MiniMap extends StatelessWidget {
  const _MiniMap({required this.height, this.center, this.radiusKm, this.polygons = const [], this.marks = const []});

  final double height;
  final LatLng? center;
  final double? radiusKm;
  final List<(List<LatLng>, Color)> polygons;

  /// Ícono en el centro de cada zona de riesgo.
  final List<(List<LatLng>, IconData, Color)> marks;

  CameraFit? _fit(LatLng at, List<(List<LatLng>, Color)> shapes) {
    const distance = Distance();
    final points = [
      for (final s in shapes) ...s.$1,
      if (radiusKm != null)
        for (final bearing in const [0, 90, 180, 270]) distance.offset(at, radiusKm! * 1000, bearing),
    ];
    return points.isEmpty ? null : CameraFit.coordinates(coordinates: points, padding: const EdgeInsets.all(10));
  }

  @override
  Widget build(BuildContext context) {
    final shapes = [
      for (final p in polygons)
        if (p.$1.length >= 3) p
    ];
    final at = center ?? (shapes.isEmpty ? null : shapes.first.$1.first);
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: height,
        child: at == null
            ? const ColoredBox(color: Color(0xFFF1F5F9), child: Center(child: Text('Sin ubicación')))
            : FlutterMap(
                // La zona dibujada llega después: al cambiar se vuelve a encuadrar.
                key: ValueKey((shapes.length, radiusKm)),
                options: MapOptions(
                  initialCenter: at,
                  initialZoom: 11,
                  initialCameraFit: _fit(at, shapes),
                  interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
                ),
                children: [
                  const AdminMapTiles(),
                  if (radiusKm != null)
                    CircleLayer(circles: [
                      CircleMarker(
                        point: at,
                        radius: radiusKm! * 1000,
                        useRadiusInMeter: true,
                        color: const Color(0x262563EB),
                        borderColor: const Color(0xFF2563EB),
                        borderStrokeWidth: 2,
                      ),
                    ]),
                  PolygonLayer(polygons: [
                    for (final s in shapes)
                      Polygon(
                          points: s.$1, color: s.$2.withValues(alpha: .15), borderColor: s.$2, borderStrokeWidth: 2),
                  ]),
                  if (marks.isNotEmpty)
                    MarkerLayer(markers: [
                      for (final m in marks)
                        if (m.$1.length >= 3)
                          Marker(
                            point: LatLng(
                              m.$1.fold(0.0, (sum, p) => sum + p.latitude) / m.$1.length,
                              m.$1.fold(0.0, (sum, p) => sum + p.longitude) / m.$1.length,
                            ),
                            width: 32,
                            height: 32,
                            child: Container(
                              decoration: BoxDecoration(
                                  color: m.$3, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                              child: Icon(m.$2, size: 17, color: Colors.white),
                            ),
                          ),
                    ]),
                  const AdminMapAttribution(),
                ],
              ),
      ),
    );
  }
}

class _CitiesTab extends StatelessWidget {
  const _CitiesTab({
    super.key,
    required this.zones,
    required this.countries,
    required this.channel,
    required this.servicesChannel,
    required this.onRefresh,
    required this.onEdit,
    required this.onPayments,
    required this.onPartners,
    required this.onCountries,
    required this.access,
  });

  final AdminCityAccess access;
  final List<Map<String, dynamic>> zones, countries;
  final String channel, servicesChannel;
  final Future<void> Function() onRefresh;
  final void Function(Map<String, dynamic>) onEdit, onPayments, onPartners;
  final VoidCallback onCountries;

  @override
  Widget build(BuildContext context) {
    final names = [
      for (final c in countries)
        if (c['active'] != false) '${c['name'] ?? c['country_code']}'
    ];
    return AdminModulePage(onRefresh: onRefresh, children: [
      if (zones.isEmpty) const _Empty(text: 'No hay ciudades configuradas.'),
      LayoutBuilder(builder: (_, box) {
        final columns = box.maxWidth >= 760 ? 2 : 1;
        final width = (box.maxWidth - 14 * (columns - 1)) / columns;
        return Wrap(spacing: 14, children: [
          for (final zone in zones)
            SizedBox(
              width: width,
              child: _CityCard(
                zone: zone,
                channel: channel,
                servicesChannel: servicesChannel,
                onEdit: () => onEdit(zone),
                onPayments: () => onPayments(zone),
                onPartners: () => onPartners(zone),
                access: access,
              ),
            ),
        ]);
      }),
      if (!access.operator) AdminCard(children: [
        AdminRow(
          icon: Icons.public_rounded,
          title: 'Países',
          subtitle:
              names.length < 2 ? names.join() : '${names.sublist(0, names.length - 1).join(', ')} y ${names.last}',
          onTap: onCountries,
          last: true,
        ),
      ]),
    ]);
  }
}

class _CityCard extends StatefulWidget {
  const _CityCard({
    required this.zone,
    required this.channel,
    required this.servicesChannel,
    required this.onEdit,
    required this.onPayments,
    required this.onPartners,
    required this.access,
  });

  final AdminCityAccess access;
  final Map<String, dynamic> zone;
  final String channel, servicesChannel;
  final VoidCallback onEdit, onPayments, onPartners;

  @override
  State<_CityCard> createState() => _CityCardState();
}

class _CityCardState extends State<_CityCard> {
  // Cada dato se pide por separado: si uno falla se muestra «—», no se inventa.
  List<(String, bool)>? services;
  String? payments;
  int? partners;
  List<LatLng> polygon = const [];

  Map<String, dynamic> get zone => widget.zone;
  AdminEnvironmentStore get _environment => AdminEnvironmentStore(widget.channel);

  @override
  void initState() {
    super.initState();
    _services();
    _payments();
    _partners();
    _coverage();
  }

  Future<void> _try<T>(Future<T> Function() load, void Function(T) apply) async {
    try {
      final value = await load();
      if (mounted) setState(() => apply(value));
    } catch (_) {}
  }

  Future<void> _services() => _try(() async {
        final rows = _list(await supabase.rpc('admin_zone_service_list_env_v1',
            params: {'p_zone_id': zone['id'], 'p_channel': widget.servicesChannel}));
        bool on(List<String> keys) => rows.any((s) => keys.contains(s['service_key']) && zonePassengerServiceActive(s));
        final order = (widget.servicesChannel == 'preview'
            ? zone['passenger_landing_order_preview'] ?? zone['passenger_landing_order']
            : zone['passenger_landing_order']);
        var market = order is List && order.contains('market');
        // Con Market cerrado o sin locales visibles la app no muestra lo activo.
        ({bool channelEnabled, bool hasVisibleMerchants})? ready;
        try {
          ready = zoneMarketOpenReadiness(await supabase.rpc('admin_zone_market_open_v1',
              params: {'p_zone_id': zone['id'], 'p_channel': widget.servicesChannel}));
        } catch (_) {}
        if (ready == null) {
          try {
            ready = zoneMarketReadiness(
                await supabase.rpc('admin_marketplace_state_scoped',
                    params: {'p_country_code': '${zone['country_code'] ?? ''}', 'p_zone_id': zone['id']}),
                widget.servicesChannel);
          } catch (_) {}
        }
        if (ready != null) market = market && ready.channelEnabled && ready.hasVisibleMerchants;
        final modules = <String, String>{};
        try {
          for (final m in _list(await supabase.rpc('admin_zone_market_modules_v1',
              params: {'p_zone_id': zone['id'], 'p_channel': widget.servicesChannel}))) {
            modules['${m['module_key']}'] = '${m['state']}';
          }
        } catch (_) {}
        return <(String, bool)>[
          // Lo que no está en el inicio no se ve en la app.
          if ((order is! List || order.contains('ride')) && on(zonePassengerRideServiceKeys)) ('Viajes', false),
          if ((order is! List || order.contains('delivery')) && on(zonePassengerParcelServiceKeys)) ('Envíos', false),
          // Activo sin Market abierto no se ve en la app; «Muy pronto» sí.
          for (final (key, label) in const [('restaurants', 'Restaurante'), ('markets', 'Súper')])
            if (modules[key] == 'coming_soon')
              (label, true)
            else if (market && (modules[key] ?? 'active') == 'active')
              (label, false),
        ];
      }, (v) => services = v);

  Future<void> _payments() => _try(() async {
        final rows = _environment.isPreview
            ? (await _environment.previewList('zone_payment_methods'))
                .where((r) => '${r['zone_id']}' == '${zone['id']}')
                .toList()
            : _list(await supabase.rpc('admin_zone_payment_methods', params: {'p_zone_id': zone['id']}));
        final catalog = _list(await supabase.rpc('admin_payment_method_catalog_list'));
        final names = [
          for (final r in rows)
            if (r['enabled'] != false)
              '${catalog.where((c) => c['provider_key'] == r['provider_key']).firstOrNull?['display_name'] ?? r['display_name'] ?? r['provider_key']}',
        ];
        return names.isEmpty ? 'Ninguno' : names.join(', ');
      }, (v) => payments = v);

  Future<void> _partners() => _try(() async {
        return _environment.isPreview
            ? (await _environment.previewList('partners')).where((r) => '${r['zone_id']}' == '${zone['id']}').length
            : _list(await supabase.rpc('admin_partner_list', params: {'p_zone_id': zone['id']})).length;
      }, (v) => partners = v);

  Future<void> _coverage() async {
    if (zone['coverage_mode'] != 'polygon') return;
    await _try(() async {
      if (_environment.isPreview) return adminCoveragePoints(zone['polygon']);
      final raw =
          await supabase.rpc('admin_zone_coverage_get', params: {'p_zone_id': zone['id'], 'p_channel': widget.channel});
      return adminCoveragePoints(raw is Map ? raw['polygon'] : null);
    }, (v) => polygon = v);
  }

  @override
  Widget build(BuildContext context) {
    final open = zone['active'] != false && zone['country_active'] != false;
    final byRadius = zone['coverage_mode'] == 'radius';
    return AdminCard(children: [
      Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${zone['name'] ?? 'Ciudad'}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            Text('${zone['country'] ?? '—'} · ${_currencyName(zone['currency_code'])}',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _muted)),
          ]),
        ),
        SvChip(
          zone['country_active'] == false
              ? 'País apagado'
              : open
                  ? 'Abierta'
                  : 'Cerrada',
          open ? svGreen : svGray,
        ),
        if (!widget.access.operator || widget.access.editCity || widget.access.viewPartners)
          AdminRowMenu([
            if (widget.access.editCity)
              PeopleAction(Icons.edit_outlined, widget.access.operator ? 'Servicios y barra' : 'Editar todo', widget.onEdit),
            // El operador ve los nombres en la tarjeta; cambiarlos es del principal.
            if (!widget.access.operator)
              PeopleAction(Icons.payments_outlined, 'Formas de pago', widget.onPayments),
            if (widget.access.viewPartners)
              PeopleAction(Icons.groups_2_outlined, 'Sindicatos y aliados', widget.onPartners),
          ]),
      ]),
      const SizedBox(height: 12),
      _MiniMap(
        height: 130,
        center: _point(zone['center_latitude'], zone['center_longitude']),
        radiusKm: byRadius ? _double(zone['radius_km']) : null,
        polygons: [(polygon, _blue)],
      ),
      const SizedBox(height: 12),
      if (services != null && services!.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (label, soon) in services!)
              SvChip(soon ? '$label · muy pronto' : label, soon ? svAmber : svGreen),
          ]),
        ),
      AdminInfoGrid([
        ('Cobertura', _coverageText(zone)),
        ('Pagos', payments ?? '—'),
        ('Conductores nuevos', zone['driver_registration_enabled'] == false ? 'Pausado' : 'Aceptando'),
        ('Aliados', partners?.toString() ?? '—'),
      ]),
      if (widget.access.editCity) ...[
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: widget.onEdit,
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: Text(widget.access.operator ? 'Servicios y barra' : 'Editar ciudad'),
          ),
        ),
      ],
    ]);
  }
}

class _RiskTab extends StatelessWidget {
  const _RiskTab({required this.rows, required this.onRefresh, required this.onEdit, required this.onToggle});

  final List<Map<String, dynamic>> rows;
  final Future<void> Function() onRefresh;
  final void Function(Map<String, dynamic>) onEdit;
  final void Function(Map<String, dynamic>, bool) onToggle;

  @override
  Widget build(BuildContext context) {
    final map = Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: _MiniMap(height: 320, polygons: [
        for (final r in rows)
          if (r['active'] == true) (adminCoveragePoints(r['polygon']), _blue),
      ], marks: [
        for (final r in rows)
          if (r['active'] == true)
            (adminCoveragePoints(r['polygon']), _riskIcon(r['zone_type']), _securityTone(r['zone_type']?.toString())),
      ]),
    );
    final list = AdminCard(children: [
      if (rows.isEmpty) const _Empty(text: 'Todavía no hay zonas de riesgo.'),
      for (final r in rows)
        AdminRow(
          icon: _riskIcon(r['zone_type']),
          title: '${r['name'] ?? 'Zona de seguridad'}',
          subtitle: '${_securityLabel(r['zone_type']?.toString())} · nivel ${r['severity'] ?? 3}',
          value: Row(mainAxisSize: MainAxisSize.min, children: [
            Semantics(
              label: 'Activa',
              child: AdminSwitch(value: r['active'] == true, onChanged: (v) => onToggle(r, v)),
            ),
            IconButton(
                tooltip: 'Editar', onPressed: () => onEdit(r), icon: const Icon(Icons.edit_outlined, size: 20, color: svInk)),
          ]),
          onTap: () => onEdit(r),
        ),
    ]);
    return AdminModulePage(onRefresh: onRefresh, children: [
      LayoutBuilder(
        builder: (_, box) => box.maxWidth < 760
            ? Column(children: [if (rows.isNotEmpty) map, list])
            : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (rows.isNotEmpty) ...[Expanded(child: map), const SizedBox(width: 14)],
                Expanded(child: list),
              ]),
      ),
    ]);
  }
}
