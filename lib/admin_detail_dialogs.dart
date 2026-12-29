import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FileOptions;
import 'core/admin_map_tiles.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_friendly_labels.dart';
import 'core/admin_money.dart';
import 'core/admin_ui.dart';
import 'core/admin_zone_clock.dart';
import 'core/admin_dropdown_field.dart';

import 'core/supabase_client.dart';
import 'admin_auto_approval_section.dart';
import 'admin_driver_face_photo.dart';
import 'admin_customers_board.dart';
import 'admin_module_ui.dart';
import 'admin_passenger_identity.dart';
import 'admin_drivers_board.dart';
import 'admin_people_board.dart';
import 'admin_person_money.dart';
import 'admin_pricing_modes.dart';
import 'admin_services_dialogs.dart';
import 'admin_services_model.dart';
import 'admin_driver_email_change.dart';
import 'admin_document_read_info.dart';
import 'admin_driver_document_viewer.dart';
import 'admin_environment_store.dart';
import 'core/driver_license_review_state.dart';
import 'core/admin_controls.dart';

const Color _detailBlue = Color(0xFF2563EB);
const Color _detailDark = Color(0xFF0F172A);
const Color _detailMuted = Color(0xFF64748B);
const Color _detailBorder = Color(0xFFE2E8F0);

/// Extensión permitida para fotos del conductor (jpg, png o webp), o null.
String? _driverPhotoExtension(String fileName) {
  final lower = fileName.toLowerCase();
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'jpg';
  if (lower.endsWith('.png')) return 'png';
  if (lower.endsWith('.webp')) return 'webp';
  return null;
}

String _driverPhotoContentType(String extension) {
  return switch (extension) {
    'png' => 'image/png',
    'webp' => 'image/webp',
    _ => 'image/jpeg',
  };
}

List<Map<String, dynamic>> _maps(Object? value) {
  if (value is! List) return const [];
  return value
      .whereType<Map>()
      .map((row) => Map<String, dynamic>.from(row))
      .toList();
}

Map<String, dynamic> _map(Object? value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  return <String, dynamic>{};
}

String _text(Object? value, [String fallback = '—']) {
  final raw = value?.toString().trim() ?? '';
  return raw.isEmpty ? fallback : raw;
}

String _date(Object? raw) {
  final value = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
  if (value == null) return '—';
  final d = value.day.toString().padLeft(2, '0');
  final m = value.month.toString().padLeft(2, '0');
  final h = value.hour.toString().padLeft(2, '0');
  final min = value.minute.toString().padLeft(2, '0');
  return '$d/$m/${value.year} · $h:$min';
}

String _money(Object? raw, [String currency = '']) {
  final amount = raw is num ? raw.toDouble() : double.tryParse(raw?.toString() ?? '');
  if (amount == null) return '—';
  final prefix = currency.trim().isEmpty ? '' : '${currency.trim()} ';
  return '$prefix${amount.toStringAsFixed(2)}';
}

String _friendlyDriverDocumentType(Object? raw) {
  switch ((raw?.toString().trim().toLowerCase() ?? '')) {
    case 'driver_license':
      return 'Licencia de conducir';
    case 'identity_card':
    case 'national_id':
    case 'id_card':
      return 'Cédula de identidad';
    case 'vehicle_registration':
      return 'Documento del vehículo';
    case 'insurance':
      return 'Seguro del vehículo';
    default:
      return 'Documento del conductor';
  }
}

String _friendlyDocumentStatus(Object? raw) {
  switch ((raw?.toString().trim().toLowerCase() ?? '')) {
    case 'verified':
    case 'approved':
      return 'Aprobado';
    case 'rejected':
      return 'Rechazado';
    case 'expired':
      return 'Vencido';
    default:
      return 'Pendiente';
  }
}

Future<List<Map<String, dynamic>>> _zones(String channel) async {
  if (channel == 'preview') {
    // Only the retired shared-database QA mode reads shadow configuration.
    return const AdminEnvironmentStore('preview').previewList('service_zones');
  }
  // The real Preview site has its own service_zones and admin RPCs.

  final raw = await supabase.rpc('admin_zone_list_scoped');
  return _maps(raw);
}

Future<bool> showAdminDriverEditor(
  BuildContext context,
  String userId, {
  required String channel,
  bool canChangeEmail = true,
  bool Function(String permission)? can,
  String? initialTab,
}) async {
  return await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _DriverEditorDialog(
          initialTab: initialTab,
          userId: userId,
          channel: channel,
          canChangeEmail: canChangeEmail,
          can: can ?? (_) => true,
        ),
      ) ??
      false;
}

Future<bool> showAdminUserEditor(
  BuildContext context,
  String userId, {
  required String channel,
  bool central = true,
  bool Function(String permission)? can,
  Future<dynamic> Function(String name, Map<String, dynamic> params)? rpc,
}) async {
  return await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _UserEditorDialog(
          userId: userId,
          channel: channel,
          central: central,
          can: can ?? (_) => true,
          rpc: rpc,
        ),
      ) ??
      false;
}

Future<void> showAdminTripDetail(
  BuildContext context,
  String tripId, {
  required String channel,
}) async {
  await showDialog<void>(
    context: context,
    builder: (_) => _TripDetailDialog(
      tripId: tripId,
      channel: channel,
    ),
  );
}

class _Section extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;

  const _Section({
    required this.title,
    required this.icon,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _detailBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: _detailBlue),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: _detailDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

/// Campos de una ficha en 4 columnas (`.fs`); menos si no caben.
Widget _fieldGrid(List<Widget> fields) => LayoutBuilder(builder: (_, c) {
      final columns = c.maxWidth < 440 ? 1 : c.maxWidth < 660 ? 2 : 4;
      final width = ((c.maxWidth - 12.0 * (columns - 1)) / columns).floorToDouble();
      return Wrap(spacing: 12, runSpacing: 14, children: [
        for (final field in fields) SizedBox(width: width, child: field),
      ]);
    });

/// El correo no se edita aquí: gris, como `.fl input:disabled`.
Widget _emailField(String email, {Key? key}) => TextFormField(
      key: key,
      initialValue: email,
      readOnly: true,
      style: const TextStyle(fontSize: 13.5, color: Color(0xFF667085)),
      decoration: const InputDecoration(labelText: 'Correo', fillColor: Color(0xFFF6F7F9)),
    );

class _InfoGrid extends StatelessWidget {
  final List<(String, String)> items;

  const _InfoGrid(this.items);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, constraints) {
        // `.ig`: columnas de 150 como mínimo; en el teléfono, dos.
        final columns = MediaQuery.sizeOf(context).width < 700
            ? 2
            : ((constraints.maxWidth + 14) / 164).floor().clamp(1, 8);
        final itemWidth = ((constraints.maxWidth - 14.0 * (columns - 1)) / columns).floorToDouble();
        return Wrap(
          spacing: 14,
          runSpacing: 11,
          children: items
              .map(
                (item) => SizedBox(
                  width: itemWidth,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.$1,
                        style: const TextStyle(
                          color: _detailMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      SelectableText(
                        item.$2,
                        style: const TextStyle(
                          color: _detailDark,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              )
              .toList(),
        );
      },
    );
  }
}

/// `.fcab`: foto, chips con el teléfono debajo y los iconos de contacto a la derecha.
class _PersonHead extends StatelessWidget {
  const _PersonHead({required this.avatar, required this.chips, required this.line, required this.icons});

  final Widget avatar;
  final List<Widget> chips;
  final String line;
  final List<Widget> icons;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 700;
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 6, runSpacing: 6, children: chips),
      const SizedBox(height: 6),
      Text(line, style: const TextStyle(fontSize: 12.5, color: _detailMuted, fontWeight: FontWeight.w600)),
    ]);
    final row = Row(children: [
      avatar,
      const SizedBox(width: 12),
      Expanded(child: text),
      if (!narrow) ...icons,
    ]);
    // En el teléfono los iconos de contacto van en su propia línea, debajo.
    if (!narrow) return row;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      row,
      Padding(padding: const EdgeInsets.only(top: 6), child: Wrap(spacing: 4, children: icons)),
    ]);
  }
}

String _approvalLabel(String status) {
  switch (status) {
    case 'pending':
      return 'Pendiente';
    case 'approved':
      return 'Aprobado';
    case 'rejected':
      return 'Rechazado';
    case 'suspended':
      return 'Suspendido';
    default:
      return status;
  }
}

class _DriverEditorDialog extends StatefulWidget {
  final String userId;
  final String? initialTab;
  final String channel;
  final bool canChangeEmail;
  final bool Function(String permission) can;
  const _DriverEditorDialog({
    required this.userId,
    this.initialTab,
    required this.channel,
    required this.canChangeEmail,
    required this.can,
  });

  @override
  State<_DriverEditorDialog> createState() => _DriverEditorDialogState();
}

class _DriverEditorDialogState extends State<_DriverEditorDialog> {
  List<Map<String, dynamic>> workPermissions = const [];
  List<Map<String, dynamic>> parcelVehicleGrants = const [];
  String? parcelGrantError;
  bool parcelGrantSaving = false;
  String? workPermissionsError;
  bool workPermissionSaving = false;
  bool loading = true;
  bool saving = false;
  String? error;
  List<Map<String, dynamic>> zones = const [];
  Map<String, dynamic> detail = const {};
  List<Map<String, dynamic>> documentReads = const [];
  String? licenseReadHint;

  /// Lo que se ve arriba y en Resumen, Viajes, Dinero e Historial. Vacío si no se pudo leer.
  Map<String, dynamic> summary = const {};

  /// «Cómo trabaja». Vacío si está apagado o no se pudo leer.
  Map<String, dynamic> workModes = const {};
  String? _tab;

  /// Estado de cada foto del vehículo; nulo = no se pudo leer (solo se pueden ver).
  Map<String, dynamic>? vehiclePhotoReview;
  int _reads = 0;

  final fullName = TextEditingController();
  final phone = TextEditingController();
  final license = TextEditingController();
  final brand = TextEditingController();
  final model = TextEditingController();
  final color = TextEditingController();
  final plate = TextEditingController();
  final year = TextEditingController();

  String accountStatus = 'active';
  String approvalStatus = 'pending';
  String onlineStatus = 'offline';
  String vehicleType = 'motorcycle';
  String? countryCode;
  String? zoneId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    fullName.dispose();
    phone.dispose();
    license.dispose();
    brand.dispose();
    model.dispose();
    color.dispose();
    plate.dispose();
    year.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final detailValue = await supabase.rpc(
        'admin_driver_detail_v2',
        params: {
          'p_user_id': widget.userId,
          'p_channel': widget.channel,
        },
      );
      final loadedZones = await _zones(widget.channel);
      List<Map<String, dynamic>> loadedWorkPermissions = const [];
      String? permissionError;
      try {
        loadedWorkPermissions = _maps(await supabase.rpc(
          'admin_driver_work_permission_list',
          params: {
            'p_driver_id': widget.userId,
            'p_channel': widget.channel,
          },
        ));
      } catch (_) {
        permissionError = 'Los permisos independientes todavía no están '
            'disponibles en este entorno.';
      }
      List<Map<String, dynamic>> parcelGrants = const [];
      String? parcelReadError;
      try {
        parcelGrants = _maps(await supabase
          .from('driver_parcel_vehicle_grants')
          .select('vehicle_id,parcel_kind,enabled')
          .eq('driver_id', widget.userId)
          .eq('channel', widget.channel));
      } catch (_) {
        parcelReadError = 'No se pudieron consultar los permisos por vehículo.';
      }
      // Datos leídos de los documentos: si todavía no existen en este entorno, la ficha sigue igual.
      List<Map<String, dynamic>> loadedReads = const [];
      try {
        loadedReads = _maps(await supabase.rpc(
          'admin_driver_document_reads_v1',
          params: {'p_user_id': widget.userId, 'p_channel': widget.channel},
        ));
      } catch (_) {}
      Map<String, dynamic> loadedSummary = summary;
      try {
        loadedSummary = _map(await supabase.rpc('admin_driver_summary_v1',
            params: {'p_driver_id': widget.userId, 'p_channel': widget.channel}));
      } catch (_) {}
      Map<String, dynamic> loadedWorkModes = const {};
      try {
        loadedWorkModes = _map(await supabase.rpc('admin_driver_work_card_v1',
            params: {'p_driver_id': widget.userId, 'p_channel': widget.channel}));
      } catch (_) {}
      Map<String, dynamic>? loadedVehiclePhotos;
      try {
        loadedVehiclePhotos = _map(await supabase.rpc('admin_driver_vehicle_photos_v1',
            params: {'p_driver_id': widget.userId, 'p_channel': widget.channel}));
      } catch (_) {}
      final loaded = _map(detailValue);
      final user = _map(loaded['user']);
      final driver = _map(loaded['driver']);
      final vehicles = _maps(loaded['vehicles']);
      final vehicle = vehicles.where((v) => v['is_active'] == true).isNotEmpty
          ? vehicles.firstWhere((v) => v['is_active'] == true)
          : (vehicles.isEmpty ? <String, dynamic>{} : vehicles.first);

      fullName.text = _text(user['full_name'], '');
      phone.text = _text(user['phone'], '');
      license.text = _text(driver['license_number'], '');
      licenseReadHint = readLicenseNumber(loadedReads);
      brand.text = _text(vehicle['brand'], '');
      model.text = _text(vehicle['model'], '');
      color.text = _text(vehicle['color'], '');
      plate.text = _text(vehicle['plate'], '');
      year.text = _text(vehicle['year'], '');

