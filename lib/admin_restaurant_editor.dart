import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException;

import 'admin_image_upload_field.dart';
import 'admin_restaurant_panel_access.dart';
import 'admin_service_home.dart';
import 'admin_store_access.dart';
import 'business_hours.dart';
import 'core/admin_map_tiles.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_money.dart';
import 'core/admin_pasted_location.dart';
import 'core/admin_restaurant_ui.dart';
import 'core/supabase_client.dart';
import 'core/admin_controls.dart';

/// Cuerpo de la Edge Function `admin-create-app-user` para crear la cuenta de acceso
/// de un comercio (la misma función que usa el panel en Cuentas).
Map<String, dynamic> merchantAccountBody({
  required String email,
  required String merchantName,
  required String channel,
  required String? zoneId,
}) =>
    {
      'email': email.trim(),
      'full_name': merchantName.trim(),
      'account_type': 'restaurant',
      'channel': channel,
      'zone_id': zoneId,
    };

/// Editor completo de un restaurante para el administrador: datos, fotos, ubicación en el mapa,
/// horarios, tiempos y pedido mínimo, cuentas de acceso (correo, contraseña temporal) y
/// servicios y tarifas. Sirve también para crear un restaurante nuevo.
class AdminRestaurantEditorPage extends StatefulWidget {
  const AdminRestaurantEditorPage({
    super.key,
    required this.merchant,
    required this.categories,
    required this.zones,
    this.defaultZoneId,
    this.onEditServices,
    this.channel = 'production',
    this.initialCategoryKey,
    this.initialTab = 0,
    this.access = AdminStoreAccess.full,
    @visibleForTesting this.preloadedDetail,
    @visibleForTesting this.preloadedUsers,
    @visibleForTesting this.preloadedCommission,
  });

  /// Solo para pruebas: respuesta de `admin_marketplace_merchant_commission_get`
  /// ({commission_percent, is_default}); si viene, no se consulta la red para la comisión.
  final Map<String, dynamic>? preloadedCommission;

  /// Solo para pruebas: detalle ya cargado (misma forma que `admin_marketplace_merchant_detail`);
  /// si viene, no se consulta la red.
  final Map<String, dynamic>? preloadedDetail;
  final List<Map<String, dynamic>>? preloadedUsers;

  /// Pestaña de correo, contraseña y cuentas del local.
  static const accessTab = 5;

  final int initialTab;

  /// El operador no toca cuentas de acceso; sin «dinero», tampoco comisión ni transferencia.
  final AdminStoreAccess access;

  /// Categoría preseleccionada al crear un comercio nuevo (p. ej. 'markets').
  final String? initialCategoryKey;

  /// null = restaurante nuevo.
  final Map<String, dynamic>? merchant;

  /// Entorno elegido en «Mostrar datos»: la visibilidad se lee y se guarda
  /// solo en la columna de este entorno.
  final String channel;
  final List<Map<String, dynamic>> categories;
  final List<Map<String, dynamic>> zones;
  final String? defaultZoneId;
  final Future<void> Function(Map<String, dynamic> merchant)? onEditServices;

  @override
  State<AdminRestaurantEditorPage> createState() =>
      _AdminRestaurantEditorPageState();
}

class _AdminRestaurantEditorPageState extends State<AdminRestaurantEditorPage> {
  String? _id;
  Map<String, dynamic> _row = {};
  bool _loading = true;
  bool _saving = false;

  String? _zoneId;
  String _categoryKey = '';
  bool _active = true;
  bool _visible = true;
  bool _otherVisible = false;
  bool get _isPreview => widget.channel == 'preview';
  bool _sponsored = false;
  bool _openOverride = true;
  double _rating = 5;

  final _name = TextEditingController();
  final _description = TextEditingController();
  final _logo = TextEditingController();
  final _cover = TextEditingController();
  final _address = TextEditingController();
  final _search = TextEditingController();
  final _minimum = TextEditingController();
  final _etaMin = TextEditingController(text: '15');
  final _etaMax = TextEditingController(text: '40');
  final _fee = TextEditingController(text: '0');
  final _order = TextEditingController(text: '100');
  final _transfer = TextEditingController();
  final _tags = TextEditingController();
  final _map = MapController();

  LatLng? _point;
  List<({String label, double lat, double lng})> _results = const [];
  bool _searching = false;
  Map<String, List<({String from, String to})>> _hours =
      parseBusinessHours(null);
  List<Map<String, dynamic>> _users = const [];
  final _newUserEmail = TextEditingController();

  // Comisión de Express: tarjeta oculta si el servidor aún no tiene la función.
  final _commission = TextEditingController();
  bool _commissionAvailable = false;
  bool _commissionIsDefault = false;
  double? _commissionInitial;

  /// Porcentaje escrito (admite coma o punto); null si no es un número.
  double? get _commissionValue =>
      double.tryParse(_commission.text.trim().replaceAll(',', '.'));

  String? get _commissionError {
    final v = _commissionValue;
    if (v == null || v.isNaN || v < 0 || v > 100)
      return 'Escribe un porcentaje entre 0 y 100.';
    return null;
  }

  void _applyCommission(Map<String, dynamic> data) {
    final v = double.tryParse(data['commission_percent']?.toString() ?? '');
    if (v == null) return;
    _commissionInitial = v;
    _commissionIsDefault = data['is_default'] == true;
    _commission.text = _numText(v);
    if (_commission.text.isEmpty) _commission.text = '0';
    _commissionAvailable = true;
  }

  Future<void> _loadCommission() async {
    if (_id == null) return;
    try {
      final value = await supabase.rpc(
          'admin_marketplace_merchant_commission_get',
          params: {'p_merchant_id': _id});
      if (value is Map && mounted) {
        setState(() => _applyCommission(Map<String, dynamic>.from(value)));
      }
    } catch (_) {
      // La función aún no existe en el servidor: la tarjeta queda oculta.
    }
  }

