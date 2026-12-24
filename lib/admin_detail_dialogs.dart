import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FileOptions;
import 'core/admin_friendly_error.dart';
import 'core/admin_friendly_labels.dart';
import 'core/admin_money.dart';
import 'core/admin_ui.dart';
import 'core/admin_dropdown_field.dart';

import 'core/supabase_client.dart';
import 'admin_auto_approval_section.dart';
import 'admin_drivers_board.dart';
import 'admin_people_board.dart';
import 'admin_person_money.dart';
import 'admin_services_dialogs.dart';
import 'admin_services_model.dart';
import 'admin_driver_email_change.dart';
import 'admin_document_read_info.dart';
import 'admin_driver_document_viewer.dart';
import 'admin_environment_store.dart';
import 'core/driver_license_review_state.dart';

const Color _detailBlue = Color(0xFF2563EB);
const Color _detailDark = Color(0xFF0F172A);
const Color _detailMuted = Color(0xFF64748B);
const Color _detailBorder = Color(0xFFE2E8F0);
const Color _detailSoft = Color(0xFFF8FAFC);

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
}) async {
  return await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _DriverEditorDialog(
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
}) async {
  return await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _UserEditorDialog(
          userId: userId,
          channel: channel,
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

class _DialogFrame extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;
  final List<Widget> actions;
  // Elementos opcionales de la cabecera: avatar a la izquierda y estado a la derecha.
  final Widget? leading;
  final Widget? trailing;

  /// Alto fijo: la ventana no cambia de tamaño al pasar de una pestaña a otra.
  final bool fill;

  const _DialogFrame({
    required this.title,
    required this.subtitle,
    required this.child,
    required this.actions,
    this.leading,
    this.trailing,
    this.fill = false,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final maxWidth = width < 900 ? width - 28 : 860.0;
    final base = Theme.of(context);
    return AlertDialog(
      insetPadding: const EdgeInsets.all(14),
      titlePadding: const EdgeInsets.fromLTRB(24, 20, 24, 14),
      contentPadding: const EdgeInsets.fromLTRB(24, 6, 24, 6),
      actionsPadding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
      title: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (leading != null) ...[
            leading!,
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: _detailDark,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: _detailMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 12),
            trailing!,
          ],
        ],
      ),
      content: Theme(
        // Etiquetas de campo un poco mayores dentro de las fichas.
        data: base.copyWith(
          inputDecorationTheme: base.inputDecorationTheme.copyWith(
            labelStyle: const TextStyle(
              color: _detailMuted,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
            floatingLabelStyle: const TextStyle(
              color: _detailMuted,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        child: SizedBox(
          width: maxWidth,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: fill ? MediaQuery.sizeOf(context).height * .74 : 0,
              maxHeight: MediaQuery.sizeOf(context).height * .74,
            ),
            child: child,
          ),
        ),
      ),
      actions: actions,
    );
  }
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
        color: _detailSoft,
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
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: _detailDark,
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

class _InfoGrid extends StatelessWidget {
  final List<(String, String)> items;

  const _InfoGrid(this.items);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, constraints) {
        // Tres columnas en diálogos anchos, como en la referencia; una en pantallas angostas.
        final columns = constraints.maxWidth < 480
            ? 1
            : constraints.maxWidth < 680
                ? 2
                : 3;
        final itemWidth = (constraints.maxWidth - 16.0 * (columns - 1)) / columns;
        return Wrap(
          spacing: 16,
          runSpacing: 12,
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
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      SelectableText(
                        item.$2,
                        style: const TextStyle(
                          color: _detailDark,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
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

// Círculo con las iniciales del nombre, como en la cabecera de la referencia.
class _InitialsAvatar extends StatelessWidget {
  final String name;
  const _InitialsAvatar(this.name);

  @override
  Widget build(BuildContext context) {
    final words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();
    final initials =
        words.isEmpty ? '?' : words.take(2).map((word) => word[0].toUpperCase()).join();
    return Container(
      width: 42,
      height: 42,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: adminUiBlueSoft,
        shape: BoxShape.circle,
      ),
      child: Text(
        initials,
        style: const TextStyle(
          color: _detailBlue,
          fontSize: 14,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

String _accountLabel(String status) {
  switch (status) {
    case 'active':
      return 'Activa';
    case 'suspended':
      return 'Suspendida';
    case 'blocked':
      return 'Bloqueada';
    default:
      return status;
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
  final String channel;
  final bool canChangeEmail;
  final bool Function(String permission) can;
  const _DriverEditorDialog({
    required this.userId,
    required this.channel,
    required this.canChangeEmail,
    required this.can,
  });

  @override
  State<_DriverEditorDialog> createState() => _DriverEditorDialogState();
}

class _DriverEditorDialogState extends State<_DriverEditorDialog> {
  String? _viewerPath;
  String _viewerTitle = '';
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
  String? _tab;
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
        _reads++;
        _tab ??= _text(driver['approval_status'], '') == 'pending' ? 'Documentos' : 'Resumen';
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
    return _Section(
      title: 'Servicios autorizados al conductor',
      icon: Icons.fact_check_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Solo recibe pedidos de los servicios encendidos.',
            style: TextStyle(fontSize: 12.5, color: _detailMuted),
          ),
          if (workPermissionsError != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(workPermissionsError!,
                  style: const TextStyle(color: Colors.red, fontSize: 12)),
            ),
          for (final key in keys) _permissionRow(key),
          if (keys.contains('parcel')) ...[
          const Divider(height: 28),
          const Text(
            'Tamaños de paquete por vehículo',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          _parcelVehiclePermissionsPanel(),
          ],
        ],
      ),
    );
  }

  Widget _permissionRow(String key) {
    final (name, icon, color) = driverServiceNames[key]!;
    final row = workPermissions.where((r) => r['service_key']?.toString() == key);
    final status = row.isEmpty ? 'not_requested' : row.first['status']?.toString() ?? 'not_requested';
    final on = status == 'approved';
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(children: [
        Icon(icon, size: 21, color: color),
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
          child: Switch(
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
        const Text('Selecciona el tamaño máximo autorizado por vehículo. '
          'Auto también admite solicitudes Moto; Carga admite Auto y Moto. '
          'Moto no puede recibir Auto ni Carga. '
          'Sin ninguna selección, Envíos no se ofrece al conductor. '
          'No modifica los permisos de Taxi.',
          style: TextStyle(fontSize: 11, color: _detailMuted)),
        if (vehicles.isEmpty)
          const Text('No hay vehículo activo.')
        else
          for (final vehicle in vehicles) ...[
            const SizedBox(height: 10),
            Text('Vehículo: ' +
              (vehicle['brand']?.toString() ?? '') + ' ' +
              (vehicle['model']?.toString() ?? '') + ' · ' +
              (vehicle['plate']?.toString() ?? ''),
              style: const TextStyle(fontWeight: FontWeight.bold)),
            Wrap(spacing: 8, runSpacing: 5, children: [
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
                  return FilterChip(
                    label: Text(kind.$2), selected: selected,
                    onSelected: eligible && !parcelGrantSaving &&
                      parcelGrantError == null
                      ? (checked) => _setParcelVehicleGrant(
                          id,kind.$1,checked)
                      : null,
                  );
                }),
            ]),
          ],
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

  bool get _wideDocumentLayout => MediaQuery.sizeOf(context).width >= 900;

  Future<void> _openDriverAsset(String? path, {String? title}) async {
    final value = path?.trim() ?? '';
    if (value.isEmpty || !mounted) return;
    final name = (title == null || title.isEmpty)
        ? 'Vista previa del documento'
        : title;
    // En escritorio el archivo se ve a un lado de la lista; en pantallas
    // angostas se abre en un diálogo, sin salir de la ficha.
    if (_wideDocumentLayout) {
      setState(() {
        _viewerPath = value;
        _viewerTitle = name;
      });
      return;
    }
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
    final note = TextEditingController();
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(rejecting ? 'Rechazar $label' :
            newStatus == 'verified' ? 'Aprobar $label' :
            'Volver a revisar $label'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(rejecting
                ? 'Indica por qué se rechaza. El conductor podrá corregirlo.'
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
            child: Text(rejecting ? 'Confirmar rechazo' :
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
        'front' => 'Frente del carné',
        'back' => 'Reverso del carné',
        'selfie' => 'Fotografía facial',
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
    final entry = _map(parts[slot]);
    final version = int.tryParse(_text(entry['version'], '0')) ?? 0;
    final label = _identityPartLabel(slot);
    final rejecting = newStatus == 'rejected';
    final note = TextEditingController();

    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          rejecting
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
                  ? 'Solo se rechazará esta fotografía. Las demás evidencias aprobadas conservarán su estado.'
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
              rejecting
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
    final entry = _map(parts[slot]);
    var path = _text(entry['path'], '');
    if (slot == 'profile' && path.isEmpty) {
      path = _text(_map(detail['driver'])['profile_photo_path'], '');
    }
    if (path.isEmpty) return const SizedBox.shrink();

    final status = _text(entry['status'], 'pending').toLowerCase();
    final reason = _text(entry['reason'], '');
    final tone = status == 'approved'
        ? const Color(0xFF067647)
        : status == 'rejected'
            ? const Color(0xFFB42318)
            : const Color(0xFFB54708);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: status == 'rejected'
            ? const Color(0xFFFFF7F6)
            : status == 'approved'
                ? const Color(0xFFF6FEF9)
                : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tone.withOpacity(.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AdminDocumentThumbnail(
                path: path,
                onTap: () => _openDriverAsset(
                  path,
                  title: _identityPartLabel(slot),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  _identityPartLabel(slot),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
              Chip(
                label: Text(_friendlyDocumentStatus(status)),
                side: BorderSide(color: tone.withOpacity(.28)),
              ),
            ],
          ),
          if (status == 'rejected' && reason.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Motivo: $reason',
                style: const TextStyle(
                  color: Color(0xFFB42318),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          const SizedBox(height: 7),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              OutlinedButton.icon(
                onPressed: () => _openDriverAsset(
                  path,
                  title: _identityPartLabel(slot),
                ),
                icon: const Icon(Icons.visibility_outlined, size: 16),
                label: const Text('Ver'),
              ),
              OutlinedButton.icon(
                onPressed: saving ? null : () => _updateDocumentPart(document, slot),
                icon: const Icon(Icons.upload_file_outlined, size: 16),
                label: const Text('Actualizar'),
              ),
              if (status != 'approved')
                FilledButton.icon(
                  onPressed: saving
                      ? null
                      : () => _reviewIdentityPart(
                            document,
                            slot,
                            'approved',
                          ),
                  icon: const Icon(Icons.check_circle_outline, size: 16),
                  label: const Text('Aprobar'),
                ),
              if (status != 'rejected')
                OutlinedButton.icon(
                  onPressed: saving
                      ? null
                      : () => _reviewIdentityPart(
                            document,
                            slot,
                            'rejected',
                          ),
                  icon: const Icon(Icons.cancel_outlined, size: 16),
                  label: const Text('Rechazar'),
                ),
              if (status != 'pending')
                TextButton.icon(
                  onPressed: saving
                      ? null
                      : () => _reviewIdentityPart(
                            document,
                            slot,
                            'pending',
                          ),
                  icon: const Icon(Icons.restart_alt_rounded, size: 16),
                  label: const Text('Reabrir'),
                ),
            ],
          ),
          if (status == 'approved')
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text(
                'Aprobado · el conductor no tendrá que volver a cargar esta evidencia.',
                style: TextStyle(
                  color: Color(0xFF067647),
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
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
    final note = TextEditingController();
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(rejecting ? 'Rechazar $label'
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
            child: Text(rejecting ? 'Confirmar rechazo'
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
        ? switch (slot) {
            'front' => 'Frente',
            'back' => 'Reverso',
            _ => 'Fotografía facial',
          }
        : front ? 'Frente de la licencia' : 'Reverso de la licencia';
    final tone = status == 'approved'
        ? const Color(0xFF067647)
        : status == 'rejected'
            ? const Color(0xFFB42318)
            : const Color(0xFFB54708);
    final reason = _text(entry['reason'], '');

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: status == 'approved'
            ? const Color(0xFFF6FEF9)
            : status == 'rejected'
                ? const Color(0xFFFFF7F6)
                : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tone.withValues(alpha: .3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AdminDocumentThumbnail(
                path: path,
                onTap: () => _openDriverAsset(path, title: label),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(label,
                  style: const TextStyle(fontSize: 12,
                      fontWeight: FontWeight.w800)),
              ),
              Chip(
                label: Text(_friendlyDocumentStatus(status)),
                side: BorderSide(color: tone.withValues(alpha: .3)),
              ),
            ],
          ),
          if (reason.isNotEmpty && status == 'rejected')
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text('Motivo: $reason',
                style: const TextStyle(color: Color(0xFFB42318),
                    fontSize: 11, fontWeight: FontWeight.w700)),
            ),
          if (path.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Fotografía no cargada',
                  style: TextStyle(color: _detailMuted, fontSize: 11)),
            )
          else ...[
            const SizedBox(height: 7),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _openDriverAsset(path, title: label),
                  icon: const Icon(Icons.visibility_outlined, size: 16),
                  label: const Text('Ver'),
                ),
                OutlinedButton.icon(
                  onPressed: saving ? null : () => _updateDocumentPart(document, slot),
                  icon: const Icon(Icons.upload_file_outlined, size: 16),
                  label: const Text('Actualizar'),
                ),
                if (status != 'approved')
                  FilledButton.icon(
                    onPressed: saving ? null
                         : () => _reviewLicensePart(document, slot, 'approved',
                            generic: generic),
                    icon: const Icon(Icons.check_circle_outline, size: 16),
                    label: const Text('Aprobar'),
                  ),
                if (status != 'rejected')
                  OutlinedButton.icon(
                    onPressed: saving ? null
                         : () => _reviewLicensePart(document, slot, 'rejected',
                            generic: generic),
                    icon: const Icon(Icons.cancel_outlined, size: 16),
                    label: const Text('Rechazar'),
                  ),
                if (status != 'pending')
                  TextButton.icon(
                    onPressed: saving ? null
                         : () => _reviewLicensePart(document, slot, 'pending',
                            generic: generic),
                    icon: const Icon(Icons.restart_alt_rounded, size: 16),
                    label: const Text('Reabrir'),
                  ),
              ],
            ),
            if (status == 'approved')
              const Padding(
                padding: EdgeInsets.only(top: 5),
                child: Text('Aprobado · esta cara conserva su aprobación.',
                  style: TextStyle(color: Color(0xFF067647),
                    fontSize: 10, fontWeight: FontWeight.w700)),
              ),
          ],
        ],
      ),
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
          : OutlinedButton.icon(
              style: danger ? OutlinedButton.styleFrom(foregroundColor: svRed) : null,
              onPressed: saving ? null : run, icon: Icon(icon, size: 18), label: Text(label));
    }

    return [
      Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        SvChip(now, color),
        if (_levelName(level['level']).isNotEmpty) SvChip('Nivel ${_levelName(level['level'])}', svPurple),
        for (final i in driverIssues(_row)) SvChip(driverIssueName(i), driverIssueColor(i)),
      ]),
      const SizedBox(height: 8),
      Wrap(spacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text('${phoneText.isEmpty ? 'Sin teléfono' : phoneText} · desde ${_date(user['created_at']).split(' ').first}',
            style: const TextStyle(fontSize: 12.5, color: _detailMuted, fontWeight: FontWeight.w600)),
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
      const SizedBox(height: 6),
      Wrap(spacing: 8, runSpacing: 8, children: [
        if (status != 'approved' && widget.can('drivers.approve'))
          act(status == 'pending' ? 'Aprobar conductor' : 'Volver a activar', status == 'pending' ? Icons.check_rounded : Icons.replay_rounded, 'approved', main: true),
        if (status == 'pending' && widget.can('drivers.reject')) act('Rechazar', Icons.close_rounded, 'rejected', danger: true),
        if (status == 'approved' && widget.can('drivers.suspend')) act('Suspender', Icons.block_rounded, 'suspended', danger: true),
        if (status != 'pending' && widget.can('drivers.suspend')) act('Pasar a pendiente', Icons.schedule_rounded, 'pending'),
      ]),
      const SizedBox(height: 12),
      PersonFigures([
        ('Nota', RatingText(rating['average'], none: (num.tryParse(_text(rating['count'], '0')) ?? 0) == 0)),
        ('Pedidos', PersonFigures.text(_text(summary['done'], '—'))),
        ('Responde', PersonFigures.text(metrics['response_rate'] == null ? '—' : '${_percent(metrics['response_rate'])} %')),
        if (money) ('Plan', PersonFigures.text(_text(_row['plan'], '—'))),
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

  Widget _check(bool? ok, String title, String text, {String? action, String? tab}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(children: [
          Icon(ok == true ? Icons.check_circle_rounded : ok == null ? Icons.remove_circle_outline_rounded : Icons.cancel_rounded,
              size: 21, color: ok == true ? svGreen : ok == null ? svGray : svRed),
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
                  TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.express.delivery'),
                  MarkerLayer(markers: [
                    Marker(point: LatLng(lat, lng), width: 36, height: 36,
                        child: Container(
                          decoration: BoxDecoration(color: driverNow(_row).$2, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3)),
                          child: const Icon(Icons.two_wheeler_rounded, size: 18, color: Colors.white),
                        )),
                  ]),
                  const SimpleAttributionWidget(source: Text('OpenStreetMap contributors', style: TextStyle(fontSize: 10))),
                ]),
              ),
            ),
    );
    return [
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
      for (final r in rows)
        PersonServiceTile(r, onOpen: !widget.can('trips.view') ? null : () => showServiceDialog(context,
            channel: widget.channel, id: _text(r['id']), superAdmin: widget.canChangeEmail, onChanged: _load)),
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
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(plan.isEmpty ? 'Sin plan' : plan, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: _detailDark)),
          Text(plan.isEmpty ? 'No tiene plan vigente.' : '${driverPlanLeft(_row['plan_expires_at'])} · ${_date(_row['plan_expires_at'])}',
              style: const TextStyle(fontSize: 12.5, color: _detailMuted)),
          if (widget.canChangeEmail) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton(onPressed: saving ? null : () => _choosePlan(person), child: Text(plan.isEmpty ? 'Asignar plan' : 'Cambiar plan')),
              if (plan.isEmpty)
                OutlinedButton.icon(
                  onPressed: () async { if (await grantDriverGift(context, channel: widget.channel, driver: person)) await _load(); },
                  icon: const Icon(Icons.card_giftcard_rounded, size: 18), label: const Text('Dar regalo'))
              else
                OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: svRed),
                  onPressed: () async { if (await removeDriverSubscription(context, channel: widget.channel, driver: person)) await _load(); },
                  child: const Text('Quitar')),
            ]),
          ],
        ]),
      ),
      _Section(
        title: 'Últimos movimientos',
        icon: Icons.receipt_long_rounded,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (movements.isEmpty) const Text('Sin movimientos.', style: TextStyle(fontSize: 12.5, color: _detailMuted)),
          for (final m in movements) PersonMovementTile(m, adminMoney(m['amount'], code)),
          if (widget.canChangeEmail && _zoneRow['id'] != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    if (await adjustPersonWallet(context, zoneId: _text(_zoneRow['id']), userId: widget.userId, name: _driverName, balance: balance ?? 0, currency: code)) await _load();
                  },
                  icon: const Icon(Icons.tune_rounded, size: 18), label: const Text('Ajustar saldo'))),
            ),
        ]),
      ),
    ];
  }

  Widget _historyTab() {
    final rows = _maps(summary['log']);
    if (rows.isEmpty) return const PeopleEmpty('Todavía no hay cambios anotados.', icon: Icons.history_rounded);
    return Column(children: [
      for (final r in rows)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(padding: EdgeInsets.only(top: 5), child: Icon(Icons.circle, size: 9, color: svBlue)),
            const SizedBox(width: 11),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(driverLogText(r), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _detailDark)),
                Text('${_text(r['actor'], 'Sistema')} · ${_date(r['created_at'])}', style: const TextStyle(fontSize: 12, color: _detailMuted)),
              ]),
            ),
          ]),
        ),
    ]);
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

    final List<Widget> documentCards = documents.map((doc) {
                                final status =
                                    (doc['status'] ?? 'pending').toString();
                                final rejectionNote = _text(
                                  doc['rejection_reason'] ?? doc['notes'],
                                  '',
                                );
                                final manualIdentity =
                                    _isManualIdentityDocument(doc);

                                return Container(
                                  margin: const EdgeInsets.only(bottom: 9),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: _detailSoft,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: _detailBorder),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Wrap(
                                        spacing: 9,
                                        runSpacing: 7,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Text(
                                            _friendlyDriverDocumentType(
                                              doc['document_type'],
                                            ),
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          Chip(
                                            label: Text(
                                              _friendlyDocumentStatus(status),
                                            ),
                                          ),
                                          if (manualIdentity)
                                            const Chip(
                                              avatar: Icon(
                                                Icons.photo_library_outlined,
                                                size: 15,
                                              ),
                                              label: Text(
                                                'Revisión por fotografía',
                                              ),
                                            ),
                                        ],
                                      ),
                                      AdminDocumentReadInfo(
                                        document: doc,
                                        read: readForDocument(
                                          documentReads,
                                          doc['id'],
                                        ),
                                      ),
                                      if (!manualIdentity &&
                                          status == 'rejected' &&
                                          rejectionNote.isNotEmpty)
                                        Text(
                                          rejectionNote,
                                          style: const TextStyle(
                                            color: Color(0xFFB42318),
                                            fontSize: 11,
                                          ),
                                        ),
                                      if (_text(doc['document_type'], '')
                                          .toLowerCase() == 'driver_license') ...[
                                        const SizedBox(height: 5),
                                        const Text(
                                          'Revisa frente y reverso por separado. '
                                          'Una cara aprobada conserva su estado.',
                                          style: TextStyle(
                                            color: _detailMuted,
                                            fontSize: 11,
                                            height: 1.35,
                                          ),
                                        ),
                                        _licensePartReviewCard(doc, 'front'),
                                        _licensePartReviewCard(doc, 'back'),
                                      ] else if (!manualIdentity &&
                                          _text(doc['requirement_id'], '').isNotEmpty &&
                                          const <String>['front', 'back', 'selfie'].any(
                                            (slot) => _map(doc['review_parts']).containsKey(slot)) &&
                                          _text(doc['document_type'], '').toLowerCase() != 'driver_license') ...[
                                        const SizedBox(height: 5),
                                        const Text('Revisa por foto sin alterar las otras evidencias aprobadas.',
                                          style: TextStyle(color: _detailMuted, fontSize: 11)),
                                        for (final slot in const <String>['front', 'back', 'selfie'])
                                          if (_map(doc['review_parts']).containsKey(slot))
                                            _licensePartReviewCard(doc, slot, generic: true),
                                      ] else if (manualIdentity) ...[
                                        const SizedBox(height: 5),
                                        const Text(
                                          'Aprueba o rechaza cada fotografía por separado. '
                                          'Una evidencia aprobada permanece aprobada aunque otra se rechace.',
                                          style: TextStyle(
                                            color: _detailMuted,
                                            fontSize: 11,
                                            height: 1.35,
                                          ),
                                        ),
                                        for (final slot in const <String>[
                                          'front',
                                          'back',
                                          'selfie',
                                          'profile',
                                        ])
                                          _identityPartReviewCard(doc, slot),
                                      ] else ...[
                                        const SizedBox(height: 9),
                                        Wrap(
                                          spacing: 7,
                                          runSpacing: 8,
                                          children: [
                                            if (_text(
                                              doc['front_object_path'],
                                              '',
                                            ).isNotEmpty)
                                              OutlinedButton.icon(
                                                onPressed: () =>
                                                    _openDriverAsset(
                                                  doc['front_object_path']
                                                      ?.toString(),
                                                ),
                                                icon: const Icon(
                                                  Icons.credit_card_rounded,
                                                  size: 16,
                                                ),
                                                label: const Text('Ver frente'),
                                              ),
                                            if (_text(
                                              doc['back_object_path'],
                                              '',
                                            ).isNotEmpty)
                                              OutlinedButton.icon(
                                                onPressed: () =>
                                                    _openDriverAsset(
                                                  doc['back_object_path']
                                                      ?.toString(),
                                                ),
                                                icon: const Icon(
                                                  Icons.flip_to_back_rounded,
                                                  size: 16,
                                                ),
                                                label:
                                                    const Text('Ver reverso'),
                                              ),
                                            if (_text(
                                              doc['selfie_object_path'],
                                              '',
                                            ).isNotEmpty)
                                              OutlinedButton.icon(
                                                onPressed: () =>
                                                    _openDriverAsset(
                                                  doc['selfie_object_path']
                                                      ?.toString(),
                                                ),
                                                icon: const Icon(
                                                  Icons.face_rounded,
                                                  size: 16,
                                                ),
                                                label: const Text(
                                                  'Ver foto facial',
                                                ),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 9),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 7,
                                          children: [
                                            if (status != 'verified')
                                              FilledButton.icon(
                                                onPressed: saving
                                                    ? null
                                                    : () => _reviewDocument(
                                                          doc,
                                                          'verified',
                                                        ),
                                                icon: const Icon(
                                                  Icons
                                                      .check_circle_outline,
                                                  size: 17,
                                                ),
                                                label:
                                                    const Text('Aprobar'),
                                              ),
                                            if (status != 'rejected')
                                              OutlinedButton.icon(
                                                onPressed: saving
                                                    ? null
                                                    : () => _reviewDocument(
                                                          doc,
                                                          'rejected',
                                                        ),
                                                icon: const Icon(
                                                  Icons.cancel_outlined,
                                                  size: 17,
                                                ),
                                                label:
                                                    const Text('Rechazar'),
                                              ),
                                            if (status != 'pending')
                                              TextButton.icon(
                                                onPressed: saving
                                                    ? null
                                                    : () => _reviewDocument(
                                                          doc,
                                                          'pending',
                                                        ),
                                                icon: const Icon(
                                                  Icons.restart_alt,
                                                  size: 17,
                                                ),
                                                label: const Text(
                                                  'Reabrir revisión',
                                                ),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                );
    }).toList();

    return _DialogFrame(
      title: loading ? 'Conductor' : _driverName,
      subtitle: loading
          ? 'Cargando su ficha…'
          : driverVehicle({...activeVehicle, 'vehicle': '${_text(activeVehicle['brand'], '')} ${_text(activeVehicle['model'], '')}'.trim()}),
      fill: true,
      leading: PersonAvatar(loading ? '' : _driverName, dot: driverDot(_row), size: 46),
      actions: [
        TextButton(
          onPressed: saving ? null : () => Navigator.pop(context, _reads > 1),
          child: const Text('Cerrar'),
        ),
        if (_tab == 'Datos y vehículo' && widget.can('drivers.edit')) FilledButton.icon(
          onPressed: loading || saving ? null : _save,
          icon: saving
              ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.save_rounded, size: 17),
          label: const Text('Guardar cambios'),
        ),
      ],
      child: loading
          ? const Center(child: CircularProgressIndicator())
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
                      if (_tab == 'Documentos')
                      _Section(
                        title: 'Fotos para aprobación',
                        icon: Icons.photo_library_outlined,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                if (profilePhotoPath.isNotEmpty)
                                  OutlinedButton.icon(
                                    onPressed: () => _openDriverAsset(
                                      profilePhotoPath,
                                    ),
                                    icon: const Icon(Icons.account_circle_outlined),
                                    label: const Text('Ver foto de perfil'),
                                  ),
                                OutlinedButton.icon(
                                  onPressed: saving ? null : _changeProfilePhoto,
                                  icon: const Icon(Icons.add_a_photo_outlined),
                                  label: Text(
                                    profilePhotoPath.isEmpty
                                        ? 'Agregar foto de perfil'
                                        : 'Actualizar foto de perfil',
                                  ),
                                ),
                                for (var i = 0; i < vehiclePhotos.length; i++)
                                  OutlinedButton.icon(
                                    onPressed: () => _openDriverAsset(vehiclePhotos[i]),
                                    icon: const Icon(Icons.directions_car_outlined),
                                    label: Text('Foto vehículo ${i + 1}'),
                                  ),
                              ],
                            ),
                            if (profilePhotoPath.isEmpty && vehiclePhotos.isEmpty)
                              const Text(
                                'El conductor todavía no cargó fotografías.',
                                style: TextStyle(
                                  color: _detailMuted,
                                  fontSize: 11,
                                ),
                              )
                            else if (vehiclePhotos.isEmpty)
                              const Padding(
                                padding: EdgeInsets.only(top: 8),
                                child: Text(
                                  'No hay fotos del vehículo cargadas.',
                                  style: TextStyle(
                                    color: _detailMuted,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (_tab == 'Datos y vehículo') _Section(
                        title: 'Datos personales y operación',
                        icon: Icons.person_rounded,
                        child: Column(
                          children: [
                            TextField(
                              controller: fullName,
                              decoration: const InputDecoration(labelText: 'Nombre completo'),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: phone,
                              decoration: const InputDecoration(labelText: 'Teléfono'),
                            ),
                            const SizedBox(height: 10),
                            TextFormField(
                              key: ValueKey('driver-email-${_text(user['email'], '')}'),
                              initialValue: _text(user['email'], ''),
                              readOnly: true,
                              decoration: const InputDecoration(
                                labelText: 'Correo (solo lectura)',
                              ),
                            ),
                            if (widget.canChangeEmail) Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                onPressed: _changeEmail,
                                icon: const Icon(Icons.alternate_email_rounded, size: 18),
                                label: const Text('Cambiar correo'),
                              ),
                            ),
                            const SizedBox(height: 6),
                            LayoutBuilder(
                              builder: (_, c) {
                                final w = c.maxWidth < 560 ? c.maxWidth : (c.maxWidth - 10) / 2;
                                return Wrap(
                                  spacing: 10,
                                  runSpacing: 10,
                                  children: [
                                    SizedBox(
                                      width: w,
                                      child: AdminDropdownField<String>(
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
                                    ),
                                    SizedBox(
                                      width: w,
                                      child: AdminDropdownField<String>(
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
                                    ),
                                    SizedBox(
                                      width: w,
                                      child: AdminDropdownField<String>(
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
                                    ),
                                    SizedBox(
                                      width: w,
                                      child: AdminDropdownField<String>(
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
                                    ),
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 10),
                            AdminDropdownField<String>(
                              key: ValueKey('driver-zone-${countryCode ?? 'unselected'}'),
                              initialValue: selectedZoneId,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Zona / ciudad',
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
                                                : ' · ' + _text(z['name'])) +
                                            ' · ' +
                                            _text(z['region_department'], _text(z['currency_code'])),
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
                            const SizedBox(height: 10),
                            TextField(
                              controller: license,
                              decoration: InputDecoration(
                                labelText: 'Número de licencia',
                                helperText: license.text.trim().isEmpty && licenseReadHint != null
                                    ? 'Leído de la licencia: $licenseReadHint'
                                    : null,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_tab == 'Servicios') _workPermissionPanel(),
                      if (_tab == 'Datos y vehículo') _Section(
                        title: 'Vehículo',
                        icon: Icons.two_wheeler_rounded,
                        child: Column(
                          children: [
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
                            const SizedBox(height: 10),
                            LayoutBuilder(
                              builder: (_, c) {
                                final w = c.maxWidth < 560 ? c.maxWidth : (c.maxWidth - 10) / 2;
                                return Wrap(
                                  spacing: 10,
                                  runSpacing: 10,
                                  children: [
                                    SizedBox(width: w, child: TextField(controller: brand, decoration: const InputDecoration(labelText: 'Marca'))),
                                    SizedBox(width: w, child: TextField(controller: model, decoration: const InputDecoration(labelText: 'Modelo'))),
                                    SizedBox(width: w, child: TextField(controller: color, decoration: const InputDecoration(labelText: 'Color'))),
                                    SizedBox(width: w, child: TextField(controller: plate, decoration: const InputDecoration(labelText: 'Placa'))),
                                    SizedBox(width: w, child: TextField(controller: year, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Año'))),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      if (_tab == 'Documentos') _Section(
                        title: 'Documentos e identidad',
                        icon: Icons.badge_rounded,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Revisa las imágenes y aprueba o rechaza cada '
                              'documento. No necesitas editar datos técnicos.',
                              style: TextStyle(color: _detailMuted, fontSize: 12),
                            ),
                            const SizedBox(height: 10),
                            AdminDocumentCounters(
                              labels: documents
                                  .map((d) => _friendlyDocumentStatus(
                                      d['status'] ?? 'pending'))
                                  .toList(),
                            ),
                            const SizedBox(height: 12),
                            if (documents.isEmpty)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 10),
                                child: Text(
                                  'El conductor todavía no cargó documentos.',
                                  style: TextStyle(color: _detailMuted, fontSize: 11),
                                ),
                              )
                            else if (_wideDocumentLayout)
                              SizedBox(
                                height: 620,
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: SingleChildScrollView(
                                        child: Column(children: documentCards),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    SizedBox(
                                      width: 340,
                                      child: AdminDocumentViewer(
                                        path: _viewerPath,
                                        title: _viewerTitle.isEmpty
                                            ? 'Vista previa del documento'
                                            : _viewerTitle,
                                        onClose: _viewerPath == null
                                            ? null
                                            : () => setState(() {
                                                  _viewerPath = null;
                                                  _viewerTitle = '';
                                                }),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              ...documentCards,
                            const Divider(),
                            const Text(
                              'Historial de verificaciones de identidad',
                              style: TextStyle(fontWeight: FontWeight.w900),
                            ),
                            const Text(
                              'Estos son intentos anteriores de verificación, '
                              'no los estados individuales de las fotografías.',
                              style: TextStyle(color: _detailMuted, fontSize: 11),
                            ),
                            if (verifications.isEmpty)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 8),
                                child: Text('Aún no se realizó la revisión.',
                                  style: TextStyle(color: _detailMuted, fontSize: 11)),
                              )
                            else
                              ...verifications.take(3).map((v) {
                                final status = _text(v['status'], 'pending');
                                return Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 7),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.fact_check_outlined, size: 18),
                                      const SizedBox(width: 9),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            const Text('Intento de verificación manual',
                                              style: TextStyle(fontWeight: FontWeight.w600)),
                                            Text(_date(v['created_at']),
                                              style: const TextStyle(
                                                color: _detailMuted, fontSize: 10)),
                                          ],
                                        ),
                                      ),
                                      Chip(label: Text(
                                        _friendlyDocumentStatus(status),
                                      )),
                                    ],
                                  ),
                                );
                              }),
                          ],
                        ),
                      ),
                      if (_tab == 'Datos y vehículo') _Section(
                        title: 'Cuenta',
                        icon: Icons.insights_rounded,
                        child: _InfoGrid([
                          ('Calificación', '${_text(rating['average'], '0')} / 5 · ${_text(rating['count'], '0')} evaluaciones'),
                          ('Suscripción', subscription.isEmpty ? 'Sin suscripción' : '${_text(subscription['plan_name'])} · ${friendlyStatus(_text(subscription['status']))}'),
                          ('Vence suscripción', _date(subscription['expires_at'])),
                          ('Cuenta', qa.isEmpty ? 'Cuenta real' : '${_text(qa['group_name'])} · ${_text(qa['role'])}'),
                          ('Empresa / sindicato', partner.isEmpty ? 'Sin organización' : _text(partner['name'])),
                          ('Alta', _date(user['created_at'])),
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
  const _UserEditorDialog({
    required this.userId,
    required this.channel,
  });

  @override
  State<_UserEditorDialog> createState() => _UserEditorDialogState();
}

class _UserEditorDialogState extends State<_UserEditorDialog> {
  bool loading = true;
  bool saving = false;
  String? error;
  Map<String, dynamic> detail = const {};
  List<Map<String, dynamic>> zones = const [];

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

  Future<void> _load() async {
    try {
      final detailValue = await supabase.rpc(
        'admin_user_detail_v2',
        params: {
          'p_user_id': widget.userId,
          'p_channel': widget.channel,
        },
      );
      final loadedZones = await _zones(widget.channel);
      final loaded = _map(detailValue);
      final user = _map(loaded['user']);
      fullName.text = _text(user['full_name'], '');
      phone.text = _text(user['phone'], '');

      if (!mounted) return;
      setState(() {
        detail = loaded;
        zones = loadedZones;
        activeMode = _text(user['active_mode'], 'passenger');
        accountStatus = _text(user['account_status'], 'active');
        zoneId = user['last_zone_id']?.toString() ??
            _map(loaded['zone'])['id']?.toString();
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
      await supabase.rpc(
        'admin_update_user_profile_v2',
        params: {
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

  @override
  Widget build(BuildContext context) {
    final user = _map(detail['user']);
    final wallet = _map(detail['wallet']);
    final rating = _map(detail['rating_summary']);
    final qa = _map(detail['qa']);
    final recentTrips = _maps(detail['recent_trips']);

    final displayName = fullName.text.trim().isNotEmpty
        ? fullName.text.trim()
        : _text(user['full_name'], _text(user['email'], '?'));
    return _DialogFrame(
      title: 'Ficha del usuario',
      subtitle: loading ? 'Cargando perfil...' : _text(user['email'], widget.userId),
      leading: _InitialsAvatar(displayName),
      trailing: AdminStatusPill(
        label: _accountLabel(accountStatus),
        color: adminStatusColor(accountStatus),
      ),
      actions: [
        TextButton(
          onPressed: saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cerrar'),
        ),
        FilledButton.icon(
          onPressed: loading || saving ? null : _save,
          icon: saving
              ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.save_rounded, size: 17),
          label: const Text('Guardar cambios'),
        ),
      ],
      child: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null && detail.isEmpty
              ? Center(child: Text(error!, style: const TextStyle(color: Colors.red)))
              : SingleChildScrollView(
                  child: Column(
                    children: [
                      if (error != null)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(10),
                          color: const Color(0xFFFFF1F1),
                          child: Text(error!, style: const TextStyle(color: Color(0xFFB42318))),
                        ),
                      _Section(
                        title: 'Perfil y cuenta',
                        icon: Icons.person_rounded,
                        child: LayoutBuilder(
                          builder: (_, c) {
                            // Tres columnas en diálogos anchos, como en la referencia; una en pantallas angostas.
                            final columns = c.maxWidth < 480
                                ? 1
                                : c.maxWidth < 680
                                    ? 2
                                    : 3;
                            final w = (c.maxWidth - 14.0 * (columns - 1)) / columns;
                            return Wrap(
                              spacing: 14,
                              runSpacing: 12,
                              children: [
                                SizedBox(
                                  width: w,
                                  child: AdminFormField(
                                    label: 'Nombre completo',
                                    child: TextField(
                                      controller: fullName,
                                      decoration: const InputDecoration(isDense: true),
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: w,
                                  child: AdminFormField(
                                    label: 'Teléfono',
                                    child: TextField(
                                      controller: phone,
                                      decoration: const InputDecoration(isDense: true),
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: w,
                                  child: AdminFormField(
                                    label: 'Correo (solo lectura)',
                                    child: TextFormField(
                                      initialValue: _text(user['email'], ''),
                                      readOnly: true,
                                      decoration: const InputDecoration(isDense: true),
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: w,
                                  child: AdminFormField(
                                    label: 'Modo activo',
                                    child: AdminDropdownField<String>(
                                      initialValue: activeMode,
                                      decoration: const InputDecoration(isDense: true),
                                      items: const [
                                        DropdownMenuItem(value: 'passenger', child: Text('Pasajero')),
                                        DropdownMenuItem(value: 'driver', child: Text('Conductor')),
                                      ],
                                      onChanged: (value) {
                                        if (value != null) setState(() => activeMode = value);
                                      },
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: w,
                                  child: AdminFormField(
                                    label: 'Estado',
                                    child: AdminDropdownField<String>(
                                      initialValue: accountStatus,
                                      decoration: const InputDecoration(isDense: true),
                                      items: const [
                                        DropdownMenuItem(value: 'active', child: Text('Activa')),
                                        DropdownMenuItem(value: 'suspended', child: Text('Suspendida')),
                                        DropdownMenuItem(value: 'blocked', child: Text('Bloqueada')),
                                      ],
                                      onChanged: (value) {
                                        if (value != null) setState(() => accountStatus = value);
                                      },
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: w,
                                  child: AdminFormField(
                                    label: 'Zona',
                                    child: AdminDropdownField<String?>(
                                      initialValue: zoneId,
                                      decoration: const InputDecoration(isDense: true),
                                      items: [
                                        const DropdownMenuItem<String?>(
                                          value: null,
                                          child: Text('Sin zona asignada'),
                                        ),
                                        ...zones.map(
                                          (z) => DropdownMenuItem<String?>(
                                            value: z['id']?.toString(),
                                            child: Text(_text(z['name'])),
                                          ),
                                        ),
                                      ],
                                      onChanged: (value) => setState(() => zoneId = value),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                      _Section(
                        title: 'Resumen',
                        icon: Icons.analytics_outlined,
                        child: _InfoGrid([
                          ('Billetera', wallet.isEmpty ? 'Sin billetera' : _money(wallet['balance'], _text(wallet['currency'], ''))),
                          ('Calificación', '${_text(rating['average'], '0')} / 5 · ${_text(rating['count'], '0')} evaluaciones'),
                          ('Cuenta', qa.isEmpty ? 'Cuenta real' : '${_text(qa['group_name'])} · ${_text(qa['role'])}'),
                          ('Alta', _date(user['created_at'])),
                        ]),
                      ),
                      _Section(
                        title: 'Viajes recientes',
                        icon: Icons.local_taxi_outlined,
                        child: recentTrips.isEmpty
                            ? const Text(
                                'No hay viajes recientes.',
                                style: TextStyle(color: _detailMuted),
                              )
                            : Column(
                                children: recentTrips.take(10).map(
                                  (trip) => Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Row(
                                      children: [
                                        const AdminIconTile(icon: Icons.route_rounded),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                _text(trip['pickup_address'], 'Origen') +
                                                    ' → ' +
                                                    _text(trip['destination_address'], 'Destino'),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: _detailDark,
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                _money(trip['final_fare']) +
                                                    ' · ' +
                                                    _date(trip['created_at']),
                                                style: const TextStyle(
                                                  color: _detailMuted,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              if (_text(trip['counterpart_name'], '').isNotEmpty) ...[
                                                const SizedBox(height: 2),
                                                Text(
                                                  (trip['role'] == 'driver'
                                                          ? 'Pasajero: '
                                                          : 'Conductor: ') +
                                                      _text(trip['counterpart_name']) +
                                                      (trip['role'] == 'driver'
                                                          ? ''
                                                          : [
                                                              _text(trip['driver_vehicle'], ''),
                                                              _text(trip['driver_plate'], ''),
                                                            ]
                                                              .where((part) => part.isNotEmpty)
                                                              .map((part) => ' · ' + part)
                                                              .join()),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    color: _detailDark,
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        AdminStatusPill(
                                          label: friendlyStatus(_text(trip['status'], '—')),
                                          color: adminStatusColor(_text(trip['status'], '')),
                                        ),
                                      ],
                                    ),
                                  ),
                                ).toList(),
                              ),
                      ),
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

  static const _supportCopy = {
    'reassign': ('Reasignar viaje', 'El viaje pasa al conductor que elijas. El conductor anterior vuelve a estar disponible.'),
    'release': ('Liberar viaje', 'El viaje se cancela y se vuelve a buscar conductor. El pasajero recibirá un aviso para pedir otro viaje.'),
    'cancel': ('Cancelar viaje', 'El viaje se cancela sin tarifa de cancelación.'),
    'start': ('Iniciar viaje', 'Se inicia el viaje sin el PIN de abordaje. Úsalo solo si el conductor y el pasajero ya están juntos.'),
    'complete': ('Completar viaje', 'El viaje se marca como completado. Si el pago es en efectivo o QR, queda como pagado.'),
  };

  Future<String?> _askReason(String action) async {
    final controller = TextEditingController();
    final (title, warning) = _supportCopy[action]!;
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
      drivers = _maps(await supabase.rpc(
        'admin_available_drivers_v2',
        params: {'p_channel': widget.channel},
      ));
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
    return _DialogFrame(
      title: 'Detalle del viaje',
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
            return const Center(child: CircularProgressIndicator());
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
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 7),
                        child: Icon(Icons.south_rounded, size: 18, color: _detailMuted),
                      ),
                      Text(
                        _text(request['destination_address'], 'Destino'),
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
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
                        ('Tarifa propuesta', _money(request['proposed_fare'], currency)),
                        ('Tarifa final', _money(trip['final_fare'], currency)),
                        ('Método solicitado', friendlyPaymentMethod(_text(request['payment_method']))),
                        ('Estado de pago', friendlyStatus(_text(trip['payment_status']))),
                        ('Modo de precio', friendlyPricingMode(_text(request['pricing_mode']))),
                        ('Demanda', '${friendlyDemand(_text(request['demand_level']))} · x${_text(request['demand_multiplier'], '1')}'),
                      ]),
                      if (payments.isNotEmpty) ...[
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
                                style: const TextStyle(fontWeight: FontWeight.w900),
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