      if (!mounted) return;
      setState(() {
        detail = loaded;
        summary = loadedSummary;
        workModes = loadedWorkModes;
        vehiclePhotoReview = loadedVehiclePhotos;
        _reads++;
        _tab ??= widget.initialTab ?? (_text(driver['approval_status'], '') == 'pending' ? 'Documentos' : 'Resumen');
        documentReads = loadedReads;
        zones = loadedZones;
        workPermissions = loadedWorkPermissions;
        parcelVehicleGrants = parcelGrants;
        parcelGrantError = parcelReadError;
        workPermissionsError = permissionError;
        accountStatus = _text(user['account_status'], 'active');
        approvalStatus = _text(driver['approval_status'], 'pending');
        onlineStatus = _text(driver['online_status'], 'offline');
        vehicleType = _text(vehicle['vehicle_type'], 'motorcycle');
        countryCode = _text(driver['country_code'], '').toUpperCase();
        zoneId = driver['zone_id']?.toString();
        if ((countryCode == null || countryCode!.isEmpty) && zoneId != null) {
          final matches = loadedZones.where(
            (z) => z['id']?.toString() == zoneId,
          );
          if (matches.isNotEmpty) {
            countryCode = _text(matches.first['country_code'], '').toUpperCase();
          }
        }
        if ((zoneId == null || zoneId!.isEmpty) &&
            countryCode != null &&
            countryCode!.isNotEmpty) {
          final legacyCity = _text(driver['city'], '');
          final matches = loadedZones.where(
            (z) =>
                _text(z['country_code'], '').toUpperCase() == countryCode &&
                _text(z['city'], '').toLowerCase() ==
                    legacyCity.toLowerCase(),
          );
          if (matches.length == 1) {
            zoneId = matches.first['id']?.toString();
          }
        }
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = friendlyError(e);
        loading = false;
      });
    }
  }

  Future<void> _setWorkPermission(String serviceKey, String status) async {
    if (workPermissionSaving) return;
    setState(() {
      workPermissionSaving = true;
      workPermissionsError = null;
    });
    try {
      await supabase.rpc('admin_set_driver_work_permission', params: {
        'p_driver_id': widget.userId,
        'p_service_key': serviceKey,
        'p_status': status,
        'p_channel': widget.channel,
      });
      final fresh = _maps(await supabase.rpc(
        'admin_driver_work_permission_list',
        params: {
          'p_driver_id': widget.userId,
          'p_channel': widget.channel,
        },
      ));
      if (mounted) {
        setState(() { workPermissions = fresh; _reads++; });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Permiso actualizado.')),
        );
      }
    } catch (e) {
      if (mounted) setState(() =>
          workPermissionsError = 'No se pudo actualizar el permiso: ${friendlyError(e)}');
    } finally {
      if (mounted) setState(() => workPermissionSaving = false);
    }
  }

  Widget _workPermissionPanel() {
    final active = summary['services_active'];
    final keys = [for (final k in driverServiceNames.keys) if (active is! List || active.contains(k)) k];
    return Column(children: [_Section(
      title: 'Qué puede recibir',
      icon: Icons.fact_check_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (workPermissionsError != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(workPermissionsError!,
                  style: const TextStyle(color: Colors.red, fontSize: 12)),
            ),
          for (final key in keys) _permissionRow(key),
        ],
      ),
    ),
      if (keys.contains('parcel'))
        _Section(
          title: 'Tamaño máximo de paquete',
          icon: Icons.inventory_2_outlined,
          child: _parcelVehiclePermissionsPanel(),
        ),
    ]);
  }

  Widget _permissionRow(String key) {
    final (name, icon, _) = driverServiceNames[key]!;
    final row = workPermissions.where((r) => r['service_key']?.toString() == key);
    final status = row.isEmpty ? 'not_requested' : row.first['status']?.toString() ?? 'not_requested';
    final on = status == 'approved';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(children: [
        Icon(icon, size: 20, color: const Color(0xFF667085)),
        const SizedBox(width: 11),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _detailDark)),
            Text(switch (status) {
              'approved' => 'Autorizado',
              'pending' => 'Lo pidió y espera tu respuesta',
              'rejected' => 'No autorizado',
              _ => 'No lo pidió',
            }, style: const TextStyle(fontSize: 12, color: _detailMuted)),
          ]),
        ),
        Semantics(
          label: name,
          child: AdminSwitch(
            value: on,
            onChanged: workPermissionSaving || workPermissionsError != null || !widget.can('drivers.work_permissions')
                ? null
                : (value) => _setWorkPermission(key, value ? 'approved' : 'rejected'),
          ),
        ),
      ]),
    );
  }


  int _parcelCapacity(String type) => switch(type) {
    'motorcycle' || 'moto' => 1,
    'car' || 'auto' => 2,
    'xl' => 2,
    'van' || 'truck' || 'camioneta' || 'camion' => 3,
    _ => 0,
  };
  Future<void> _setParcelVehicleGrant(
      String vehicleId, String kind, bool enabled) async {
    if (parcelGrantSaving || parcelGrantError != null) return;
    setState(() { parcelGrantSaving = true; parcelGrantError = null; });
    try {
      await supabase.rpc('admin_set_driver_parcel_vehicle_grant', params: {
        'p_driver_id': widget.userId,
        'p_vehicle_id': vehicleId,
        'p_channel': widget.channel,
        'p_parcel_kind': kind,
        'p_enabled': enabled,
      });
      final refreshed = _maps(await supabase
        .from('driver_parcel_vehicle_grants')
        .select('vehicle_id,parcel_kind,enabled')
        .eq('driver_id',widget.userId)
        .eq('channel',widget.channel));
      if (mounted) setState(() => parcelVehicleGrants = refreshed);
    } catch (e) {
      if (mounted) setState(() =>
        parcelGrantError = 'No se pudo actualizar permiso: ' + friendlyError(e));
    } finally {
      if (mounted) setState(() => parcelGrantSaving = false);
    }
  }

  Widget _parcelVehiclePermissionsPanel() {
    final vehicles = _maps(detail['vehicles'])
        .where((vehicle) => vehicle['is_active'] == true)
        .toList();
    final parcelApproved = workPermissions.any((row) =>
        row['service_key'] == 'parcel' && row['status'] == 'approved');
    final hasEnabledGrant = parcelVehicleGrants.any((grant) =>
        grant['enabled'] == true &&
        vehicles.any((vehicle) =>
            vehicle['id']?.toString() == grant['vehicle_id']?.toString()));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (parcelApproved && !hasEnabledGrant)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'Envíos está aprobado, pero este conductor no recibirá ofertas '
              'de Paquetes hasta autorizar al menos un tamaño compatible '
              'con su vehículo activo.',
              style: TextStyle(
                fontSize: 12,
                color: Color(0xFF965A00),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        if (vehicles.isEmpty)
          const Text('No hay vehículo activo.')
        else
          for (final vehicle in vehicles) ...[
            if (vehicles.length > 1)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                    '${vehicle['brand']?.toString() ?? ''} ${vehicle['model']?.toString() ?? ''} · ${vehicle['plate']?.toString() ?? ''}',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
              ),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Wrap(spacing: 8, runSpacing: 6, children: [
              for (final kind in const [
                ('moto', 'Moto', 1),
                ('auto', 'Auto', 2),
                ('carga', 'Carga', 3),
              ])
                Builder(builder: (context) {
                  final id = vehicle['id']?.toString() ?? '';
                  final eligible = id.isNotEmpty &&
                    _parcelCapacity(vehicle['vehicle_type']?.toString() ?? '')
                      >= kind.$3;
                  final selected = parcelVehicleGrants.any((grant) =>
                    grant['vehicle_id']?.toString() == id &&
                    grant['parcel_kind']?.toString() == kind.$1 &&
                    grant['enabled'] == true);
                  final enabled = eligible && !parcelGrantSaving && parcelGrantError == null;
                  return Semantics(
                    enabled: enabled,
                    child: IgnorePointer(
                      ignoring: !enabled,
                      child: Opacity(
                        opacity: eligible ? 1 : .45,
                        child: AdminPillChoice(
                          label: kind.$2,
                          selected: selected,
                          onSelected: (_) => _setParcelVehicleGrant(id, kind.$1, !selected),
                        ),
                      ),
                    ),
                  );
                }),
            ])),
          ],
        const Text('Auto también recibe paquetes de moto. Carga recibe todos.',
            style: TextStyle(fontSize: 12.5, color: _detailMuted)),
        if (parcelGrantError != null)
          Text(parcelGrantError!,style: const TextStyle(color: Colors.red)),
      ]);
  }

  /// El administrador cambia la foto de perfil del conductor. La imagen se sube
  /// a la carpeta profile/ del conductor y la RPC apunta la foto de perfil a ella.
  Future<void> _changeProfilePhoto() async {
    if (saving) return;
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 86,
      maxWidth: 2200,
    );
    if (file == null) return;
    final ext = _driverPhotoExtension(file.name);
    if (ext == null) {
      setState(() => error = 'Usa una foto en JPG, PNG o WebP.');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final bytes = await file.readAsBytes();
      final path =
          '${widget.userId}/profile/profile-${DateTime.now().millisecondsSinceEpoch}.$ext';
      await supabase.storage.from('driver-onboarding').uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(
              contentType: _driverPhotoContentType(ext),
              upsert: false,
            ),
          );
      await supabase.rpc(
        'admin_driver_set_profile_photo_v1',
        params: {
          'p_driver_id': widget.userId,
          'p_object_path': path,
          'p_channel': widget.channel,
        },
      );
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Foto de perfil actualizada.')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => error = 'No se pudo cambiar la foto. ${friendlyError(e)}');
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  /// El administrador actualiza una parte del documento ya cargado por el conductor
  /// (frente, reverso o selfie), sin cambiar su estado. La foto de perfil usa su propio método.
  Future<void> _updateDocumentPart(Map<String, dynamic> document, String slot) async {
    if (slot == 'profile') {
      await _changeProfilePhoto();
      return;
    }
    if (saving) return;
    final documentId = document['id']?.toString() ?? '';
    if (documentId.isEmpty) {
      setState(() => error = 'No se encontró el documento.');
      return;
    }
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 86,
      maxWidth: 2200,
    );
    if (file == null) return;
    final ext = _driverPhotoExtension(file.name);
    if (ext == null) {
      setState(() => error = 'Usa una foto en JPG, PNG o WebP.');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final bytes = await file.readAsBytes();
      final path =
          '${widget.userId}/documents/$documentId/$slot-${DateTime.now().millisecondsSinceEpoch}.$ext';
      await supabase.storage.from('driver-onboarding').uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(
              contentType: _driverPhotoContentType(ext),
              upsert: false,
            ),
          );
      await supabase.rpc(
        'admin_driver_document_part_replace_v1',
        params: {
          'p_document_id': documentId,
          'p_slot': slot,
          'p_path': path,
          'p_channel': widget.channel,
        },
      );
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Documento actualizado.')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => error = 'No se pudo actualizar el documento. ${friendlyError(e)}');
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _save() async {
    if (saving) return;
    if (countryCode == null || countryCode!.isEmpty) {
      setState(() => error = 'Selecciona un país para el conductor.');
      return;
    }
    if (zoneId == null || zoneId!.isEmpty) {
      setState(() => error = 'Selecciona una zona para el conductor.');
      return;
    }
    final selectedZoneMatches = zones.where(
      (z) => z['id']?.toString() == zoneId,
    );
    if (selectedZoneMatches.isEmpty) {
      setState(() => error = 'La zona seleccionada ya no está disponible.');
      return;
    }
    final selectedZone = selectedZoneMatches.first;
    final selectedCity = _text(
      selectedZone['city'],
      _text(selectedZone['name'], ''),
    );
    final selectedCountryCode =
        _text(selectedZone['country_code'], countryCode!).toUpperCase();
    if (selectedCountryCode != countryCode) {
      setState(() => error = 'La zona no corresponde al país seleccionado.');
      return;
    }

    final vehicleYear =
        year.text.trim().isEmpty ? null : int.tryParse(year.text.trim());
    if (year.text.trim().isNotEmpty && vehicleYear == null) {
      setState(() => error = 'El año del vehículo no es válido.');
      return;
    }

    setState(() {
      saving = true;
      error = null;
    });
    try {
      await supabase.rpc(
        'admin_update_driver_profile_v2',
        params: {
          'p_user_id': widget.userId,
          'p_full_name': fullName.text.trim(),
          'p_phone': phone.text.trim(),
          'p_account_status': accountStatus,
          'p_license_number': license.text.trim(),
          'p_city': selectedCity,
          'p_zone_id': zoneId,
          'p_approval_status': approvalStatus,
          'p_online_status': onlineStatus,
          'p_vehicle_type': vehicleType,
          'p_vehicle_brand': brand.text.trim(),
          'p_vehicle_model': model.text.trim(),
          'p_vehicle_color': color.text.trim(),
          'p_vehicle_plate': plate.text.trim(),
          'p_vehicle_year': vehicleYear,
          'p_channel': widget.channel,
        },
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = friendlyError(e);
        saving = false;
      });
    }
  }

  Future<void> _changeEmail() async {
    final user = _map(detail['user']);
    final newEmail = await showDriverEmailChangeFlow(
      context,
      userId: widget.userId,
      currentEmail: _text(user['email'], ''),
    );
    if (newEmail == null || !mounted) return;
    setState(() {
      detail = {
        ...detail,
        'user': {...user, 'email': newEmail},
      };
    });
  }

  Future<void> _openDriverAsset(String? path, {String? title}) async {
    final value = path?.trim() ?? '';
    if (value.isEmpty || !mounted) return;
    final name = (title == null || title.isEmpty)
        ? 'Vista previa del documento'
        : title;
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (previewContext) {
        final available = MediaQuery.sizeOf(previewContext);
        return Dialog(
          insetPadding: const EdgeInsets.all(16),
          backgroundColor: const Color(0xFF111827),
          child: SizedBox(
            width: available.width - 32,
            height: available.height * .84,
            child: AdminDocumentViewer(
              path: value,
              title: name,
              onClose: () => Navigator.pop(previewContext),
            ),
          ),
        );
      },
    );
  }

  Future<void> _reviewDocument(
    Map<String, dynamic> document,
    String newStatus,
  ) async {
    if (saving) return;
    final documentId = document['id']?.toString();
    if (documentId == null || documentId.isEmpty) return;
    final label = _friendlyDriverDocumentType(document['document_type']);
    final rejecting = newStatus == 'rejected';
    final asking = rejecting && document['status'] == 'verified';
    final note = TextEditingController();
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(asking ? 'Pedir otra foto: $label' : rejecting ? 'Rechazar $label' :
            newStatus == 'verified' ? 'Aprobar $label' :
            'Volver a revisar $label'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(rejecting
                ? 'Indica por qué. $kPhotoDisconnectText'
                : 'Solo cambiará el estado de este documento. '
                  'La aprobación general del conductor se hace por separado.'),
            if (rejecting) ...[
              const SizedBox(height: 12),
              TextField(
                controller: note,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Motivo del rechazo',
                  hintText: 'Ej.: foto ilegible o documento incorrecto',
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(asking ? 'Pedir otra foto' : rejecting ? 'Confirmar rechazo' :
                newStatus == 'verified' ? 'Aprobar documento' :
                'Reabrir revisión'),
          ),
        ],
      ),
    );
    final reason = note.text.trim();
    note.dispose();
    if (accepted != true || !mounted) return;
    if (rejecting && reason.length < 5) {
      setState(() => error = 'Indica un motivo de rechazo de al menos cinco caracteres.');
      return;
    }

    // Preserve all document metadata: admins only change its review status.
    final oldNotes = (document['notes']?.toString() ?? '').trim();
    final newNotes = rejecting
        ? (oldNotes.isEmpty ? 'Motivo del rechazo: $reason'
            : '$oldNotes\nMotivo del rechazo: $reason')
        : oldNotes;
    final expires = DateTime.tryParse(
      document['expires_at']?.toString() ?? '',
    );
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await supabase.rpc(
        'admin_upsert_driver_document_v2',
        params: {
          'p_document_id': documentId,
          'p_driver_id': widget.userId,
          'p_document_type': document['document_type']?.toString() ?? '',
          'p_document_number': document['document_number']?.toString() ?? '',
          'p_document_url': document['document_url']?.toString() ?? '',
          'p_status': newStatus,
          'p_expires_at': expires?.toUtc().toIso8601String(),
          'p_notes': newNotes,
          'p_channel': widget.channel,
        },
      );
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(
            '$label: ${_friendlyDocumentStatus(newStatus)}.',
          )),
        );
      }
    } catch (e) {
      if (mounted) setState(
        () => error = 'No se pudo actualizar el documento. $e',
      );
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  bool _isManualIdentityDocument(Map<String, dynamic> document) {
    if (_text(document['verification_method'], '').toLowerCase() != 'manual') {
      return false;
    }
    final type = _text(document['document_type'], '').toLowerCase();
    return const <String>{
      'identity_card',
      'national_id',
      'id_card',
      'identity',
      'carnet',
      'cedula',
      'cédula',
    }.contains(type) || type.contains('identity');
  }

  String _identityPartLabel(String slot) => switch (slot) {
        'front' => 'Carné, frente',
        'back' => 'Carné, reverso',
        'selfie' => 'Selfie',
        'profile' => 'Foto de perfil',
        _ => 'Fotografía',
      };

  Future<void> _reviewIdentityPart(
    Map<String, dynamic> document,
    String slot,
    String newStatus,
  ) async {
    if (saving) return;
    final documentId = document['id']?.toString();
    if (documentId == null || documentId.isEmpty) return;

    final parts = _map(document['review_parts']);
    final entry = slot == 'profile'
        ? driverFacePhotoPart(parts, _map(detail['driver'])['profile_photo_path'])
        : _map(parts[slot]);
    final version = int.tryParse(_text(entry['version'], '0')) ?? 0;
    final label = _identityPartLabel(slot);
    final rejecting = newStatus == 'rejected';
    final asking = rejecting && _text(entry['status'], '') == 'approved';
    final note = TextEditingController();

    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          asking
              ? 'Pedir otra foto: $label'
              : rejecting
              ? 'Rechazar $label'
              : newStatus == 'approved'
                  ? 'Aprobar $label'
                  : 'Reabrir $label',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              rejecting
                  ? 'Solo se rechazará esta fotografía. Las demás evidencias aprobadas conservarán su estado. $kPhotoDisconnectText'
                  : 'Solo cambiará el estado de $label. No se modifican las demás fotografías.',
            ),
            if (rejecting) ...[
              const SizedBox(height: 12),
              TextField(
                controller: note,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Motivo del rechazo',
                  hintText: 'Ej.: foto borrosa, cortada o no corresponde',
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              asking
                  ? 'Pedir otra foto'
                  : rejecting
                  ? 'Confirmar rechazo'
                  : newStatus == 'approved'
                      ? 'Aprobar fotografía'
                      : 'Reabrir revisión',
            ),
          ),
        ],
      ),
    );

    final reason = note.text.trim();
    note.dispose();
    if (accepted != true || !mounted) return;
    if (rejecting && reason.length < 5) {
      setState(() {
        error = 'Indica un motivo de rechazo de al menos cinco caracteres.';
      });
      return;
    }

    setState(() {
      saving = true;
      error = null;
    });
    try {
      await supabase.rpc(
        'admin_driver_kyc_bolivia_manual_review_part',
        params: {
          'p_document_id': documentId,
          'p_slot': slot,
          'p_status': newStatus,
          'p_reason': rejecting ? reason : null,
          'p_expected_version': version,
          'p_channel': widget.channel,
        },
      );
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '$label: ' +
                  _friendlyDocumentStatus(newStatus) +
                  '. Las demás evidencias no cambiaron.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = 'No se pudo actualizar $label. $e';
        });
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget _identityPartReviewCard(
    Map<String, dynamic> document,
    String slot,
  ) {
    final parts = _map(document['review_parts']);
    final entry = slot == 'profile'
        ? driverFacePhotoPart(parts, _map(detail['driver'])['profile_photo_path'])
        : _map(parts[slot]);
    final path = _text(entry['path'], '');
    if (path.isEmpty) return const SizedBox.shrink();

    final status = _text(entry['status'], 'pending').toLowerCase();
    final reason = _text(entry['reason'], '');
    return _photoCard(
      label: _identityPartLabel(slot),
      path: path,
      status: status,
      reason: reason,
      onView: () => _openDriverAsset(path, title: _identityPartLabel(slot)),
      onUpdate: () => _updateDocumentPart(document, slot),
      onReview: (to) => _reviewIdentityPart(document, slot, to),
    );
  }


  Future<void> _reviewLicensePart(
    Map<String, dynamic> document,
    String slot,
    String status, {
    bool generic = false,
  }) async {
    if (saving) return;
    final id = _text(document['id'], '');
    if (id.isEmpty) return;
    final label = generic
        ? switch (slot) {
            'front' => 'Frente del documento',
            'back' => 'Reverso del documento',
            _ => 'Fotografía facial',
          }
        : slot == 'front' ? 'Frente de la licencia' : 'Reverso de la licencia';
    final rejecting = status == 'rejected';
    final asking = rejecting && (generic
        ? _text(_map(_map(document['review_parts'])[slot])['status'], '') == 'approved'
        : driverLicensePartStatus(document, slot) == 'approved');
    final note = TextEditingController();
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(asking ? 'Pedir otra foto: $label' : rejecting ? 'Rechazar $label'
            : status == 'approved' ? 'Aprobar $label' : 'Reabrir $label'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Solo cambiará esta fotografía. La otra cara conservará '
              'su estado y no tendrá que volver a cargarse.',
            ),
            if (rejecting) ...[
              const SizedBox(height: 8),
              const Text(kPhotoDisconnectText),
              const SizedBox(height: 12),
              TextField(
                controller: note,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Motivo del rechazo',
                  hintText: 'Ej.: fotografía ilegible o cortada',
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(asking ? 'Pedir otra foto' : rejecting ? 'Confirmar rechazo'
                : status == 'approved' ? 'Aprobar fotografía' : 'Reabrir revisión'),
          ),
        ],
      ),
    );
    final reason = note.text.trim();
    note.dispose();
    if (!mounted || accepted != true) return;
    if (rejecting && reason.length < 5) {
      setState(() => error = 'Indica un motivo de al menos cinco caracteres.');
      return;
    }
    final entry = _map(_map(document['review_parts'])[slot]);
    final version = int.tryParse(_text(entry['version'], '0')) ?? 0;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await supabase.rpc(
        generic ? 'admin_driver_document_review_part_v2'
                : 'admin_driver_license_review_part', params: {
        'p_document_id': id,
        'p_slot': slot,
        'p_status': status,
        'p_reason': rejecting ? reason : null,
        'p_expected_version': version,
        'p_channel': widget.channel,
      });
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$label: ${_friendlyDocumentStatus(status)}.')),
        );
      }
    } catch (e) {
      if (mounted) setState(() {
        error = 'No se pudo revisar $label. $e';
      });
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget _licensePartReviewCard(
    Map<String, dynamic> document,
    String slot, {
    bool generic = false,
  }) {
    final front = slot == 'front';
    final path = _text(
      document[switch (slot) {
        'front' => 'front_object_path',
        'back' => 'back_object_path',
        _ => 'selfie_object_path',
      }], '');
    final entry = _map(_map(document['review_parts'])[slot]);
    final status = generic
        ? _text(entry['status'], 'pending').toLowerCase()
        : driverLicensePartStatus(document, slot);
    final label = generic
        ? (slot == 'selfie' ? 'Selfie' : '${_friendlyDriverDocumentType(document['document_type'])}, ${front ? 'frente' : 'reverso'}')
        : front ? 'Licencia, frente' : 'Licencia, reverso';
    final reason = _text(entry['reason'], '');

    return _photoCard(
      label: label,
      path: path,
      status: status,
      reason: reason,
      onView: () => _openDriverAsset(path, title: label),
      onUpdate: () => _updateDocumentPart(document, slot),
      onReview: (to) => _reviewLicensePart(document, slot, to, generic: generic),
    );
  }

  /// `.dc`: la foto, su nombre, el estado y lo que se puede hacer con ella.
  Widget _photoCard({
    required String label,
    required String path,
    required String status,
    required String reason,
    required VoidCallback onView,
    VoidCallback? onUpdate,
    ValueChanged<String>? onReview,
    bool reviewWithoutPhoto = false,
    String? updateTip,
    String? statusLabel,
    bool canReopen = true,
    List<Widget> extra = const [],
  }) {
    Widget action(String tip, IconData icon, Color color, VoidCallback? onPressed) => IconButton(
          tooltip: tip,
          onPressed: onPressed,
          icon: Icon(icon, size: 19, color: color),
          constraints: const BoxConstraints.tightFor(width: 30, height: 32),
          padding: EdgeInsets.zero,
        );
    return Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: _detailBorder)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          height: 78,
          width: double.infinity,
          child: path.isEmpty
              ? const ColoredBox(color: Color(0xFFEEF2F7), child: Icon(Icons.badge_outlined, size: 34, color: Color(0xFFD5DBE7)))
              : AdminDocumentThumbnail(path: path, size: double.infinity, height: 78, onTap: onView),
        ),
        const SizedBox(height: 7),
        Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _detailDark)),
        if (status.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: SvChip(statusLabel ?? (status == 'missing' ? 'Falta' : _friendlyDocumentStatus(status)),
                status == 'approved' ? svGreen : status == 'rejected' ? svRed : status == 'missing' ? svGray : svAmber),
          ),
        if (reason.isNotEmpty && status == 'rejected')
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('Motivo: $reason', style: const TextStyle(color: Color(0xFFB42318), fontSize: 11, fontWeight: FontWeight.w700)),
          ),
        const SizedBox(height: 6),
        if (path.isEmpty && status != 'missing')
          const Text('Fotografía no cargada', style: TextStyle(color: _detailMuted, fontSize: 11)),
        Wrap(children: [
          if (path.isNotEmpty) action('Ver', Icons.visibility_outlined, _detailDark, onView),
          if (onUpdate != null && (path.isNotEmpty || status == 'missing'))
            updateTip == null
                ? action('Actualizar', Icons.upload_file_outlined, _detailBlue, saving ? null : onUpdate)
                : action(updateTip, Icons.upload_file_outlined, _detailBlue, saving ? null : onUpdate),
          if (onReview != null && (path.isNotEmpty || reviewWithoutPhoto)) ...[
            if (status != 'approved') action('Aprobar', Icons.check_circle_outline, svGreen, saving ? null : () => onReview('approved')),
            if (status == 'approved')
              action('Pedir otra foto', Icons.add_a_photo_outlined, svRed, saving ? null : () => onReview('rejected'))
            else if (status != 'rejected')
              action('Rechazar', Icons.cancel_outlined, svRed, saving ? null : () => onReview('rejected')),
            if (canReopen && status != 'pending' && status != 'approved')
              action('Reabrir', Icons.restart_alt_rounded, _detailDark, saving ? null : () => onReview('pending')),
          ],
        ]),
        ...extra,
      ]),
    );
  }

  /// Lo que se le pide volver a subir (viene con el resumen).
  List<Map<String, dynamic>> get _photoRequests => _maps(_row['photo_requests']);

  Future<void> _photoRpc(String name, Map<String, dynamic> params, String done, String failed) async {
    setState(() { saving = true; error = null; });
    try {
      await supabase.rpc(name, params: {'p_driver_id': widget.userId, ...params, 'p_channel': widget.channel});
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done)));
    } catch (e) {
      if (mounted) setState(() => error = '$failed ${friendlyError(e)}');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  /// Motivo (cinco caracteres como mínimo) antes de rechazar o pedir una foto.
  Future<String?> _askPhotoReason(String title, String button) => showDialog<String>(
        context: context,
        builder: (_) => _PhotoReasonDialog(title: title, button: button),
      );

  Future<void> _requestProfilePhoto() async {
    if (saving) return;
    final reason = await _askPhotoReason('Pedir otra foto de perfil', 'Pedir otra foto');
    if (reason == null || !mounted) return;
    await _photoRpc('admin_driver_request_profile_photo_v1', {'p_reason': reason},
        'Foto de perfil pedida.', 'No se pudo pedir la foto.');
  }

  Future<void> _reviewVehiclePhoto(String path, String status, {bool asking = false}) async {
    if (saving) return;
    String? reason;
    if (status == 'rejected') {
      reason = await _askPhotoReason(asking ? 'Pedir otra foto del vehículo' : 'Rechazar foto del vehículo',
          asking ? 'Pedir otra foto' : 'Rechazar foto');
      if (reason == null || !mounted) return;
    }
    await _photoRpc('admin_driver_vehicle_photos_review_v1', {'p_path': path, 'p_status': status, 'p_reason': reason},
        status == 'approved' ? 'Foto del vehículo aprobada.' : 'Foto del vehículo pedida otra vez.',
        'No se pudo revisar la foto.');
  }

  Future<void> _requestVehiclePhoto() async {
    if (saving) return;
    final reason = await _askPhotoReason('Pedir foto del vehículo', 'Pedir foto al conductor');
    if (reason == null || !mounted) return;
    await _photoRpc('admin_driver_vehicle_photos_request_v1', {'p_reason': reason},
        'Foto del vehículo pedida.', 'No se pudo pedir la foto.');
  }

  /// El administrador sube otra foto del vehículo: queda aprobada. Los datos no se tocan.
  Future<void> _replaceVehiclePhoto(String? oldPath) async {
    if (saving) return;
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 86, maxWidth: 2200);
    if (file == null) return;
    final ext = _driverPhotoExtension(file.name);
    if (ext == null) {
      setState(() => error = 'Usa una foto en JPG, PNG o WebP.');
      return;
    }
    setState(() { saving = true; error = null; });
    final path = '${widget.userId}/vehicle/admin-${DateTime.now().millisecondsSinceEpoch}.$ext';
    try {
      await supabase.storage.from('driver-onboarding').uploadBinary(path, await file.readAsBytes(),
          fileOptions: FileOptions(contentType: _driverPhotoContentType(ext), upsert: false));
    } catch (e) {
      if (mounted) setState(() { error = 'No se pudo subir la foto. ${friendlyError(e)}'; saving = false; });
      return;
    }
    await _photoRpc('admin_driver_vehicle_photos_replace_v1', {'p_old_path': oldPath, 'p_new_path': path},
        'Foto del vehículo actualizada.', 'No se pudo cambiar la foto.');
  }

  Widget _vehiclePhotosSection(List<String> paths, bool hasVehicle) {
    final review = vehiclePhotoReview;
    final photos = review == null
        ? [for (final p in paths) <String, dynamic>{'path': p}]
        : _maps(review['photos']);
    final waiting = review?['waiting'] == true;
    final manage = review != null && hasVehicle;
    final cards = <Widget>[
      for (var i = 0; i < photos.length; i++)
        () {
          final path = _text(photos[i]['path'], '');
          final status = _text(photos[i]['status'], '');
          final label = 'Foto ${i + 1}';
          return _photoCard(
            label: label,
            path: path,
            status: review == null ? '' : status,
            statusLabel: switch (status) { 'approved' => 'Aprobada', 'rejected' => 'Rechazada', _ => 'Por revisar' },
            reason: _text(photos[i]['reason'], ''),
            canReopen: false,
            onView: () => _openDriverAsset(path, title: label),
            onUpdate: manage ? () => _replaceVehiclePhoto(path) : null,
            onReview: !manage ? null : (to) => _reviewVehiclePhoto(path, to, asking: status == 'approved'),
            extra: [
              if (manage && status == 'rejected' && waiting)
                const Text('Esperando la foto nueva', style: TextStyle(fontSize: 11, color: _detailMuted)),
            ],
          );
        }(),
      if (photos.isEmpty && manage)
        _photoCard(
          label: 'Foto del vehículo',
          path: '',
          status: 'missing',
          reason: '',
          onView: () {},
          extra: [
            if (waiting) const Text('Esperando la foto nueva', style: TextStyle(fontSize: 11, color: _detailMuted)),
            TextButton(onPressed: saving ? null : () => _replaceVehiclePhoto(null), child: const Text('Cargar foto')),
            if (!waiting)
              TextButton(onPressed: saving ? null : _requestVehiclePhoto, child: const Text('Pedir foto al conductor')),
          ],
        ),
    ];
    return _Section(
      title: 'Fotos del vehículo',
      icon: Icons.directions_car_outlined,
      child: cards.isEmpty
          ? const Text('No hay fotos del vehículo cargadas.', style: TextStyle(fontSize: 12.5, color: _detailMuted))
          : _photos(cards),
    );
  }

  Map<String, dynamic> get _row => _map(summary['row']);

  String get _driverName => _text(_map(detail['user'])['full_name'], _text(_map(detail['user'])['email'], 'Conductor'));

  void _go(String tab) => setState(() => _tab = tab);

  Future<void> _setApproval(String status) async {
    if (saving) return;
    setState(() { saving = true; error = null; });
    try {
      await supabase.rpc('admin_set_driver_approval_v2',
          params: {'p_user_id': widget.userId, 'p_status': status, 'p_channel': widget.channel});
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$_driverName: ${_approvalLabel(status).toLowerCase()}.')));
      }
    } catch (e) {
      if (mounted) setState(() => error = friendlyError(e));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  List<Widget> _driverHead(Map<String, dynamic> user) {
    final status = _text(_map(detail['driver'])['approval_status'], 'pending');
    final phoneText = _text(user['phone'], ''), hasPhone = personPhoneDigits(phoneText).isNotEmpty;
    final (now, color) = driverNow({'approval_status': status, ..._row});
    final money = summary['money'] == true, code = _text(summary['currency_code'], '');
    final level = _map(summary['level']), metrics = _map(level['metrics']), rating = _map(detail['rating_summary']);
    final pending = _maps(detail['documents']).where((d) => !const {'verified', 'approved'}.contains(d['status'])).length;
    Widget act(String label, IconData icon, String to, {bool main = false, bool danger = false}) {
      void run() => danger ? confirmDriverStatus(context, _driverName, to, () => _setApproval(to)) : _setApproval(to);
      return main
          ? FilledButton.icon(onPressed: saving ? null : run, icon: Icon(icon, size: 18), label: Text(label))
          : danger
              ? OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: svRed),
                  onPressed: saving ? null : run, icon: Icon(icon, size: 18), label: Text(label))
              : TextButton.icon(onPressed: saving ? null : run, icon: Icon(icon, size: 18), label: Text(label));
    }

    return [
      _PersonHead(
        avatar: PersonAvatar(_driverName, dot: driverDot(_row), size: 56),
        chips: [
          SvChip(now, color),
          if (_levelName(level['level']).isNotEmpty) SvChip('Nivel ${_levelName(level['level'])}', svPurple),
          for (final i in driverIssues(_row))
            if (driverIssueName(i) != now) SvChip(driverIssueName(i), driverIssueColor(i)),
        ],
        line: '${phoneText.isEmpty ? 'Sin teléfono' : phoneText} · desde ${_date(user['created_at']).split(' ').first}',
        icons: [
        if (hasPhone) ...[
          IconButton(tooltip: 'Llamar', onPressed: () => callPerson(phoneText), icon: const Icon(Icons.call_outlined, size: 20, color: svBlue)),
          IconButton(tooltip: 'WhatsApp', onPressed: () => openPersonWhatsApp(phoneText), icon: const Icon(Icons.chat_outlined, size: 20, color: svGreen)),
        ],
        if (widget.canChangeEmail)
          IconButton(
            tooltip: 'Escribir por Soporte',
            onPressed: () => showPersonSupportChat(context, channel: widget.channel, userId: widget.userId, name: _driverName),
            icon: const Icon(Icons.support_agent_rounded, size: 20, color: svBlue),
          ),
      ]),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        if (status != 'approved' && widget.can('drivers.approve'))
          act(status == 'pending' ? 'Aprobar conductor' : 'Volver a activar', status == 'pending' ? Icons.check_rounded : Icons.replay_rounded, 'approved', main: true),
        if (status == 'pending' && widget.can('drivers.reject')) act('Rechazar', Icons.close_rounded, 'rejected', danger: true),
        if (status == 'approved' && widget.can('drivers.suspend')) act('Suspender', Icons.block_rounded, 'suspended', danger: true),
        if (status != 'pending' && widget.can('drivers.suspend')) act('Pasar a pendiente', Icons.schedule_rounded, 'pending'),
      ]),
      const SizedBox(height: 12),
      PersonFigures([
        ('Nota', RatingText(rating['average'], figure: true, none: (num.tryParse(_text(rating['count'], '0')) ?? 0) == 0)),
        ('Pedidos', PersonFigures.text(_text(summary['done'], '—'))),
        ('Responde', PersonFigures.text(metrics['response_rate'] == null ? '—' : '${_percent(metrics['response_rate'])} %')),
        if (money) ('Plan', PersonFigures.text(_text(_row['plan'], '—').replaceFirst(RegExp('^Plan '), ''))),
        if (money) ('Saldo', PersonFigures.text(adminMoney(_row['balance'], code), (num.tryParse(_text(_row['balance'], '0')) ?? 0) < 0 ? svRed : svInk)),
      ]),
      const SizedBox(height: 8),
      CountTabs(
        tabs: [
          for (final t in ['Resumen', 'Documentos', 'Servicios', 'Datos y vehículo', 'Viajes', if (money) 'Dinero', 'Historial'])
            (t, t, t == 'Documentos' && pending > 0 ? pending : null),
        ],
        value: _tab ?? 'Resumen',
        onChanged: _go,
      ),
      const SizedBox(height: 14),
    ];
  }

  static String _percent(Object? value) => (num.tryParse('$value') ?? 0).round().toString();

  static String _levelName(Object? key) => switch ('$key') { 'inicio' => 'Inicio', 'pro' => 'Pro', 'elite' => 'Élite', _ => '' };

  /// `.dcs`: columnas de 132 como mínimo que llenan el ancho.
  Widget _photos(List<Widget> cards) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: LayoutBuilder(builder: (_, box) {
          final columns = ((box.maxWidth + 10) / 142).floor().clamp(1, 8);
          final width = ((box.maxWidth - 10.0 * (columns - 1)) / columns).floorToDouble();
          return Wrap(spacing: 10, runSpacing: 10, children: [
            for (final card in cards) SizedBox(width: width, child: card),
          ]);
        }),
      );

  Widget _check(bool? ok, String title, String text, {String? action, String? tab}) => Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: adminUiLine))),
        child: Row(children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
                color: ok == true ? const Color(0xFFDDF8EA) : ok == null ? const Color(0xFFFFEED0) : const Color(0xFFFEE4E2),
                shape: BoxShape.circle),
            child: Icon(ok == true ? Icons.check_rounded : ok == null ? Icons.schedule_rounded : Icons.close_rounded,
                size: 16, color: ok == true ? svGreen : ok == null ? svAmber : svRed),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: _detailDark)),
              if (text.isNotEmpty) Text(text, style: const TextStyle(fontSize: 12, color: _detailMuted)),
            ]),
          ),
          if (tab != null) TextButton(onPressed: () => _go(tab), child: Text(action ?? 'Ver')),
        ]),
      );

  List<Widget> _summaryTab() {
    if (_row.isEmpty) {
      return const [SvNote('No se pudo leer el resumen. Cierra la ficha y vuelve a abrirla.', svAmber, Icons.info_outline_rounded)];
    }
    final issues = driverIssues(_row).toSet(), money = summary['money'] == true, code = _text(summary['currency_code'], '');
    final status = _text(_row['approval_status'], ''), account = status == 'approved' && _row['account_status'] == 'active' && !issues.contains('sancion');
    final services = [for (final k in (_row['services'] as List? ?? const [])) driverServiceNames[k]?.$1].whereType<String>();
    final documents = issues.intersection({'documento', 'documento_vencido', 'sin_documentos', 'documento_rechazado', 'por_revisar'});
    final debt = num.tryParse(_text(_row['debt_total'], '0')) ?? 0;
    final level = _map(summary['level']), metrics = _map(level['metrics']);
    final place = _map(summary['position']);
    final lat = num.tryParse('${place['latitude']}')?.toDouble(), lng = num.tryParse('${place['longitude']}')?.toDouble();
    final checks = _Section(
      title: '¿Puede recibir pedidos?',
      icon: Icons.fact_check_outlined,
      child: Column(children: [
        _check(account, 'Cuenta aprobada', account ? '' : issues.contains('sancion')
            ? 'Sancionado hasta ${_date(_row['suspended_until'])}' : status == 'approved' ? 'La cuenta está suspendida' : _approvalLabel(status)),
        _check(documents.isEmpty, 'Documentos', documents.isEmpty ? 'En orden' : documents.map(driverIssueName).join(', '), tab: documents.isEmpty ? null : 'Documentos'),
        if (issues.contains('foto_pedida'))
          _check(false, 'Falta que mande una foto', [
            for (final r in _photoRequests)
              '${_text(r['label'], 'Foto')}${_text(r['reason'], '').isEmpty ? '' : ': ${_text(r['reason'], '')}'}',
          ].join(' · '), tab: 'Documentos'),
        _check(services.isNotEmpty, 'Servicios autorizados', services.isEmpty ? 'Ninguno' : services.join(', '), action: 'Cambiar', tab: 'Servicios'),
        _check(!issues.contains('plan'), 'Suscripción', issues.contains('plan') ? 'La ciudad pide un plan y no tiene uno vigente' : 'En orden', tab: money ? 'Dinero' : null),
        _check(!issues.contains('deuda'), 'Deuda dentro del tope', !money ? '' : debt > 0
            ? 'Debe ${adminMoney(debt, code)} de ${adminMoney(_row['debt_limit'], code)}' : 'Sin deuda'),
        _check(_row['push_active'] == true, 'Avisos en su teléfono', _row['push_active'] == true ? 'Activos' : 'No le suenan los pedidos'),
        _check(_text(_row['now_state'], '').isEmpty ? null : true, 'Conectado', _text(_row['now_state'], '').isEmpty ? driverLastSeen(_row) : driverNow(_row).$1),
      ]),
    );
    double part(Object? v, num top) => (num.tryParse('$v') ?? 0) / top;
    final performance = _Section(
      title: 'Rendimiento · ${_text(level['window_days'], '30')} días',
      icon: Icons.insights_rounded,
      child: Column(children: [
        PersonBar('Responde', metrics['response_rate'] == null ? '—' : '${_percent(metrics['response_rate'])} %', part(metrics['response_rate'], 100)),
        PersonBar('Viajes', _text(metrics['trips'], '0'), part(metrics['trips'], (num.tryParse('${_map(_map(level['thresholds'])['elite'])['trips']}') ?? 30))),
        PersonBar('Nota', metrics['rating'] == null ? '—' : (num.tryParse('${metrics['rating']}') ?? 0).toStringAsFixed(1).replaceAll('.', ','), part(metrics['rating'], 5)),
        PersonBar('Cancela', metrics['cancel_rate'] == null ? '—' : '${_percent(metrics['cancel_rate'])} %', part(metrics['cancel_rate'], 100)),
      ]),
    );
    final where = _Section(
      title: 'Dónde está',
      icon: Icons.location_on_outlined,
      child: lat == null || lng == null
          ? const Text('Desconectado. Su ubicación se ve solo cuando está conectado.', style: TextStyle(fontSize: 12.5, color: _detailMuted))
          : ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                height: 170,
                child: FlutterMap(options: MapOptions(initialCenter: LatLng(lat, lng), initialZoom: 15), children: [
                  const AdminMapTiles(),
                  MarkerLayer(markers: [
                    Marker(point: LatLng(lat, lng), width: 36, height: 36,
                        child: Container(
                          decoration: BoxDecoration(color: driverNow(_row).$2, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3)),
                          child: const Icon(Icons.two_wheeler_rounded, size: 18, color: Colors.white),
                        )),
                  ]),
                  const AdminMapAttribution(),
                ]),
              ),
            ),
    );
    return [
      AdminDriverWorkCard(workModes),
      LayoutBuilder(builder: (_, box) => box.maxWidth < 680
          ? Column(children: [checks, performance, where])
          : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: checks),
              const SizedBox(width: 12),
              Expanded(child: Column(children: [performance, where])),
            ])),
    ];
  }

  List<Widget> _tripsTab() {
    final rows = _maps(summary['services']), money = summary['money'] == true, code = _text(summary['currency_code'], '');
    if (rows.isEmpty) return const [PeopleEmpty('Todavía no hizo viajes.', icon: Icons.route_rounded)];
    return [
      PersonFigures([
        ('Completados', PersonFigures.text(_text(summary['done'], '0'))),
        ('Cancelados', PersonFigures.text(_text(summary['cancelled'], '0'))),
        if (money) ('Cobrado este mes', PersonFigures.text(adminMoney(_map(summary['earned'])['month'], code))),
      ]),
      const SizedBox(height: 8),
      PersonServiceTile.box([
        for (final r in rows)
          PersonServiceTile(r, last: r == rows.last, onOpen: !widget.can('trips.view') ? null : () => showServiceDialog(context,
              channel: widget.channel, id: _text(r['id']), superAdmin: widget.canChangeEmail, onChanged: _load)),
      ]),
      if (rows.length >= 30)
        const Padding(padding: EdgeInsets.only(top: 10), child: Text('Se muestran los 30 más recientes.', style: TextStyle(fontSize: 12, color: _detailMuted))),
    ];
  }

  Map<String, dynamic> get _zoneRow => zones.firstWhere((z) => z['id']?.toString() == _map(detail['driver'])['zone_id']?.toString(), orElse: () => const {});

  Future<void> _choosePlan(Map<String, dynamic> person) async {
    try {
      final groups = _map(await supabase.rpc('admin_subscription_groups_v1', params: {'p_zone_key': _zoneRow['zone_key']}));
      final partner = _text(_map(detail['partner'])['id'], '');
      final own = _maps(groups['partners']).where((g) => partner.isNotEmpty && g['partner_id']?.toString() == partner);
      final plans = _maps((own.isEmpty ? _map(groups['general']) : own.first)['plans']);
      if (!mounted) return;
      if (plans.isEmpty) {
        setState(() => error = 'Esta ciudad todavía no tiene planes.');
        return;
      }
      final code = _text(summary['currency_code'], '');
      if (await assignDriverPlan(context, channel: widget.channel, driver: person, plans: plans, money: (v) => adminMoney(v, code))) await _load();
    } catch (e) {
      if (mounted) setState(() => error = friendlyError(e));
    }
  }

  List<Widget> _moneyTab(Map<String, dynamic> subscription) {
    final code = _text(summary['currency_code'], ''), earned = _map(summary['earned']), balance = _row['balance'];
    final plan = _text(_row['plan'], ''), movements = _maps(summary['movements']);
    final person = {'driver_id': widget.userId, 'full_name': _driverName, 'plan_id': subscription['plan_id']};
    return [
      PersonFigures([
        ('Saldo', PersonFigures.text(adminMoney(balance, code), (num.tryParse('$balance') ?? 0) < 0 ? svRed : svInk)),
        ('Cobrado hoy', PersonFigures.text(adminMoney(earned['day'], code))),
        ('7 días', PersonFigures.text(adminMoney(earned['week'], code))),
        ('Este mes', PersonFigures.text(adminMoney(earned['month'], code))),
      ]),
      const SizedBox(height: 12),
      _Section(
        title: 'Suscripción',
        icon: Icons.workspace_premium_outlined,
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(plan.isEmpty ? 'Sin plan' : plan, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _detailDark)),
              Text(plan.isEmpty ? 'No tiene plan vigente.' : '${driverPlanLeft(_row['plan_expires_at'])} · ${_date(_row['plan_expires_at'])}',
                  style: const TextStyle(fontSize: 12.5, color: _detailMuted)),
            ]),
          ),
          if (widget.canChangeEmail) ...[
            const SizedBox(width: 8),
            OutlinedButton(
              style: _smallButton,
              onPressed: saving ? null : () => _choosePlan(person),
              child: Text(plan.isEmpty ? 'Asignar plan' : 'Cambiar')),
            const SizedBox(width: 6),
            if (plan.isEmpty)
              TextButton.icon(
                style: _smallButton,
                onPressed: () async { if (await grantDriverGift(context, channel: widget.channel, driver: person)) await _load(); },
                icon: const Icon(Icons.card_giftcard_rounded, size: 17), label: const Text('Dar regalo'))
            else
              TextButton(
                style: _smallButton,
                onPressed: () async { if (await removeDriverSubscription(context, channel: widget.channel, driver: person)) await _load(); },
                child: const Text('Quitar')),
          ],
        ]),
      ),
      _Section(
        title: 'Últimos movimientos',
        icon: Icons.receipt_long_rounded,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (movements.isEmpty) const Text('Sin movimientos.', style: TextStyle(fontSize: 12.5, color: _detailMuted)),
          for (final m in movements) PersonMovementTile(m, adminMoney(m['amount'], code), last: m == movements.last),
        ]),
      ),
      if (widget.canChangeEmail && widget.can('payments.adjust_wallet') && _zoneRow['id'] != null)
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () async {
              if (await adjustPersonWallet(context, zoneId: _text(_zoneRow['id']), userId: widget.userId, name: _driverName, balance: balance ?? 0, currency: code)) await _load();
            },
            icon: const Icon(Icons.tune_rounded, size: 18), label: const Text('Ajustar saldo')),
        ),
    ];
  }

  static const _smallButton = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size(0, 36)),
      padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 12)));

  Widget _historyTab() {
    final rows = _maps(summary['log']);
    if (rows.isEmpty) return const PeopleEmpty('Todavía no hay cambios anotados.', icon: Icons.history_rounded);
    return Column(children: [
      for (final r in rows)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(padding: EdgeInsets.only(top: 5), child: Icon(Icons.circle, size: 9, color: svBlue)),
            const SizedBox(width: 12),
            SizedBox(
                width: 84,
                child: Text(_logDay(r['created_at']), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: _detailDark))),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(driverLogText(r), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: _detailDark)),
                Text(_text(r['actor'], 'Sistema'), style: const TextStyle(fontSize: 11.5, color: _detailMuted)),
              ]),
            ),
          ]),
        ),
    ]);
  }

  /// «Hoy 10:12» o «22/12/2026».
  String _logDay(Object? raw) {
    final at = serviceDate(raw);
    if (at == null) return '—';
    final now = zoneNow();
    String two(int n) => n.toString().padLeft(2, '0');
    if (at.year == now.year && at.month == now.month && at.day == now.day) return 'Hoy ${two(at.hour)}:${two(at.minute)}';
    return '${two(at.day)}/${two(at.month)}/${at.year}';
  }

  @override
  Widget build(BuildContext context) {
    final user = _map(detail['user']);
    final driver = _map(detail['driver']);
    final vehicles = _maps(detail['vehicles']);
    final activeVehicle = vehicles.where((v) => v['is_active'] == true).isNotEmpty
        ? vehicles.firstWhere((v) => v['is_active'] == true)
        : (vehicles.isEmpty ? <String, dynamic>{} : vehicles.first);
    final profilePhotoPath = _text(driver['profile_photo_path'], '');
    final vehiclePhotos = activeVehicle['photo_paths'] is List
        ? (activeVehicle['photo_paths'] as List)
            .map((e) => e.toString().trim())
            .where(
              (e) =>
                  e.isNotEmpty &&
                  e != profilePhotoPath &&
                  e.contains('/vehicle/'),
            )
            .toList()
        : <String>[];

    final countriesByCode = <String, String>{};
    for (final zone in zones) {
      final code = _text(zone['country_code'], '').toUpperCase();
      if (code.isEmpty) continue;
      countriesByCode[code] = _text(zone['country'], code);
    }
    final countryCodes = countriesByCode.keys.toList()..sort();
    final selectedCountryCode =
        countryCodes.contains(countryCode) ? countryCode : null;
    final filteredZones = countryCode == null || countryCode!.isEmpty
        ? <Map<String, dynamic>>[]
        : zones
            .where(
              (z) =>
                  _text(z['country_code'], '').toUpperCase() == countryCode,
            )
            .toList()
          ..sort((a, b) {
            final ac = _text(a['city'], _text(a['name'], ''));
            final bc = _text(b['city'], _text(b['name'], ''));
            return ac.compareTo(bc);
          });
    final selectedZoneId = filteredZones.any(
      (z) => z['id']?.toString() == zoneId,
    )
        ? zoneId
        : null;
    final documents = _maps(detail['documents']);
    final verifications = _maps(detail['identity_verifications']);
    final rating = _map(detail['rating_summary']);
    final subscription = _map(detail['subscription']);
    final qa = _map(detail['qa']);
    final partner = _map(detail['partner']);

    // Una sola rejilla, en el orden de la maqueta: perfil, carné y licencia. La foto de perfil es
    // también la del reconocimiento facial: la copia del carné no sale aparte.
    const slots = ['front', 'back', 'selfie'];
    const slotOrder = {'profile': 0, 'front': 1, 'back': 2, 'selfie': 5};
    final photoCards = <(int, Widget)>[];
    final notes = <String>[];
    var hasProfileCard = false;
    for (final doc in documents) {
      final type = _text(doc['document_type'], '').toLowerCase();
      final manual = _isManualIdentityDocument(doc);
      final parts = _map(doc['review_parts']);
      if (type == 'driver_license') {
        photoCards.add((3, _licensePartReviewCard(doc, 'front')));
        photoCards.add((4, _licensePartReviewCard(doc, 'back')));
      } else if (!manual && _text(doc['requirement_id'], '').isNotEmpty &&
          const <String>['front', 'back', 'selfie'].any((slot) => parts.containsKey(slot))) {
        for (final slot in slots) {
          if (parts.containsKey(slot)) photoCards.add((slotOrder[slot]!, _licensePartReviewCard(doc, slot, generic: true)));
        }
      } else if (manual) {
        for (final slot in const ['profile', 'front', 'back']) {
          final card = _identityPartReviewCard(doc, slot);
          if (card is SizedBox) continue;
          if (slot == 'profile') hasProfileCard = true;
          photoCards.add((slotOrder[slot]!, card));
        }
      } else {
        // Documento sin revisión por foto: cada imagen, y se revisa el documento entero.
        final status = _text(doc['status'], 'pending').toLowerCase();
        final name = _friendlyDriverDocumentType(doc['document_type']);
        final images = [
          for (final slot in slots)
            if (_text(doc['${slot}_object_path'], '').isNotEmpty) (slot, _text(doc['${slot}_object_path'], '')),
        ];
        for (final (slot, path) in images.isEmpty ? [('front', '')] : images) {
          final label = '$name, ${switch (slot) { 'front' => 'frente', 'back' => 'reverso', _ => 'selfie' }}';
          photoCards.add((6, _photoCard(
            label: label,
            path: path,
            status: status == 'verified' ? 'approved' : status,
            reason: '',
            onView: () => _openDriverAsset(path, title: label),
            onReview: (to) => _reviewDocument(doc, to == 'approved' ? 'verified' : to),
            reviewWithoutPhoto: true,
          )));
        }
      }
      final note = _text(doc['rejection_reason'] ?? doc['notes'], '');
      if (!manual && doc['status']?.toString() == 'rejected' && note.isNotEmpty) {
        notes.add('${_friendlyDriverDocumentType(doc['document_type'])}: $note');
      }
    }
    if (!hasProfileCard && !loading) {
      final asked = _photoRequests.where((r) => r['kind'] == 'profile').firstOrNull;
      photoCards.add((0, _photoCard(
        label: 'Foto de perfil',
        path: profilePhotoPath,
        status: asked != null ? 'rejected' : profilePhotoPath.isEmpty ? 'missing' : '',
        statusLabel: asked != null ? 'Falta que mande una foto' : null,
        reason: _text(asked?['reason'], ''),
        extra: [
          if (asked == null && profilePhotoPath.isNotEmpty)
            TextButton(onPressed: saving ? null : _requestProfilePhoto, child: const Text('Pedir otra foto')),
        ],
        onView: () => _openDriverAsset(profilePhotoPath, title: 'Foto de perfil'),
        onUpdate: _changeProfilePhoto,
        updateTip: profilePhotoPath.isEmpty ? 'Agregar foto de perfil' : 'Actualizar foto de perfil',
      )));
    }
    final orderedCards = [
      for (var i = 0; i <= 6; i++)
        for (final card in photoCards)
          if (card.$1 == i) card.$2,
    ];
    final readInfo = [
      for (final doc in documents)
        AdminDocumentReadInfo(document: doc, read: readForDocument(documentReads, doc['id'])),
    ].where((info) => info.hasData).toList();

    return AdminWindow(
      scroll: false,
      title: loading ? 'Conductor' : _driverName,
      subtitle: loading
          ? 'Cargando su ficha…'
          : driverVehicle({...activeVehicle, 'vehicle': '${_text(activeVehicle['brand'], '')} ${_text(activeVehicle['model'], '')}'.trim()}),
      width: 940,
      closable: !saving,
      onClose: () => Navigator.pop(context, _reads > 1),
      actions: [
        TextButton(
          onPressed: saving ? null : () => Navigator.pop(context, _reads > 1),
          child: const Text('Cerrar'),
        ),
      ],
      child: loading
          ? const SizedBox(height: 160, child: Center(child: CircularProgressIndicator()))
          : error != null && detail.isEmpty
              ? Center(child: Text(error!, style: const TextStyle(color: Colors.red)))
              : SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (error != null)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF1F1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            error!,
                            style: const TextStyle(
                              color: Color(0xFFB42318),
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ..._driverHead(user),
                      if (_tab == 'Resumen') ..._summaryTab(),
                      if (_tab == 'Viajes') ..._tripsTab(),
                      if (_tab == 'Dinero') ..._moneyTab(subscription),
                      if (_tab == 'Historial') _historyTab(),
                      if (_tab == 'Documentos') AdminAutoApprovalBadge(driverId: widget.userId),
                      if (_tab == 'Datos y vehículo') _Section(
                        title: 'Persona',
                        icon: Icons.person_rounded,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _fieldGrid([
                              TextField(
                                controller: fullName,
                                decoration: const InputDecoration(labelText: 'Nombre completo'),
                              ),
                              TextField(
                                controller: phone,
                                decoration: const InputDecoration(labelText: 'Teléfono'),
                              ),
                              _emailField(_text(user['email'], ''), key: ValueKey('driver-email-${_text(user['email'], '')}')),
                              TextField(
                                controller: license,
                                decoration: InputDecoration(
                                  labelText: 'Número de licencia',
                                  helperText: license.text.trim().isEmpty && licenseReadHint != null
                                      ? 'Leído de la licencia: $licenseReadHint'
                                      : null,
                                ),
                              ),
                              AdminDropdownField<String>(
                                key: ValueKey('driver-zone-${countryCode ?? 'unselected'}'),
                                initialValue: selectedZoneId,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Ciudad',
                                  hintText: 'Selecciona una zona del país',
                                ),
                                items: filteredZones
                                    .map(
                                      (z) => DropdownMenuItem<String>(
                                        value: z['id']?.toString(),
                                        child: Text(
                                          _text(z['city'], _text(z['name'])) +
                                              (_text(z['name'], '') ==
                                                      _text(z['city'], '')
                                                  ? ''
                                                  : ' · ' + _text(z['name'])),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: countryCode == null || countryCode!.isEmpty
                                    ? null
                                    : (value) {
                                        setState(() {
                                          zoneId = value;
                                          final matches = zones.where(
                                            (z) => z['id']?.toString() == value,
                                          );
                                          if (matches.isNotEmpty) {
                                            countryCode = _text(
                                              matches.first['country_code'],
                                              countryCode!,
                                            ).toUpperCase();
                                          }
                                        });
                                      },
                              ),
                            ]),
                            if (widget.canChangeEmail)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: TextButton.icon(
                                  onPressed: _changeEmail,
                                  icon: const Icon(Icons.alternate_email_rounded, size: 18),
                                  label: const Text('Cambiar correo'),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (_tab == 'Servicios') _workPermissionPanel(),
                      if (_tab == 'Datos y vehículo') _Section(
                        title: 'Vehículo',
                        icon: Icons.two_wheeler_rounded,
                        child: _fieldGrid([
                          AdminDropdownField<String>(
                            initialValue: vehicleType,
                            decoration: const InputDecoration(labelText: 'Tipo'),
                            items: const [
                              DropdownMenuItem(value: 'motorcycle', child: Text('Moto')),
                              DropdownMenuItem(value: 'car', child: Text('Auto')),
                              DropdownMenuItem(value: 'xl', child: Text('XL')),
                            ],
                            onChanged: (value) {
                              if (value != null) setState(() => vehicleType = value);
                            },
                          ),
                          TextField(controller: brand, decoration: const InputDecoration(labelText: 'Marca')),
                          TextField(controller: model, decoration: const InputDecoration(labelText: 'Modelo')),
                          TextField(controller: color, decoration: const InputDecoration(labelText: 'Color')),
                          TextField(controller: plate, decoration: const InputDecoration(labelText: 'Placa')),
                          TextField(controller: year, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Año')),
                        ]),
                      ),
                      if (_tab == 'Datos y vehículo' && widget.can('drivers.edit'))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FilledButton.icon(
                              onPressed: loading || saving ? null : _save,
                              icon: saving
                                  ? const SizedBox.square(
                                      dimension: 16,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : const Icon(Icons.save_rounded, size: 17),
                              label: const Text('Guardar cambios'),
                            ),
                          ),
                        ),
                      if (_tab == 'Documentos') ...[
                        _photos(orderedCards),
                        const SvNote('Aprobar o rechazar una foto no cambia las demás.', svGray, Icons.info_outline_rounded),
                        for (final note in notes) SvNote(note, svRed, Icons.cancel_outlined),
                        const SizedBox(height: 4),
                        if (documents.isEmpty || readInfo.isNotEmpty)
                          _Section(
                            title: 'Lo que leyó el sistema',
                            icon: Icons.fact_check_outlined,
                            child: documents.isEmpty
                                ? const Text('Todavía no subió su carné.', style: TextStyle(fontSize: 12.5, color: _detailMuted))
                                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                    for (final info in readInfo)
                                      Padding(padding: EdgeInsets.only(bottom: info == readInfo.last ? 0 : 11), child: info),
                                  ]),
                          ),
                        _vehiclePhotosSection(vehiclePhotos, activeVehicle.isNotEmpty),
                        if (verifications.isNotEmpty)
                          _Section(
                            title: 'Historial de verificaciones de identidad',
                            icon: Icons.history_rounded,
                            child: Column(children: [
                              for (final v in verifications.take(3))
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 5),
                                  child: Row(children: [
                                    Expanded(
                                      child: Text('Intento de verificación manual · ${_date(v['created_at'])}',
                                          style: const TextStyle(fontSize: 12.5)),
                                    ),
                                    SvChip(_friendlyDocumentStatus(_text(v['status'], 'pending')), svGray),
                                  ]),
                                ),
                            ]),
                          ),
                      ],
                      if (_tab == 'Datos y vehículo') _Section(
                        title: 'Cuenta',
                        icon: Icons.insights_rounded,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          _fieldGrid([
                            AdminDropdownField<String>(
                              initialValue: accountStatus,
                              decoration: const InputDecoration(labelText: 'Estado de cuenta'),
                              items: const [
                                DropdownMenuItem(value: 'active', child: Text('Activa')),
                                DropdownMenuItem(value: 'suspended', child: Text('Suspendida')),
                                DropdownMenuItem(value: 'blocked', child: Text('Bloqueada')),
                              ],
                              onChanged: (value) {
                                if (value != null) setState(() => accountStatus = value);
                              },
                            ),
                            AdminDropdownField<String>(
                              initialValue: approvalStatus,
                              decoration: const InputDecoration(labelText: 'Aprobación conductor'),
                              items: const [
                                DropdownMenuItem(value: 'approved', child: Text('Aprobado')),
                                DropdownMenuItem(value: 'pending', child: Text('Pendiente')),
                                DropdownMenuItem(value: 'rejected', child: Text('Rechazado')),
                                DropdownMenuItem(value: 'suspended', child: Text('Suspendido')),
                              ],
                              onChanged: (value) {
                                if (value != null) setState(() => approvalStatus = value);
                              },
                            ),
                            AdminDropdownField<String>(
                              initialValue: onlineStatus,
                              decoration: const InputDecoration(labelText: 'Estado operativo'),
                              items: const [
                                DropdownMenuItem(value: 'offline', child: Text('Fuera de línea')),
                                DropdownMenuItem(value: 'online', child: Text('En línea')),
                                DropdownMenuItem(value: 'busy', child: Text('Ocupado')),
                              ],
                              onChanged: (value) {
                                if (value != null) setState(() => onlineStatus = value);
                              },
                            ),
                            AdminDropdownField<String>(
                              key: ValueKey('driver-country-${selectedCountryCode ?? 'unselected'}'),
                              initialValue: selectedCountryCode,
                              isExpanded: true,
                              decoration: const InputDecoration(labelText: 'País'),
                              items: countryCodes
                                  .map(
                                    (code) => DropdownMenuItem<String>(
                                      value: code,
                                      child: Text(
                                        (countriesByCode[code] ?? code) + ' · ' + code,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (value) {
                                setState(() {
                                  countryCode = value;
                                  final stillValid = zones.any(
                                    (z) =>
                                        z['id']?.toString() == zoneId &&
                                        _text(z['country_code'], '').toUpperCase() == value,
                                  );
                                  if (!stillValid) zoneId = null;
                                });
                              },
                            ),
                          ]),
                          const SizedBox(height: 14),
                          _InfoGrid([
                          ('Calificación', '${(num.tryParse(_text(rating['average'], '0')) ?? 0).toStringAsFixed(1).replaceAll('.', ',')} / 5 · ${_text(rating['count'], '0')} evaluaciones'),
                          ('Suscripción', subscription.isEmpty ? 'Sin suscripción' : '${_text(subscription['plan_name'])} · ${friendlyStatus(_text(subscription['status']))}'),
                          ('Vence suscripción', _date(subscription['expires_at'])),
                          ('Cuenta', qa.isEmpty ? 'Cuenta real' : '${_text(qa['group_name'])} · ${_text(qa['role'])}'),
                          ('Empresa / sindicato', partner.isEmpty ? 'Sin organización' : _text(partner['name'])),
                          ('Alta', _date(user['created_at'])),
                          ]),
                        ]),
                      ),
                    ],
                  ),
                ),
    );
  }
}