  @override
  void initState() {
    super.initState();
    _id = widget.merchant?['id']?.toString();
    _zoneId = widget.merchant?['zone_id']?.toString() ?? widget.defaultZoneId;
    _categoryKey = widget.merchant?['category_key']?.toString() ??
        widget.initialCategoryKey ??
        (widget.categories.isEmpty
            ? ''
            : widget.categories.first['category_key']?.toString() ?? '');
    if (widget.preloadedDetail != null) {
      _applyDetail(widget.preloadedDetail!);
      _users = widget.preloadedUsers ?? const [];
      if (widget.preloadedCommission != null)
        _applyCommission(widget.preloadedCommission!);
      _loading = false;
    }
    for (final c in [
      _name,
      _logo,
      _cover,
      _tags,
      _etaMin,
      _etaMax,
      _fee,
      _address,
      _commission
    ]) {
      c.addListener(_onEdit);
    }
    if (widget.preloadedDetail == null) {
      _startServiceCats();
      _load();
    }
  }

  void _onEdit() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _description,
      _logo,
      _cover,
      _address,
      _search,
      _minimum,
      _etaMin,
      _etaMax,
      _fee,
      _order,
      _transfer,
      _tags,
      _newUserEmail,
      _commission
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  List<Map<String, dynamic>> _list(Object? v) => v is List
      ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : <Map<String, dynamic>>[];

  String _numText(Object? v, {int decimals = 2}) {
    final n = double.tryParse(v?.toString() ?? '');
    if (n == null) return '';
    return n.toStringAsFixed(decimals).replaceFirst(RegExp(r'\.?0+$'), '');
  }

  int? _productCount;

  // Categorías del local (etiquetas del servicio).
  List<Map<String, dynamic>> _serviceCats = const [];
  Set<String> _tagKeys = {};
  // Las etiquetas se guardan solo si el detalle las trajo o el usuario las cambió.
  bool _tagsLoaded = false;
  bool _tagsChanged = false;
  bool _catsLoading = false;
  bool _catsError = false;
  String? _catsStamp;

  /// Dispara la carga de categorías una vez por servicio y zona. No se llama
  /// desde build; los errores se reintentan solo con el botón «Reintentar».
  /// El llamador es responsable de reconstruir (setState) si hace falta.
  void _startServiceCats({bool force = false}) {
    final service = serviceForMerchantCategory(_categoryKey);
    final stamp = '$service|$_zoneId';
    if (!force && _catsStamp == stamp) return;
    _catsStamp = stamp;
    _catsLoading = true;
    _catsError = false;
    _serviceCats = const [];
    _fetchServiceCats(service, stamp);
  }

  Future<void> _fetchServiceCats(String service, String stamp) async {
    try {
      final value = await supabase.rpc(
        'admin_marketplace_list_service_categories',
        params: {'p_merchant_category_key': service, 'p_zone_id': _zoneId},
      );
      if (!mounted || _catsStamp != stamp) return;
      setState(() {
        _serviceCats = value is List
            ? value
                .whereType<Map>()
                .map((r) => Map<String, dynamic>.from(r))
                .toList()
            : const [];
        _catsLoading = false;
      });
    } catch (_) {
      if (!mounted || _catsStamp != stamp) return;
      setState(() {
        _catsLoading = false;
        _catsError = true;
      });
    }
  }