class _UserEditorDialog extends StatefulWidget {
  final String userId;
  final String channel;

  /// Administrador central: escribe por Soporte y ajusta el saldo.
  final bool central;
  final bool Function(String permission) can;
  final Future<dynamic> Function(String name, Map<String, dynamic> params)? rpc;
  const _UserEditorDialog({
    required this.userId,
    required this.channel,
    required this.central,
    required this.can,
    this.rpc,
  });

  @override
  State<_UserEditorDialog> createState() => _UserEditorDialogState();
}

class _UserEditorDialogState extends State<_UserEditorDialog> {
  bool loading = true;
  bool saving = false;
  bool changed = false;
  String? error;
  Map<String, dynamic> detail = const {};

  /// Pedidos, dinero y avisos. Vacío si no se pudo leer.
  Map<String, dynamic> summary = const {};
  List<Map<String, dynamic>> zones = const [];
  String _tab = 'Resumen';
  bool _madeDriver = false;

  final fullName = TextEditingController();
  final phone = TextEditingController();
  String activeMode = 'passenger';
  String accountStatus = 'active';
  String? zoneId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    fullName.dispose();
    phone.dispose();
    super.dispose();
  }

  Future<dynamic> _rpc(String name, Map<String, dynamic> params) =>
      widget.rpc?.call(name, params) ?? supabase.rpc(name, params: params);

  Future<void> _load() async {
    // Al releer (cambio de estado, saldo o pedido) no se pisa lo escrito sin guardar.
    final first = detail.isEmpty;
    try {
      final detailValue = await _rpc(
        'admin_user_detail_v2',
        {
          'p_user_id': widget.userId,
          'p_channel': widget.channel,
        },
      );
      final loadedZones = widget.rpc == null
          ? await _zones(widget.channel)
          : _maps(await _rpc('admin_zone_list_scoped', const {}));
      Map<String, dynamic> loadedSummary = summary;
      try {
        loadedSummary = _map(await _rpc('admin_customer_summary_v1',
            {'p_user_id': widget.userId, 'p_channel': widget.channel}));
      } catch (_) {}
      final loaded = _map(detailValue);
      final user = _map(loaded['user']);
      if (first) {
        fullName.text = _text(user['full_name'], '');
        phone.text = _text(user['phone'], '');
      }

      if (!mounted) return;
      setState(() {
        detail = loaded;
        summary = loadedSummary;
        zones = loadedZones;
        accountStatus = _text(user['account_status'], 'active');
        if (first) {
          activeMode = _text(user['active_mode'], 'passenger');
          zoneId = user['last_zone_id']?.toString() ??
              _map(loaded['zone'])['id']?.toString();
        }
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = friendlyError(e);
        loading = false;
      });
    }
  }

  Future<void> _save() async {
    if (saving) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await _rpc(
        'admin_update_user_profile_v2',
        {
          'p_user_id': widget.userId,
          'p_full_name': fullName.text.trim(),
          'p_phone': phone.text.trim(),
          'p_active_mode': activeMode,
          'p_account_status': accountStatus,
          'p_zone_id': zoneId,
          'p_channel': widget.channel,
        },
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = friendlyError(e);
        saving = false;
      });
    }
  }

  Future<void> _setStatus(String status) async {
    if (saving) return;
    setState(() { saving = true; error = null; });
    try {
      await _rpc('admin_set_account_status_v2',
          {'p_user_id': widget.userId, 'p_status': status, 'p_channel': widget.channel});
      changed = true;
      await _load();
    } catch (e) {
      if (mounted) setState(() => error = friendlyError(e));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  /// Aún no es conductor (o dejó un registro a medias).
  bool get _canMakeDriver {
    final driver = _map(detail['driver']);
    return widget.central && accountStatus == 'active' && !_madeDriver &&
        (driver.isEmpty || driver['approval_status'] == 'pending');
  }

  Future<void> _makeDriver() async {
    var city = zones.any((z) => z['id']?.toString() == zoneId) ? zoneId : null;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (_, setLocal) => AlertDialog(
          title: Text('Pasar a $_name a conductor'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('En su perfil le aparecerá la opción de conducir, aunque el registro de la ciudad esté apagado. '
                  'No podrá recibir pedidos hasta que lo apruebes.'),
              const SizedBox(height: 14),
              AdminDropdownField<String>(
                initialValue: city,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Ciudad donde conducirá'),
                items: [
                  for (final z in zones)
                    DropdownMenuItem(value: z['id']?.toString(), child: Text(_text(z['city'], _text(z['name'])))),
                ],
                onChanged: (v) => setLocal(() => city = v),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: city == null ? null : () => Navigator.pop(ctx, true), child: const Text('Pasar a conductor')),
          ],
        ),
      ),
    );
    if (ok != true || !mounted || saving) return;
    setState(() { saving = true; error = null; });
    try {
      await _rpc('admin_make_driver_v1', {'p_user_id': widget.userId, 'p_zone_id': city, 'p_channel': widget.channel});
      changed = true;
      _madeDriver = true;
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$_name ya está en Conductores › Por aprobar.')));
      }
    } catch (e) {
      if (mounted) setState(() => error = friendlyError(e));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  String get _name => _text(_map(detail['user'])['full_name'], _text(_map(detail['user'])['email'], 'Cliente'));
  bool get _money => summary['money'] == true;
  String get _currency => _text(summary['currency_code'], '');

  List<Widget> _head() {
    final user = _map(detail['user']), rating = _map(detail['rating_summary']);
    final (label, color) = customerStatus(accountStatus);
    final phoneText = _text(user['phone'], ''), hasPhone = personPhoneDigits(phoneText).isNotEmpty;
    final balance = num.tryParse('${summary['balance']}') ?? 0;
    final done = _map(summary['by_service']).values.fold<num>(0, (a, b) => a + (num.tryParse('$b') ?? 0));
    Widget act(String text, IconData icon, String to, {bool main = false, bool danger = false}) {
      void run() => to == 'active' ? _setStatus(to) : confirmCustomerStatus(context, _name, to, () => _setStatus(to));
      return main
          ? FilledButton.icon(onPressed: saving ? null : run, icon: Icon(icon, size: 18), label: Text(text))
          : OutlinedButton.icon(
              style: danger ? OutlinedButton.styleFrom(foregroundColor: svRed) : null,
              onPressed: saving ? null : run, icon: Icon(icon, size: 18), label: Text(text));
    }

    return [
      _PersonHead(
        avatar: PersonAvatar(_name, size: 56),
        chips: [
          SvChip(label, color),
          if (summary['push_active'] == false) const SvChip('Sin avisos', svAmber),
          if (_money && balance < 0) SvChip('Debe ${adminMoney(-balance, _currency)}', svRed),
        ],
        line: phoneText.isEmpty ? 'Sin teléfono' : phoneText,
        icons: [
        if (hasPhone) ...[
          IconButton(tooltip: 'Llamar', onPressed: () => callPerson(phoneText), icon: const Icon(Icons.call_outlined, size: 20, color: svBlue)),
          IconButton(tooltip: 'WhatsApp', onPressed: () => openPersonWhatsApp(phoneText), icon: const Icon(Icons.chat_outlined, size: 20, color: svGreen)),
        ],
        if (widget.central)
          IconButton(
            tooltip: 'Escribir por Soporte',
            onPressed: () => showPersonSupportChat(context, channel: widget.channel, userId: widget.userId, name: _name),
            icon: const Icon(Icons.support_agent_rounded, size: 20, color: svBlue),
          ),
      ]),
      const SizedBox(height: 10),
      if (widget.can('users.suspend')) Wrap(spacing: 8, runSpacing: 8, children: [
        if (accountStatus != 'active') act('Activar cuenta', Icons.check_rounded, 'active', main: true),
        if (accountStatus == 'active') act('Suspender', Icons.schedule_rounded, 'suspended'),
        if (accountStatus != 'blocked') act('Bloquear', Icons.block_rounded, 'blocked', danger: true),
        if (_canMakeDriver)
          OutlinedButton.icon(
              onPressed: saving ? null : _makeDriver,
              icon: const Icon(Icons.two_wheeler_rounded, size: 18),
              label: const Text('Pasar a conductor')),
      ]),
      const SizedBox(height: 12),
      PersonFigures([
        ('Pedidos', PersonFigures.text(summary.isEmpty ? '—' : '$done')),
        ('Nota', RatingText(rating['average'], figure: true, none: (num.tryParse(_text(rating['count'], '0')) ?? 0) == 0)),
        if (_money) ('Saldo', PersonFigures.text(adminMoney(balance, _currency), balance < 0 ? svRed : svInk)),
        ('Último', PersonFigures.text(summary.isEmpty ? '—' : customerLastOrder(summary['last_at']))),
      ]),
      const SizedBox(height: 8),
      CountTabs(
        tabs: [
          for (final t in ['Resumen', 'Pedidos', if (_money) 'Dinero', 'Identidad', 'Datos']) (t, t, null),
        ],
        value: _tab,
        onChanged: (v) => setState(() => _tab = v),
      ),
      const SizedBox(height: 14),
    ];
  }

  static const _noSummary = SvNote('No se pudo leer el resumen. Cierra la ficha y vuelve a abrirla.', svAmber, Icons.info_outline_rounded);

  List<Widget> _summaryTab() {
    final user = _map(detail['user']), rating = _map(detail['rating_summary']), qa = _map(detail['qa']);
    final counts = _map(summary['by_service']);
    final keys = [for (final k in serviceKinds.keys) if (counts[k] != null) k]
      ..sort((a, b) => (counts[b] as num).compareTo(counts[a] as num));
    final top = keys.isEmpty ? 1 : counts[keys.first] as num;
    final most = _Section(
      title: 'Lo que más pide',
      icon: Icons.apps_rounded,
      child: keys.isEmpty
          ? const Text('Todavía no pidió nada.', style: TextStyle(fontSize: 12.5, color: _detailMuted))
          : Column(children: [
              for (final k in keys) PersonBar(serviceKinds[k]!.name, '${counts[k]}', (counts[k] as num) / top),
            ]),
    );
    final account = _Section(
      title: 'Cuenta',
      icon: Icons.person_outline_rounded,
      child: AdminInfoGrid([
        ('Desde', _date(user['created_at']).split(' ').first),
        ('Último pedido', customerLastOrder(summary['last_at'])),
        ('Avisos', summary['push_active'] == true ? 'Le llegan' : 'No le llegan'),
        ('Correo', _text(user['email'])),
        ('Evaluaciones', _text(rating['count'], '0')),
        ('Tipo de cuenta', qa.isEmpty ? 'Cuenta real' : '${_text(qa['group_name'])} · ${_text(qa['role'])}'),
      ]),
    );
    return [
      if (summary.isEmpty) _noSummary,
      LayoutBuilder(builder: (_, box) => box.maxWidth < 680
          ? Column(children: [if (summary.isNotEmpty) most, account])
          : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (summary.isNotEmpty) ...[Expanded(child: most), const SizedBox(width: 12)],
              Expanded(child: account),
            ])),
    ];
  }

  List<Widget> _ordersTab() {
    if (summary.isEmpty) return const [_noSummary];
    final rows = _maps(summary['services']);
    if (rows.isEmpty) return const [PeopleEmpty('Todavía no pidió nada.')];
    return [
      PersonServiceTile.box([
        for (final r in rows)
          PersonServiceTile(r, last: r == rows.last, onOpen: !widget.can('trips.view') ? null : () => showServiceDialog(context,
              channel: widget.channel, id: _text(r['id']), superAdmin: widget.central, onChanged: _load)),
      ]),
      if (rows.length >= 30)
        const Padding(padding: EdgeInsets.only(top: 10), child: Text('Se muestran los 30 más recientes.', style: TextStyle(fontSize: 12, color: _detailMuted))),
    ];
  }

  List<Widget> _moneyTab() {
    final movements = _maps(summary['movements']), zone = _map(detail['user'])['last_zone_id']?.toString() ?? _map(detail['zone'])['id']?.toString();
    return [
      PersonFigures([
        ('Billetera', PersonFigures.text(adminMoney(summary['balance'], _currency), (num.tryParse('${summary['balance']}') ?? 0) < 0 ? svRed : svInk)),
        ('Gastado este mes', PersonFigures.text(adminMoney(summary['spent_month'], _currency))),
        ('Cupones usados', PersonFigures.text('${summary['coupons_used'] ?? 0}')),
      ]),
      const SizedBox(height: 12),
      _Section(
        title: 'Movimientos',
        icon: Icons.receipt_long_rounded,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (movements.isEmpty) const Text('Sin movimientos.', style: TextStyle(fontSize: 12.5, color: _detailMuted)),
          for (final m in movements) PersonMovementTile(m, adminMoney(m['amount'], _currency), last: m == movements.last),
        ]),
      ),
      if (widget.central && widget.can('payments.adjust_wallet') && zone != null)
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () async {
              if (await adjustPersonWallet(context, zoneId: zone, userId: widget.userId, name: _name, balance: summary['balance'] ?? 0, currency: _currency)) {
                changed = true;
                await _load();
              }
            },
            icon: const Icon(Icons.tune_rounded, size: 18), label: const Text('Ajustar saldo')),
        ),
    ];
  }

  List<Widget> _dataTab() => [
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: _fieldGrid([
            TextField(controller: fullName, decoration: const InputDecoration(labelText: 'Nombre completo')),
            TextField(controller: phone, decoration: const InputDecoration(labelText: 'Teléfono')),
            _emailField(_text(_map(detail['user'])['email'], '')),
            AdminDropdownField<String>(
              initialValue: activeMode,
              decoration: const InputDecoration(labelText: 'Usa la app como'),
              items: const [
                DropdownMenuItem(value: 'passenger', child: Text('Pasajero')),
                DropdownMenuItem(value: 'driver', child: Text('Conductor')),
              ],
              onChanged: (value) {
                if (value != null) setState(() => activeMode = value);
              },
            ),
            AdminDropdownField<String?>(
              initialValue: zones.any((z) => z['id']?.toString() == zoneId) ? zoneId : null,
              decoration: const InputDecoration(labelText: 'Ciudad'),
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('Sin ciudad')),
                for (final z in zones) DropdownMenuItem<String?>(value: z['id']?.toString(), child: Text(_text(z['name']))),
              ],
              onChanged: (value) => setState(() => zoneId = value),
            ),
          ]),
        ),
      ];

  @override
  Widget build(BuildContext context) {
    return AdminWindow(
      scroll: false,
      title: loading ? 'Cliente' : _name,
      subtitle: loading ? 'Cargando…' : 'Cliente',
      width: 820,
      closable: !saving,
      onClose: () => Navigator.pop(context, changed),
      actions: [
        TextButton(
          onPressed: saving ? null : () => Navigator.pop(context, changed),
          child: const Text('Cerrar'),
        ),
        if (_tab == 'Datos' && widget.can('users.edit'))
          FilledButton.icon(
            onPressed: loading || saving ? null : _save,
            icon: const Icon(Icons.save_rounded, size: 17),
            label: const Text('Guardar cambios'),
          ),
      ],
      child: loading
          ? const SizedBox(height: 160, child: Center(child: CircularProgressIndicator()))
          : error != null && detail.isEmpty
              ? Center(child: Text(error!, style: const TextStyle(color: Colors.red)))
              : SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (error != null) SvNote(error!, svRed, Icons.error_outline_rounded),
                      ..._head(),
                      if (_tab == 'Resumen') ..._summaryTab(),
                      if (_tab == 'Pedidos') ..._ordersTab(),
                      if (_tab == 'Dinero') ..._moneyTab(),
                      if (_tab == 'Identidad') AdminPassengerIdentity(userId: widget.userId),
                      if (_tab == 'Datos') ..._dataTab(),
                    ],
                  ),
                ),
    );
  }
}

class _TripDetailDialog extends StatefulWidget {
  final String tripId;
  final String channel;
  const _TripDetailDialog({
    required this.tripId,
    required this.channel,
  });

  @override
  State<_TripDetailDialog> createState() => _TripDetailDialogState();
}

class _TripDetailDialogState extends State<_TripDetailDialog> {
  late Future<Map<String, dynamic>> future;
  // Solo el super admin ve las acciones de soporte; el servidor lo vuelve a comprobar.
  String? _role;
  // Permisos finos del operador (el administrador completo puede todo).
  Set<String> _perms = const {};

  bool _canTrip(String action) =>
      _role == 'super_admin' || _perms.contains('trips.$action');

  @override
  void initState() {
    super.initState();
    future = _load();
    _loadRole();
  }

  Future<void> _loadRole() async {
    try {
      final value = await supabase.rpc('admin_access_context');
      if (!mounted) return;
      final context = _map(value);
      setState(() {
        _role = context['role']?.toString();
        final raw = context['allowed_permissions'];
        _perms = raw is List ? raw.map((e) => e.toString()).toSet() : const {};
      });
    } catch (_) {
      // Sin rol conocido no se muestran acciones.
    }
  }

  void _reload() => setState(() => future = _load());

  static const _openStatuses = ['driver_assigned', 'driver_arriving', 'driver_waiting'];