  Widget _serviceTagsBlock() {
    if (_catsLoading) return const Text('Cargando…');
    if (_catsError) {
      return Row(children: [
        const Flexible(
            child: Text('No se pudieron cargar las categorías del servicio.')),
        TextButton(
          onPressed: () => setState(() => _startServiceCats(force: true)),
          child: const Text('Reintentar'),
        ),
      ]);
    }
    if (_serviceCats.isEmpty) {
      return const Text('Este servicio aún no tiene categorías.');
    }
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (final c in _serviceCats)
        FilterChip(
          label: Text(c['name']?.toString() ?? ''),
          selected: _tagKeys.contains(c['tag_key']?.toString()),
          onSelected: (on) => setState(() {
            final k = c['tag_key']?.toString() ?? '';
            on ? _tagKeys.add(k) : _tagKeys.remove(k);
            _tagsChanged = true;
          }),
        ),
    ]);
  }

  void _applyDetail(Map<String, dynamic> detail) {
    final m = detail['merchant'] is Map
        ? Map<String, dynamic>.from(detail['merchant'] as Map)
        : Map<String, dynamic>.from(widget.merchant ?? {});
    _productCount =
        detail['products'] is List ? (detail['products'] as List).length : null;
    _row = m;
    _zoneId = m['zone_id']?.toString() ?? _zoneId;
    _categoryKey = m['category_key']?.toString() ?? _categoryKey;
    _name.text = m['name']?.toString() ?? '';
    _description.text = m['description']?.toString() ?? '';
    _logo.text = m['image_url']?.toString() ?? '';
    _cover.text = m['cover_image_url']?.toString() ?? '';
    _address.text = m['address']?.toString() ?? '';
    _minimum.text = _numText(m['minimum_order']);
    _etaMin.text = m['eta_min_minutes']?.toString() ?? '15';
    _etaMax.text = m['eta_max_minutes']?.toString() ?? '40';
    _fee.text = _numText(m['delivery_fee']);
    _order.text = m['sort_order']?.toString() ?? '100';
    _transfer.text = m['transfer_instructions']?.toString() ?? '';
    _tags.text = (m['tags'] is List ? (m['tags'] as List).join(', ') : '');
    _tagsLoaded = m['tag_keys'] is List;
    _tagKeys = {
      if (m['tag_keys'] is List)
        for (final t in m['tag_keys'] as List) t.toString(),
    };
    _tagsChanged = false;
    _startServiceCats();
    _active = m['active'] != false;
    _visible = m[_isPreview ? 'preview_visible' : 'production_visible'] == true;
    _otherVisible =
        m[_isPreview ? 'production_visible' : 'preview_visible'] == true;
    _sponsored = m['is_sponsored'] == true;
    _openOverride = m['open_override'] != false;
    _rating = double.tryParse(m['rating']?.toString() ?? '') ?? 5;
    _hours = parseBusinessHours(m['business_hours']);
    final lat = double.tryParse(m['latitude']?.toString() ?? '');
    final lng = double.tryParse(m['longitude']?.toString() ?? '');
    if (lat != null && lng != null) _point = LatLng(lat, lng);
  }

  Future<void> _load() async {
    if (_id == null) {
      setState(() => _loading = false);
      return;
    }
    try {
      final detail = await supabase.rpc('admin_marketplace_merchant_detail',
          params: {'p_merchant_id': _id});
      _applyDetail(detail is Map
          ? Map<String, dynamic>.from(detail)
          : <String, dynamic>{'merchant': widget.merchant ?? {}});
      await _loadUsers();
      await _loadCommission();
    } catch (e) {
      if (mounted)
        _snack('No se pudo cargar el restaurante: ${friendlyError(e)}');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadUsers() async {
    if (_id == null) return;
    final value = await supabase.rpc('admin_marketplace_merchant_users',
        params: {'p_merchant_id': _id});
    if (mounted) setState(() => _users = _list(value)
        .where((u) => !isTemporaryPanelAccess(u['email']))
        .toList());
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  // ── Ubicación ──
  Future<void> _searchAddress() async {
    final q = _search.text.trim();
    if (q.length < 3) return;
    final zone = widget.zones.where((z) => z['id']?.toString() == _zoneId);
    // Plus Code o coordenadas pegadas: va directo al punto, sin buscador y sin
    // tocar la dirección que ven los clientes.
    final pasted = parsePastedLocation(q,
        reference: _zoneCenter(zone.isEmpty ? null : zone.first) ?? _point);
    if (pasted != null) return _pickPoint(pasted);
    setState(() => _searching = true);
    try {
      final country = zone.isEmpty
          ? ''
          : (zone.first['country_code']?.toString() ?? '').toLowerCase();
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'format': 'jsonv2',
        'q': q,
        'limit': '6',
        'accept-language': 'es',
        if (country.length == 2) 'countrycodes': country,
      });
      final response = await http.get(uri);
      final data = jsonDecode(response.body);
      if (!mounted) return;
      setState(() => _results = [
            if (data is List)
              for (final r in data.whereType<Map>())
                (
                  label: r['display_name']?.toString() ?? '',
                  lat: double.tryParse(r['lat']?.toString() ?? '') ?? 0,
                  lng: double.tryParse(r['lon']?.toString() ?? '') ?? 0,
                ),
          ]);
      if (_results.isEmpty)
        _snack('No encontré esa dirección. Marca el punto en el mapa.');
    } catch (_) {
      _snack('No se pudo buscar la dirección. Marca el punto en el mapa.');
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  LatLng? _zoneCenter(Map<String, dynamic>? zone) {
    final lat = double.tryParse(zone?['center_latitude']?.toString() ?? '');
    final lng = double.tryParse(zone?['center_longitude']?.toString() ?? '');
    return lat == null || lng == null ? null : LatLng(lat, lng);
  }

  void _pickPoint(LatLng p, {String? label}) {
    setState(() {
      _point = p;
      _results = const [];
      if (label != null) _address.text = label;
    });
    try {
      _map.move(p, 16);
    } catch (_) {}
  }

  // ── Guardar ──
  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.length < 2) return _snack('Escribe el nombre del $_noun.');
    if (_zoneId == null || _zoneId!.isEmpty) return _snack('Elige la zona.');
    if (_categoryKey.isEmpty) return _snack('Elige la categoría.');
    for (final day in businessHourDayKeys) {
      for (final r in _hours[day]!) {
        if (!businessRangeValid(r.from, r.to)) {
          return _snack(
              '${businessHourDayNames[day]}: la apertura y el cierre no pueden ser la misma hora.');
        }
      }
    }
    if (widget.access.money && _commissionAvailable && _commissionError != null) {
      return _snack('Comisión de Express: ${_commissionError!}');
    }
    setState(() => _saving = true);
    try {
      final saved =
          await supabase.rpc('admin_marketplace_upsert_merchant', params: {
        'p_id': _id,
        'p_zone_id': _zoneId,
        'p_category_key': _categoryKey,
        'p_name': name,
        'p_description': _description.text.trim(),
        'p_image_url': _logo.text.trim(),
        'p_active': _active,
        'p_preview_visible': _isPreview ? _visible : _otherVisible,
        'p_production_visible': _isPreview ? _otherVisible : _visible,
        'p_rating': _rating,
        'p_eta_min_minutes': int.tryParse(_etaMin.text.trim()) ?? 15,
        'p_eta_max_minutes': int.tryParse(_etaMax.text.trim()) ?? 40,
        'p_delivery_fee': widget.access.money
            ? double.tryParse(_fee.text.trim().replaceAll(',', '.')) ?? 0
            : double.tryParse('${_row['delivery_fee'] ?? 0}') ?? 0,
        'p_sort_order': int.tryParse(_order.text.trim()) ?? 100,
      });
      final id = (saved ?? _id)?.toString();
      if (id == null) throw StateError('No se pudo guardar el restaurante.');
      await supabase.rpc('admin_marketplace_update_merchant_v2', params: {
        'p_merchant_id': id,
        'p_business_hours': businessHoursToJson(_hours),
        'p_open_override': _openOverride,
        'p_minimum_order':
            double.tryParse(_minimum.text.trim().replaceAll(',', '.')) ?? 0,
        'p_is_sponsored': _sponsored,
        'p_tags': [
          for (final t in _tags.text.split(','))
            if (t.trim().isNotEmpty) t.trim(),
        ],
      });
      await supabase
          .rpc('admin_marketplace_update_merchant_logistics', params: {
        'p_merchant_id': id,
        'p_address': _address.text.trim(),
        'p_latitude': _point?.latitude,
        'p_longitude': _point?.longitude,
        'p_transfer_instructions': _transfer.text.trim(),
      });
      await supabase.rpc('admin_marketplace_set_merchant_media', params: {
        'p_merchant_id': id,
        'p_cover_image_url': _cover.text.trim(),
      });
      if (widget.access.money && _commissionAvailable && _commissionValue != _commissionInitial) {
        await supabase.rpc('admin_marketplace_merchant_commission_set',
            params: {'p_merchant_id': id, 'p_percent': _commissionValue});
        _commissionInitial = _commissionValue;
        _commissionIsDefault = false;
      }
      var tagsFailed = false;
      if (_tagsLoaded || _tagsChanged) {
        try {
          await supabase.rpc('admin_marketplace_set_merchant_tags', params: {
            'p_merchant_id': id,
            'p_tag_keys': _tagKeys.toList(),
          });
          _tagsLoaded = true;
          _tagsChanged = false;
        } catch (_) {
          tagsFailed = true;
        }
      }
      if (!mounted) return;
      if (tagsFailed) {
        _snack(
            'Comercio guardado, pero no se pudieron guardar las categorías del local');
        if (_id == null) {
          _id = id;
          setState(() => _row = {..._row, 'id': id, 'name': name});
          await _loadUsers();
        }
      } else if (_id == null) {
        _id = id;
        _snack(
            '${_isMarket ? 'Supermercado creado' : 'Restaurante creado'}.'
            '${widget.access.operator ? '' : ' Ahora puedes vincular su cuenta.'}');
        setState(() => _row = {..._row, 'id': id, 'name': name});
        await _loadUsers();
      } else {
        _snack('Cambios guardados.');
      }
    } catch (e) {
      _snack('No se pudo guardar: ${friendlyError(e)}');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ── Cuentas de acceso ──
  bool get _isMarket => _categoryKey == 'markets';
  String get _noun => _isMarket ? 'supermercado' : 'restaurante';

  Future<bool> _linkEmail(String email) async {
    await supabase.rpc('admin_marketplace_assign_merchant_user',
        params: {'p_merchant_id': _id, 'p_email': email, 'p_role': 'manager'});
    _newUserEmail.clear();
    await _loadUsers();
    return true;
  }

  Future<void> _assignUser() async {
    final email = _newUserEmail.text.trim();
    if (email.isEmpty || _id == null) return;
    try {
      await _linkEmail(email);
    } catch (e) {
      _snack('No se pudo vincular: ${friendlyError(e)}. '
          'Si el correo no tiene cuenta Express, usa «Crear cuenta de acceso».');
    }
  }

  /// Crea la cuenta de acceso del comercio (Edge `admin-create-app-user`, solo super_admin),
  /// muestra la contraseña temporal una sola vez y vincula el correo como dueño.
  Future<void> _createAccount() async {
    final email = _newUserEmail.text.trim();
    if (email.isEmpty || _id == null)
      return _snack('Escribe el correo de la cuenta.');
    try {
      final response = await supabase.functions.invoke(
        'admin-create-app-user',
        body: merchantAccountBody(
          email: email,
          merchantName: _name.text,
          channel: widget.channel,
          zoneId: _zoneId,
        ),
      );
      if (response.status < 200 ||
          response.status >= 300 ||
          response.data is! Map) {
        final detail =
            response.data is Map ? (response.data as Map)['error'] : null;
        throw StateError(detail?.toString() ?? 'No se pudo crear la cuenta.');
      }
      final result = Map<String, dynamic>.from(response.data as Map);
      final password = result['temporary_password']?.toString() ?? '';
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Cuenta creada'),
          content: SelectableText(
            'Correo: ${result['email'] ?? email}\n\nContraseña temporal (se muestra una sola vez):\n$password\n\nEntrégala por un canal seguro.',
          ),
          actions: [
            TextButton.icon(
              onPressed: () => Clipboard.setData(ClipboardData(text: password)),
              icon: const Icon(Icons.copy),
              label: const Text('Copiar contraseña'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Listo'),
            ),
          ],
        ),
      );
      try {
        await _linkEmail(result['email']?.toString() ?? email);
      } catch (e) {
        _snack('Cuenta creada, pero no se pudo vincular: ${friendlyError(e)}');
      }
    } catch (e) {
      var message = e.toString().replaceFirst('Bad state: ', '');
      if (e is FunctionException &&
          e.details is Map &&
          (e.details as Map)['error'] != null) {
        message = (e.details as Map)['error'].toString();
      }
      _snack('No se pudo crear la cuenta: $message');
    }
  }

  Future<void> _toggleUser(Map<String, dynamic> u, bool active) async {
    try {
      await supabase.rpc('admin_marketplace_set_merchant_user_active', params: {
        'p_merchant_id': _id,
        'p_user_id': u['user_id'],
        'p_active': active,
      });
      await _loadUsers();
    } catch (e) {
      _snack('No se pudo cambiar: ${friendlyError(e)}');
    }
  }

  Future<void> _changeAccess(Map<String, dynamic> u) async {
    final email = TextEditingController(text: u['email']?.toString() ?? '');
    var generate = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setLocal) => AlertDialog(
          title: const Text('Correo y contraseña de la cuenta'),
          content: SizedBox(
            width: 440,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                decoration:
                    const InputDecoration(labelText: 'Correo de acceso'),
              ),
              const SizedBox(height: 8),
              AdminSwitchTile(
                contentPadding: EdgeInsets.zero,
                value: generate,
                onChanged: (v) => setLocal(() => generate = v),
                title: const Text('Generar contraseña temporal'),
                subtitle: const Text(
                    'Se muestra una sola vez al guardar. La anterior no se recupera.'),
              ),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancelar')),
            FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Guardar')),
          ],
        ),
      ),
    );
    final newEmail = email.text.trim();
    email.dispose();
    if (ok != true) return;
    try {
      final result =
          await supabase.functions.invoke('admin-restaurant-access', body: {
        'merchant_id': _id,
        'user_id': u['user_id'],
        'new_email': newEmail == (u['email']?.toString() ?? '') ? '' : newEmail,
        'generate_password': generate,
      });
      final data = result.data is Map
          ? Map<String, dynamic>.from(result.data as Map)
          : {};
      if (result.status < 200 || result.status >= 300) {
        throw StateError(
            data['error']?.toString() ?? 'No se pudo cambiar el acceso.');
      }
      final password = data['temporary_password']?.toString();
      await _loadUsers();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Acceso actualizado'),
          content: SelectableText('Correo: ${data['email'] ?? newEmail}\n'
              '${password == null ? 'Los cambios quedaron guardados.' : 'Contraseña temporal (solo se muestra ahora):\n$password\n\nEntrégala por un canal seguro.'}'),
          actions: [
            FilledButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Listo')),
          ],
        ),
      );
    } catch (e) {
      var message = e.toString().replaceFirst('Bad state: ', '');
      if (e is FunctionException &&
          e.details is Map &&
          (e.details as Map)['error'] != null) {
        message = (e.details as Map)['error'].toString();
      }
      _snack(message);
    }
  }

  // ── Construcción ──
  Widget _section(String title, List<Widget> children,
          {String? hint, IconData? icon}) =>
      RestCard(
        title: title,
        subtitle: hint,
        icon: icon,
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: children),
      );

  Widget _gap([double h = 12]) => SizedBox(height: h);

  Widget _commissionCard() {
    final error = _commission.text.trim().isEmpty ? null : _commissionError;
    final pct = _commissionValue;
    final example = pct != null && pct >= 0 && pct <= 100
        ? 'Pedido de CLP 10.000 → comisión ${adminMoney(10000 * pct / 100, 'CLP')}'
        : null;
    return RestCard(
      title: 'Comisión de Express',
      icon: Icons.percent,
      subtitle:
          'Se cobra sobre el subtotal de productos y se suma, junto al cargo de servicio, '
          'a la deuda del local en el corte semanal. Pon 0 para no cobrar comisión.',
      trailing: _commissionIsDefault
          ? const RestChip('Valor por defecto', tone: RestChipTone.blue)
          : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 220,
          child: TextField(
            key: const Key('commission_percent'),
            controller: _commission,
            enabled: widget.access.money,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
                labelText: 'Comisión %', suffixText: '%', errorText: error),
          ),
        ),
        if (example != null) ...[
          _gap(),
          Text(example,
              style: const TextStyle(
                  color: RestUi.muted, fontWeight: FontWeight.w600)),
        ],
      ]),
    );
  }

  Future<void> _pickTime(String day, int i, bool from) async {
    final list = _hours[day]!;
    final current = (from ? list[i].from : list[i].to).split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
          hour: int.tryParse(current.first) ?? 9,
          minute: int.tryParse(current.length > 1 ? current[1] : '0') ?? 0),
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!),
    );
    if (picked == null) return;
    final text =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    setState(() => list[i] =
        from ? (from: text, to: list[i].to) : (from: list[i].from, to: text));
  }

  Widget _hoursEditor() => Column(children: [
        for (final day in businessHourDayKeys)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                  width: 96,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(businessHourDayNames[day]!,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  )),
              AdminSwitch(
                value: _hours[day]!.isNotEmpty,
                onChanged: (on) => setState(() => _hours[day] = on
                    ? [(from: '09:00', to: '22:00')]
                    : <({String from, String to})>[]),
              ),
              Expanded(
                child: _hours[day]!.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.only(top: 14),
                        child: Text('Cerrado',
                            style: TextStyle(color: Color(0xFF667085))))
                    : Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                            for (var i = 0; i < _hours[day]!.length; i++) ...[
                              OutlinedButton(
                                  onPressed: () => _pickTime(day, i, true),
                                  child: Text(_hours[day]![i].from)),
                              const Text('a'),
                              OutlinedButton(
                                  onPressed: () => _pickTime(day, i, false),
                                  child: Text(_hours[day]![i].to)),
                              if (_hours[day]![i].to.compareTo('00:00') > 0 &&
                                  businessRangeOvernight(_hours[day]![i].from,
                                      _hours[day]![i].to))
                                const Text('Cierra al día siguiente',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF667085))),
                              if (_hours[day]!.length > 1)
                                IconButton(
                                    onPressed: () => setState(
                                        () => _hours[day]!.removeAt(i)),
                                    icon: const Icon(Icons.close, size: 18)),
                            ],
                            if (_hours[day]!.length < 4)
                              TextButton(
                                  onPressed: () => setState(() => _hours[day]!
                                      .add((from: '18:00', to: '22:00'))),
                                  child: const Text('+ tramo')),
                            TextButton(
                                onPressed: () => setState(() {
                                      for (final d in businessHourDayKeys) {
                                        if (d != day)
                                          _hours[d] = List.of(_hours[day]!);
                                      }
                                    }),
                                child: const Text('Copiar a todos')),
                          ]),
              ),
            ]),
          ),
      ]);

  Widget _mapEditor() =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: TextField(
              controller: _search,
              onSubmitted: (_) => _searchAddress(),
              decoration: InputDecoration(
                labelText: 'Buscar dirección',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searching
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2)))
                    : IconButton(
                        onPressed: _searchAddress,
                        icon: const Icon(Icons.arrow_forward)),
              ),
            ),
          ),
        ]),
        for (final r in _results)
          ListTile(
            dense: true,
            leading: const Icon(Icons.place_outlined),
            title: Text(r.label, maxLines: 2, overflow: TextOverflow.ellipsis),
            onTap: () => _pickPoint(LatLng(r.lat, r.lng), label: r.label),
          ),
        _gap(),
        TextField(
          controller: _address,
          decoration: const InputDecoration(
              labelText: 'Dirección que ven los clientes'),
        ),
        _gap(),
        SizedBox(
          height: 300,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCenter: _point ?? const LatLng(-20.2307, -70.1357),
                initialZoom: _point == null ? 12 : 16,
                onTap: (_, p) => _pickPoint(p),
              ),
              children: [
                const AdminMapTiles(),
                if (_point != null)
                  MarkerLayer(markers: [
                    Marker(
                      point: _point!,
                      width: 44,
                      height: 52,
                      alignment: Alignment.topCenter,
                      child: const Icon(Icons.location_pin,
                          size: 44, color: Color(0xFFC2413B)),
                    ),
                  ]),
                const AdminMapAttribution(),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _point == null
              ? 'Toca el mapa para marcar dónde está el restaurante.'
              : 'Ubicación: ${_point!.latitude.toStringAsFixed(6)}, ${_point!.longitude.toStringAsFixed(6)} · toca otro punto para moverla.',
          style: const TextStyle(fontSize: 12, color: Color(0xFF667085)),
        ),
      ]);

  Widget _accessSection() {
    if (_id != null && widget.access.operator) {
      // Ver quién entra; las cuentas y contraseñas las maneja el principal.
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (_users.isEmpty)
          const Text('Todavía no hay cuentas vinculadas.', style: TextStyle(color: Color(0xFF667085))),
        for (final u in _users)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text((u['full_name']?.toString().trim().isNotEmpty == true)
                ? u['full_name'].toString()
                : (u['email']?.toString() ?? 'Usuario')),
            subtitle: Text('${u['email'] ?? ''} · ${u['role'] ?? 'manager'}'
                '${u['active'] == true ? '' : ' · apagada'}'),
          ),
        if (widget.onEditServices != null) ...[
          _gap(),
          OutlinedButton.icon(
            onPressed: () async {
              await widget.onEditServices!({..._row, 'id': _id, 'name': _name.text});
              await _load();
            },
            icon: const Icon(Icons.tune, size: 18),
            label: const Text('Servicios y tarifas'),
          ),
        ],
      ]);
    }
    if (_id == null) {
      return Text(
          widget.access.operator
              ? 'Guarda el $_noun primero.'
              : 'Guarda el $_noun primero para vincular su cuenta de acceso.',
          style: TextStyle(color: Color(0xFF667085)));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (_users.isEmpty)
        const Text(
            'Todavía no hay cuentas vinculadas. La persona debe tener una cuenta Express con ese correo.',
            style: TextStyle(color: Color(0xFF667085))),
      for (final u in _users)
        AdminSwitchTile(
          contentPadding: EdgeInsets.zero,
          value: u['active'] == true,
          onChanged: (v) => _toggleUser(u, v),
          secondary: IconButton(
            tooltip: 'Cambiar correo o generar contraseña temporal',
            onPressed: () => _changeAccess(u),
            icon: const Icon(Icons.key_outlined),
          ),
          title: Text((u['full_name']?.toString().trim().isNotEmpty == true)
              ? u['full_name'].toString()
              : (u['email']?.toString() ?? 'Usuario')),
          subtitle: Text('${u['email'] ?? ''} · ${u['role'] ?? 'manager'}'),
        ),
      _gap(),
      TextField(
        controller: _newUserEmail,
        keyboardType: TextInputType.emailAddress,
        decoration: InputDecoration(
          labelText: 'Vincular otra cuenta (correo)',
          suffixIcon: IconButton(
              onPressed: _assignUser, icon: const Icon(Icons.person_add_alt_1)),
        ),
      ),
      _gap(),
      Wrap(spacing: 8, runSpacing: 8, children: [
        OutlinedButton.icon(
          key: const Key('create_access_account'),
          onPressed: _createAccount,
          icon: const Icon(Icons.person_add_outlined, size: 18),
          label: const Text('Crear cuenta de acceso'),
        ),
        OutlinedButton.icon(
          onPressed: () => goToRestaurantPanel(
              context, {..._row, 'id': _id, 'name': _name.text},
              channel: widget.channel),
          icon: const Icon(Icons.open_in_new, size: 18),
          label: Text('Ir al panel del $_noun'),
        ),
        if (widget.onEditServices != null)
          OutlinedButton.icon(
            onPressed: () async {
              await widget
                  .onEditServices!({..._row, 'id': _id, 'name': _name.text});
              await _load();
            },
            icon: const Icon(Icons.tune, size: 18),
            label: const Text('Servicios y tarifas'),
          ),
      ]),
    ]);
  }

  String _zoneName() {
    for (final z in widget.zones) {
      if (z['id']?.toString() == _zoneId)
        return '${z['name'] ?? z['zone_key'] ?? ''}';
    }
    return '';
  }

  String _categoryName() {
    for (final c in widget.categories) {
      if (c['category_key']?.toString() == _categoryKey)
        return c['name']?.toString() ?? '';
    }
    return '';
  }

  List<String> _tagList() => [
        for (final t in _tags.text.split(','))
          if (t.trim().isNotEmpty) t.trim(),
      ];

  /// Cómo está el local hoy, en etiquetas.
  Widget _stateChips() => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          RestChip(_active ? 'Activo' : 'Inactivo', tone: _active ? RestChipTone.green : RestChipTone.red),
          RestChip(_visible ? 'Visible para clientes' : 'Oculto para clientes',
              tone: _visible ? RestChipTone.blue : RestChipTone.slate),
          RestChip(_openOverride ? 'Recibiendo pedidos' : 'Pedidos en pausa',
              tone: _openOverride ? RestChipTone.green : RestChipTone.amber),
          RestChip('${_etaMin.text.trim()}–${_etaMax.text.trim()} min', tone: RestChipTone.slate),
        ]),
      );

  /// «Así lo ve el cliente»: se arma con lo que hay escrito en los campos.
  Widget _customerPreview() {
    final cover = _cover.text.trim();
    final tags = _tagList();
    final fee = double.tryParse(_fee.text.trim().replaceAll(',', '.'));
    final gradient = Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
            colors: [Color(0xFFF97316), Color(0xFFDC2626)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight),
      ),
      child: const Center(
          child: Icon(Icons.restaurant, size: 44, color: Colors.white70)),
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: RestUi.line),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          height: 130,
          width: double.infinity,
          child: cover.isEmpty
              ? gradient
              : Image.network(cover,
                  fit: BoxFit.cover, errorBuilder: (_, __, ___) => gradient),
        ),
        Padding(
          padding: const EdgeInsets.all(14),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('ASÍ LO VE EL CLIENTE',
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: RestUi.muted,
                    letterSpacing: .4)),
            const SizedBox(height: 4),
            Text(
                _name.text.trim().isEmpty
                    ? 'Nombre del $_noun'
                    : _name.text.trim(),
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(
              [
                'Calificación ${_rating.toStringAsFixed(1)}',
                '${_etaMin.text.trim()}–${_etaMax.text.trim()} min',
                if (fee != null) 'Envío ${adminMoney(fee, null)}',
              ].join(' · '),
              style: const TextStyle(color: RestUi.muted, fontSize: 13),
            ),
            if (tags.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final t in tags) RestChip(t, tone: RestChipTone.blue),
              ]),
            ],
          ]),
        ),
      ]),
    );
  }

  /// «Estado del local»: lista de comprobaciones con los datos ya cargados.
  Widget _statusCard() {
    final items = <(bool, String)>[
      (
        _logo.text.trim().isNotEmpty && _cover.text.trim().isNotEmpty,
        'Logo y portada'
      ),
      (_point != null, 'Ubicación en el mapa'),
      (_hours.values.any((v) => v.isNotEmpty), 'Horarios configurados'),
      if (_productCount != null)
        (
          _productCount! > 0,
          _productCount == 1 ? '1 producto' : '$_productCount productos'
        ),
      if (_id != null)
        (_users.any((u) => u['active'] == true), 'Cuenta con acceso'),
    ];
    final ok = items.where((e) => e.$1).length;
    final pct = items.isEmpty ? 0.0 : ok / items.length;
    return RestCard(
      title: 'Estado del local',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(child: Text('Perfil completo')),
          Text('${(pct * 100).round()}%',
              style: const TextStyle(
                  fontWeight: FontWeight.w800, color: RestUi.navy)),
        ]),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: pct,
            minHeight: 7,
            backgroundColor: const Color(0xFFE2E8F0),
            color: RestUi.navy,
          ),
        ),
        const SizedBox(height: 12),
        for (final it in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              Icon(it.$1 ? Icons.check_circle : Icons.warning_amber_rounded,
                  size: 18,
                  color: it.$1
                      ? const Color(0xFF16A34A)
                      : const Color(0xFFD97706)),
              const SizedBox(width: 8),
              Expanded(
                  child: Text(it.$1 ? it.$2 : '${it.$2} (falta)',
                      style: TextStyle(
                          fontWeight:
                              it.$1 ? FontWeight.w500 : FontWeight.w700))),
            ]),
          ),
      ]),
    );
  }

  Widget _datosCards() =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _section(
            'Información del negocio',
            [
              RestResponsiveRow(breakpoint: 600, children: [
                TextField(
                    controller: _name,
                    decoration: const InputDecoration(labelText: 'Nombre')),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: widget.categories.any(
                          (c) => c['category_key']?.toString() == _categoryKey)
                      ? _categoryKey
                      : null,
                  decoration: const InputDecoration(labelText: 'Categoría'),
                  items: [
                    for (final c in widget.categories)
                      DropdownMenuItem(
                          value: c['category_key']?.toString(),
                          child: Text(c['name']?.toString() ?? '')),
                  ],
                  onChanged: (v) => setState(() {
                    if ((v ?? '') != _categoryKey) {
                      _categoryKey = v ?? '';
                      _tagKeys = {};
                      _tagsChanged = true;
                      _startServiceCats();
                    }
                  }),
                ),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue:
                      widget.zones.any((z) => z['id']?.toString() == _zoneId)
                          ? _zoneId
                          : null,
                  decoration: const InputDecoration(labelText: 'Zona'),
                  items: [
                    for (final z in widget.zones)
                      DropdownMenuItem(
                          value: z['id']?.toString(),
                          child:
                              Text('${z['name'] ?? z['zone_key'] ?? 'Zona'}')),
                  ],
                  onChanged: (v) => setState(() => _zoneId = v),
                ),
              ]),
              _gap(),
              TextField(
                  controller: _description,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Descripción')),
              _gap(),
              TextField(
                  controller: _tags,
                  decoration: const InputDecoration(
                      labelText: 'Etiquetas',
                      helperText: 'Separadas por coma: pizza, familiar')),
            ],
            hint: 'Lo que ven los clientes en la app.',
            icon: Icons.storefront_outlined),
        _section('Categorías del local', [_serviceTagsBlock()],
            hint: 'Dónde aparece este local dentro de su servicio en la app.',
            icon: Icons.category_outlined),
        RestResponsiveRow(breakpoint: 640, gap: 16, children: [
          _section(
              'Visibilidad',
              [
                RestSwitchRow(
                    first: true,
                    title: 'Restaurante activo',
                    subtitle: 'Puede recibir pedidos y entrar a su panel',
                    value: _active,
                    onChanged: (v) => setState(() => _active = v)),
                RestSwitchRow(
                    title: 'Disponible para los clientes en la app',
                    subtitle: _isPreview
                        ? 'Aparece en la lista de Delivery (Prueba)'
                        : 'Aparece en la lista de Delivery (Producción)',
                    value: _visible,
                    onChanged: (v) => setState(() => _visible = v)),
                RestSwitchRow(
                    title: 'Destacado (patrocinado)',
                    subtitle: 'Sale primero en secciones patrocinadas',
                    value: _sponsored,
                    onChanged: (v) => setState(() => _sponsored = v)),
              ],
              hint: 'Controla dónde aparece el local.',
              icon: Icons.visibility_outlined),
          _section(
              'Posición en la lista',
              [
                TextField(
                    controller: _order,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'Orden en la lista',
                        helperText: 'Menor número aparece primero')),
              ],
              hint: 'Menor número aparece primero.',
              icon: Icons.swap_vert_rounded),
        ]),
      ]);

  Widget _datosPage() => LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= 760;
        final side = box.maxWidth >= 980 ? 320.0 : (box.maxWidth - 60) / 2;
        return ListView(
          padding: EdgeInsets.all(box.maxWidth < 600 ? 12 : 20),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1180),
                child: wide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                            Expanded(child: _datosCards()),
                            const SizedBox(width: 20),
                            SizedBox(
                                width: side,
                                child: Column(children: [
                                  _stateChips(),
                                  _customerPreview(),
                                  _statusCard()
                                ])),
                          ])
                    : Column(children: [
                        _stateChips(),
                        _customerPreview(),
                        _datosCards(),
                        _statusCard()
                      ]),
              ),
            ),
          ],
        );
      });

  Widget _tabPage(Widget section) => LayoutBuilder(
        builder: (context, box) => ListView(
          padding: EdgeInsets.all(box.maxWidth < 600 ? 12 : 20),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 860),
                child: section,
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final isNew = _id == null;
    final tabs = <(String, IconData, Widget)>[
      ('Datos', Icons.storefront_outlined, _datosPage()),
      (
        'Fotos',
        Icons.photo_library_outlined,
        _tabPage(_section(
            'Fotos',
            [
              AdminImageUploadField(controller: _logo, label: 'Logo'),
              _gap(16),
              AdminImageUploadField(controller: _cover, label: 'Portada'),
            ],
            hint: 'Se eligen de la galería y se suben solas.',
            icon: Icons.photo_library_outlined)),
      ),
      (
        'Ubicación',
        Icons.place_outlined,
        _tabPage(_section('Ubicación', [_mapEditor()],
            hint: 'De aquí sale el punto de recogida de los repartidores.',
            icon: Icons.place_outlined)),
      ),
      (
        'Horarios',
        Icons.schedule_outlined,
        _tabPage(_section('Horarios', [_hoursEditor()],
            hint:
                'Los clientes ven estos horarios. Un día sin tramos aparece cerrado.',
            icon: Icons.schedule_outlined)),
      ),
      (
        'Pedidos y envío',
        Icons.receipt_long_outlined,
        _tabPage(Column(children: [
          _section(
              'Pedidos y envío',
              [
                RestResponsiveRow(breakpoint: 560, children: [
                  TextField(
                      controller: _minimum,
                      keyboardType: TextInputType.number,
                      decoration:
                          const InputDecoration(labelText: 'Pedido mínimo')),
                  TextField(
                      controller: _etaMin,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'Preparación mín. (min)')),
                  TextField(
                      controller: _etaMax,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'Preparación máx. (min)')),
                ]),
                _gap(),
                TextField(
                    controller: _fee,
                    enabled: widget.access.money,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'Costo de envío que se muestra',
                        helperText:
                            'Lo que se cobra de verdad se configura en «Servicios y tarifas».')),
                _gap(),
                TextField(
                    controller: _transfer,
                    enabled: widget.access.money,
                    maxLines: 3,
                    decoration: const InputDecoration(
                        labelText: 'Datos para pagos por transferencia',
                        hintText: 'Banco, cuenta, titular…')),
                RestSwitchRow(
                    title: 'Recibiendo pedidos ahora',
                    subtitle:
                        'Si lo apagas, los clientes ven el local en pausa',
                    value: _openOverride,
                    onChanged: (v) => setState(() => _openOverride = v)),
              ],
              hint: 'Mínimo, tiempos de preparación y cobro por transferencia.',
              icon: Icons.receipt_long_outlined),
          if (_commissionAvailable) _commissionCard(),
        ])),
      ),
      (
        widget.access.operator ? 'Cuentas' : 'Credenciales',
        Icons.key_outlined,
        _tabPage(_section('Cuentas de acceso y servicios', [_accessSection()],
            hint:
                'Quién entra al portal del restaurante y qué servicios tiene.',
            icon: Icons.key_outlined)),
      ),
    ];
    return DefaultTabController(
      length: tabs.length,
      initialIndex: widget.initialTab,
      child: Scaffold(
        backgroundColor: RestUi.bg,
        appBar: AppBar(
          title: Text(isNew ? 'Nuevo $_noun' : 'Editar · ${_name.text}'),
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF1D2433),
          surfaceTintColor: Colors.white,
          elevation: 0,
          automaticallyImplyLeading: false,
          actions: [
            IconButton(
              tooltip: 'Cerrar',
              onPressed: () => Navigator.maybePop(context),
              icon: const Icon(Icons.close_rounded),
            ),
            const SizedBox(width: 8),
          ],
        ),
        bottomNavigationBar: Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            TextButton(
              onPressed: _saving ? null : () => Navigator.maybePop(context),
              child: const Text('Cancelar'),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.save_outlined),
              label: const Text('Guardar cambios'),
            ),
          ]),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : Column(children: [
                Material(
                  color: Colors.white,
                  child: TabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    labelColor: RestUi.navy,
                    indicatorColor: RestUi.navy,
                    tabs: [
                      for (final t in tabs)
                        Tab(
                          height: 44,
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(t.$2, size: 17),
                            const SizedBox(width: 6),
                            Text(t.$1),
                          ]),
                        )
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: TabBarView(
                    physics: const NeverScrollableScrollPhysics(),
                    children: [for (final t in tabs) t.$3],
                  ),
                ),
              ]),
      ),
    );
  }
}