  bool _agreed = false;

  static const _supportCopy = {
    'reassign': ('Reasignar viaje', 'El viaje pasa al conductor que elijas. El conductor anterior vuelve a estar disponible.'),
    'release': ('Liberar viaje', 'El viaje se cancela y se vuelve a buscar conductor. El pasajero recibirá un aviso para pedir otro viaje.'),
    'cancel': ('Cancelar viaje', 'El viaje se cancela sin tarifa de cancelación.'),
    'start': ('Iniciar viaje', 'Se inicia el viaje sin el PIN de abordaje. Úsalo solo si el conductor y el pasajero ya están juntos.'),
    'complete': ('Completar viaje', 'El viaje se marca como completado. Si el pago es en efectivo o QR, queda como pagado.'),
  };

  Future<String?> _askReason(String action) async {
    final controller = TextEditingController();
    var (title, warning) = _supportCopy[action]!;
    // Un viaje sin destino no lleva PIN ni forma de pago.
    if (_agreed && action == 'start') {
      warning = 'Se inicia el viaje. Úsalo solo si el conductor y el pasajero ya están juntos.';
    }
    if (_agreed && action == 'complete') warning = 'El viaje se marca como completado.';
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(warning),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Motivo (obligatorio)',
                hintText: 'Ej.: el conductor pidió ayuda por la app',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              final text = controller.text.trim();
              if (text.length < 5) return;
              Navigator.pop(dialogContext, text);
            },
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    controller.dispose();
    return reason;
  }

  Future<void> _runSupport(String action, {String? driverId}) async {
    final reason = await _askReason(action);
    if (reason == null || !mounted) return;
    try {
      await supabase.rpc('admin_trip_action_v1', params: {
        'p_trip_id': widget.tripId,
        'p_action': action,
        'p_channel': widget.channel,
        'p_driver_id': driverId,
        'p_reason': reason,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${_supportCopy[action]!.$1}: hecho.')),
      );
      _reload();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyError(error))),
      );
    }
  }

  Future<void> _reassign() async {
    List<Map<String, dynamic>> drivers;
    try {
      // Solo los de la ciudad del viaje.
      final zone = _map((await future)['zone'])['id'];
      drivers = _maps(await supabase.rpc(
        'admin_available_drivers_v2',
        params: {'p_channel': widget.channel},
      )).where((d) => zone == null || d['zone_id'] == zone).toList();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyError(error))),
      );
      return;
    }
    if (!mounted) return;
    final driverId = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Elige el conductor'),
        content: SizedBox(
          width: 420,
          child: drivers.isEmpty
              ? const Text('No hay conductores en línea disponibles en este momento.')
              : ListView(
                  shrinkWrap: true,
                  children: [
                    for (final driver in drivers)
                      ListTile(
                        title: Text(_text(driver['name'], 'Conductor')),
                        subtitle: Text(_text(driver['vehicle_summary'], '')),
                        onTap: () => Navigator.pop(dialogContext, driver['id']?.toString()),
                      ),
                  ],
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
    if (driverId == null || !mounted) return;
    await _runSupport('reassign', driverId: driverId);
  }

  Widget _supportSection(Map<String, dynamic> trip) {
    final status = _text(trip['status'], '');
    final buttons = <Widget>[];
    String hint = '';
    if (_openStatuses.contains(status)) {
      buttons.addAll([
        if (_canTrip('reassign'))
          OutlinedButton.icon(
            onPressed: _reassign,
            icon: const Icon(Icons.swap_horiz_rounded, size: 18),
            label: const Text('Reasignar'),
          ),
        if (_canTrip('release'))
          OutlinedButton.icon(
            onPressed: () => _runSupport('release'),
            icon: const Icon(Icons.replay_rounded, size: 18),
            label: const Text('Liberar'),
          ),
        if (_canTrip('cancel'))
          OutlinedButton.icon(
            onPressed: () => _runSupport('cancel'),
            icon: const Icon(Icons.cancel_outlined, size: 18),
            label: const Text('Cancelar viaje'),
          ),
        if (_canTrip('start'))
          FilledButton.icon(
            onPressed: () => _runSupport('start'),
            icon: const Icon(Icons.play_arrow_rounded, size: 18),
            label: const Text('Iniciar viaje'),
          ),
      ]);
    } else if (status == 'in_progress' && _canTrip('complete')) {
      buttons.add(FilledButton.icon(
        onPressed: () => _runSupport('complete'),
        icon: const Icon(Icons.flag_rounded, size: 18),
        label: const Text('Completar viaje'),
      ));
    } else if (status == 'emergency') {
      hint = 'El viaje está en emergencia. Resuélvelo desde el flujo de SOS.';
    } else {
      return const SizedBox.shrink();
    }
    return _Section(
      title: 'Acciones de soporte',
      icon: Icons.support_agent_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hint.isNotEmpty)
            Text(hint, style: const TextStyle(color: _detailMuted)),
          if (buttons.isNotEmpty)
            Wrap(spacing: 8, runSpacing: 8, children: buttons),
          const SizedBox(height: 6),
          const Text(
            'Cada acción pide motivo y queda registrada en la bitácora.',
            style: TextStyle(color: _detailMuted, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Future<Map<String, dynamic>> _load() async {
    final value = await supabase.rpc(
      'admin_trip_detail_v2',
      params: {
        'p_trip_id': widget.tripId,
        'p_channel': widget.channel,
      },
    );
    return _map(value);
  }

  @override
  Widget build(BuildContext context) {
    return AdminWindow(
      scroll: false,
      title: 'Detalle del viaje',
      width: 860,
      subtitle: 'Información operativa, cobro, historial y participantes.',
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cerrar'),
        ),
      ],
      child: FutureBuilder<Map<String, dynamic>>(
        future: future,
        builder: (_, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
            return const SizedBox(height: 160, child: Center(child: CircularProgressIndicator()));
          }
          if (snapshot.hasError) {
            return Center(
              child: Text(
                friendlyError(snapshot.error),
                style: const TextStyle(color: Colors.red),
              ),
            );
          }

          final data = snapshot.data ?? const {};
          final trip = _map(data['trip']);
          final request = _map(data['request']);
          final zone = _map(data['zone']);
          final passenger = _map(data['passenger']);
          final driver = _map(data['driver']);
          final payments = _maps(data['payments']);
          final walletMovements = _maps(data['wallet_movements']);
          final history = _maps(data['status_history']);
          final ratings = _maps(data['ratings']);
          final currency = _text(request['currency'], 'BOB');
          final mode = request['pricing_mode']?.toString();
          final agreed = _agreed = mode == 'agreed';
          // Los viajes sin precio se dicen con palabras; los demás siguen con «—».
          String fare(Object? value) => value == null && (mode == 'driver_offer' || agreed)
              ? rideNoPrice(mode: mode, open: const {'searching', 'offers_received'}.contains(request['status']))
              : _money(value, currency);

          return SingleChildScrollView(
            child: Column(
              children: [
                _Section(
                  title: 'Ruta',
                  icon: Icons.route_rounded,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _text(request['pickup_address'], 'Origen'),
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 7),
                        child: Icon(Icons.south_rounded, size: 18, color: _detailMuted),
                      ),
                      Text(
                        _text(request['destination_address'], agreed ? rideNoDestination : 'Destino'),
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 12),
                      _InfoGrid([
                        ('Zona', _text(zone['name'], 'Sin zona')),
                        ('Servicio', _text(request['category'])),
                        ('Distancia', request['route_distance_km'] == null ? '—' : '${request['route_distance_km']} km'),
                        ('Duración estimada', request['route_duration_minutes'] == null ? '—' : '${request['route_duration_minutes']} min'),
                      ]),
                    ],
                  ),
                ),
                _Section(
                  title: 'Participantes',
                  icon: Icons.people_alt_rounded,
                  child: _InfoGrid([
                    ('Pasajero', _text(passenger['full_name'])),
                    ('Teléfono pasajero', _text(passenger['phone'])),
                    ('Conductor', _text(driver['full_name'])),
                    ('Teléfono conductor', _text(driver['phone'])),
                  ]),
                ),
                if (_role == 'super_admin' ||
                    (_role == 'operator' &&
                        _perms.any((k) => k.startsWith('trips.') && k != 'trips.view')))
                  _supportSection(trip),
                _Section(
                  title: 'Tarifa y pago',
                  icon: Icons.payments_rounded,
                  child: Column(
                    children: [
                      _InfoGrid([
                        ('Tarifa propuesta', fare(request['proposed_fare'])),
                        ('Tarifa final', fare(trip['final_fare'])),
                        if (!agreed) ...[
                          ('Método solicitado', friendlyPaymentMethod(_text(request['payment_method']))),
                          ('Estado de pago', friendlyStatus(_text(trip['payment_status']))),
                        ],
                        ('Modo de precio', friendlyPricingMode(_text(request['pricing_mode']))),
                        ('Demanda', '${friendlyDemand(_text(request['demand_level']))} · x${_text(request['demand_multiplier'], '1')}'),
                      ]),
                      if (payments.isNotEmpty && !agreed) ...[
                        const Divider(height: 24),
                        ...payments.map(
                          (p) => ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.receipt_long_outlined, color: _detailBlue),
                            title: Text(
                              _money(p['amount'], _text(p['currency'], currency)) +
                                  ' · ' +
                                  friendlyPaymentMethod(_text(p['method'])),
                              style: const TextStyle(fontWeight: FontWeight.w800),
                            ),
                            subtitle: Text(
                              friendlyStatus(_text(p['status'])) +
                                  ' · comisión ' +
                                  _money(p['commission_amount'], _text(p['currency'], currency)) +
                                  ' · ' +
                                  _date(p['created_at']),
                            ),
                          ),
                        ),
                      ],
                      if (walletMovements.isNotEmpty) ...[
                        const Divider(height: 24),
                        Text(
                          'Movimientos de billetera: ${walletMovements.length}',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        ...walletMovements.map(
                          (m) => Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: Row(
                              children: [
                                Expanded(child: Text(_text(m['reference']))),
                                Text(
                                  '${m['amount']} · ${friendlyStatus(_text(m['status']))}',
                                  style: const TextStyle(fontWeight: FontWeight.w800),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (_text(request['benefit_coupon_code'], '').isNotEmpty ||
                    request['benefit_user_coupon_id'] != null ||
                    request['benefit_coupon_program_id'] != null ||
                    (num.tryParse(_text(request['benefit_discount_amount'], '0')) ?? 0) > 0)
                  _Section(
                    title: 'Cupón y promociones',
                    icon: Icons.local_offer_rounded,
                    child: _InfoGrid([
                      ('Cupón', _text(request['benefit_coupon_code'], 'Beneficio de fidelidad')),
                      (
                        'Cómo se aplicó',
                        request['benefit_coupon_auto'] == true
                            ? 'Automático (la app lo puso sola)'
                            : 'Lo puso el cliente',
                      ),
                      ('Tarifa original', _money(request['benefit_original_fare'], currency)),
                      ('Descuento', _money(request['benefit_discount_amount'], currency)),
                      ('Tarifa con descuento', _money(request['proposed_fare'], currency)),
                      (
                        'Estado del cupón',
                        _text(trip['payment_status']) == 'paid' && _text(trip['status']) == 'completed'
                            ? 'Aplicado: viaje completado y pagado'
                            : (_text(trip['status']) == 'cancelled'
                                ? 'Viaje cancelado: el cupón no se gastó'
                                : 'Reservado: se aplica al completar el viaje'),
                      ),
                    ]),
                  ),
                _Section(
                  title: 'Fechas y estado',
                  icon: Icons.schedule_rounded,
                  child: _InfoGrid([
                    ('Estado actual', friendlyStatus(_text(trip['status']))),
                    ('Creado', _date(trip['created_at'])),
                    ('Programado', _date(request['scheduled_for'])),
                    ('Completado', _date(trip['completed_at'])),
                    ('Cancelación', _text(trip['cancellation_reason'], _text(request['cancellation_reason']))),
                    ('ID viaje', _text(trip['id'])),
                  ]),
                ),
                _Section(
                  title: 'Historial del viaje',
                  icon: Icons.timeline_rounded,
                  child: history.isEmpty
                      ? const Text('Sin historial.', style: TextStyle(color: _detailMuted))
                      : Column(
                          children: history.map(
                            (h) => ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.circle, size: 10, color: _detailBlue),
                              title: Text(
                                friendlyStatus(_text(h['status'])),
                                style: const TextStyle(fontWeight: FontWeight.w800),
                              ),
                              subtitle: Text(
                                _date(h['created_at']) +
                                    ' · ' +
                                    _text(h['changed_by_name'], 'Sistema'),
                              ),
                            ),
                          ).toList(),
                        ),
                ),
                _Section(
                  title: 'Calificaciones',
                  icon: Icons.star_rounded,
                  child: ratings.isEmpty
                      ? const Text(
                          'Este viaje todavía no tiene calificaciones.',
                          style: TextStyle(color: _detailMuted),
                        )
                      : Column(
                          children: ratings.map(
                            (r) => ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.star_rounded, color: Color(0xFFF59E0B)),
                              title: Text(
                                '${_text(r['score'])} / 5',
                                style: const TextStyle(fontWeight: FontWeight.w800),
                              ),
                              subtitle: Text(
                                _text(r['comment'], 'Sin comentario') +
                                    ' · ' +
                                    _date(r['created_at']),
                              ),
                            ),
                          ).toList(),
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Lo que se avisa antes de pedir una foto otra vez.
const String kPhotoDisconnectText =
    'El conductor quedará desconectado hasta que mande la foto nueva. Si está en un viaje, lo termina primero.';

class _PhotoReasonDialog extends StatefulWidget {
  final String title;
  final String button;
  const _PhotoReasonDialog({required this.title, required this.button});

  @override
  State<_PhotoReasonDialog> createState() => _PhotoReasonDialogState();
}

class _PhotoReasonDialogState extends State<_PhotoReasonDialog> {
  final note = TextEditingController();

  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reason = note.text.trim();
    return AlertDialog(
      title: Text(widget.title),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text(kPhotoDisconnectText),
        const SizedBox(height: 12),
        TextField(
          controller: note,
          maxLines: 3,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(labelText: 'Motivo', hintText: 'Ej.: foto borrosa o cortada'),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: reason.length < 5 ? null : () => Navigator.pop(context, reason),
          child: Text(widget.button),
        ),
      ],
    );
  }
}
