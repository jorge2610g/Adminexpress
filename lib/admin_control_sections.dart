import 'dart:async';

import 'package:flutter/material.dart';
import 'core/admin_responsive.dart';
import 'package:image_picker/image_picker.dart';
import 'partner_panel.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_friendly_labels.dart';
import 'core/admin_money.dart';
import 'core/admin_hero.dart';
import 'core/admin_ui.dart';
import 'core/admin_dropdown_field.dart';
import 'package:latlong2/latlong.dart';

import 'core/supabase_client.dart';
import 'admin_environment_store.dart';
import 'admin_polygon_editor.dart';
import 'admin_driver_document_requirements.dart';
import 'admin_country_coverage.dart';
import 'admin_zone_coverage_editor.dart';
import 'admin_notification_schedules.dart';
import 'admin_comm_support_avisos.dart';
import 'admin_live_meeting.dart';
import 'core/admin_zone_coverage_label.dart';
import 'core/admin_zone_passenger_services.dart';
import 'core/admin_service_bar_order.dart';
import 'core/admin_zone_clock.dart';

const Color _blue = Color(0xFF2563EB);
const Color _dark = Color(0xFF0F172A);
const Color _muted = Color(0xFF64748B);

Color _partnerBrandColorValue(dynamic value) {
  final text = value?.toString() ?? '';
  final hex = text.startsWith('#') ? text.substring(1) : text;
  final parsed = int.tryParse(hex, radix: 16);
  return parsed == null ? const Color(0xFFEAF2FF) : Color(0xFF000000 | parsed);
}

class AdminDispatchPage extends StatefulWidget {
  final String channel;
  final String? countryCode;
  final String? zoneId;

  const AdminDispatchPage({
    super.key,
    this.channel = 'preview',
    this.countryCode,
    this.zoneId,
  });

  @override
  State<AdminDispatchPage> createState() => _AdminDispatchPageState();
}

class _AdminDispatchPageState extends State<AdminDispatchPage> {
  int revision = 0;

  String _countryCode(Map<String, dynamic> row) {
    final direct = row['country_code']?.toString().trim().toUpperCase();
    if (direct != null && direct.isNotEmpty) return direct;
    final country = row['country']?.toString().trim().toLowerCase() ?? '';
    if (country == 'chile') return 'CL';
    if (country == 'bolivia') return 'BO';
    return country.toUpperCase();
  }

  bool _vehicleCompatible(
    Map<String, dynamic> ride,
    Map<String, dynamic> driver,
  ) {
    final category = ride['category']?.toString() ?? '';
    final raw = driver['vehicle_types'];
    final vehicleTypes = raw is List
        ? raw.map((value) => value.toString()).toSet()
        : <String>{};
    if (vehicleTypes.isEmpty) return false;
    switch (category) {
      case 'motorcycle':
        return vehicleTypes.contains('motorcycle');
      case 'xl':
        return vehicleTypes.contains('xl');
      case 'economy':
      case 'comfort':
        return vehicleTypes.contains('car') || vehicleTypes.contains('xl');
      default:
        return true;
    }
  }

  List<Map<String, dynamic>> _driversForService(
    Map<String, dynamic> service,
    List<Map<String, dynamic>> drivers, {
    required bool ride,
  }) {
    final zoneId = service['zone_id']?.toString();
    return drivers.where((driver) {
      final driverZone = driver['zone_id']?.toString();
      if (zoneId != null && zoneId.isNotEmpty && driverZone != zoneId) {
        return false;
      }
      return !ride || _vehicleCompatible(service, driver);
    }).toList();
  }

  Future<({
    List<Map<String, dynamic>> rides,
    List<Map<String, dynamic>> deliveries,
    List<Map<String, dynamic>> drivers,
  })> _load() async {
    final values = await Future.wait([
      supabase.rpc(
        'admin_open_service_requests_v2',
        params: {'p_channel': widget.channel},
      ),
      supabase.rpc(
        'admin_available_drivers_v2',
        params: {'p_channel': widget.channel},
      ),
      supabase.rpc(
        'admin_zone_list_for_country',
        params: {'p_country_code': widget.countryCode},
      ),
    ]);
    final requests = _map(values[0]);
    final zones = _list(values[2]);
    final scopedZoneIds = <String>{};

    if (widget.zoneId != null && widget.zoneId!.isNotEmpty) {
      scopedZoneIds.add(widget.zoneId!);
    } else if (widget.countryCode != null &&
        widget.countryCode!.isNotEmpty) {
      scopedZoneIds.addAll(
        zones
            .where((row) => _countryCode(row) == widget.countryCode)
            .map((row) => row['id']?.toString())
            .whereType<String>()
            .where((value) => value.isNotEmpty),
      );
    }

    bool inScope(Map<String, dynamic> row) {
      if (widget.zoneId == null && widget.countryCode == null) return true;
      final zoneId = row['zone_id']?.toString();
      return zoneId != null && scopedZoneIds.contains(zoneId);
    }

    // Cada solicitud lleva la moneda de su zona para mostrar el importe correcto.
    final currencyByZone = <String, String>{
      for (final zone in zones)
        if (zone['id'] != null && zone['currency_code'] != null)
          zone['id'].toString(): zone['currency_code'].toString(),
    };
    Map<String, dynamic> withCurrency(Map<String, dynamic> row) => {
          ...row,
          'currency': currencyByZone[row['zone_id']?.toString()] ?? '',
        };

    return (
      rides: _list(requests['rides']).where(inScope).map(withCurrency).toList(),
      deliveries:
          _list(requests['deliveries']).where(inScope).map(withCurrency).toList(),
      drivers: _list(values[1]).where(inScope).toList(),
    );
  }

  Future<void> _assignRide(
    Map<String, dynamic> ride,
    List<Map<String, dynamic>> drivers,
  ) async {
    final compatibleDrivers = _driversForService(
      ride,
      drivers,
      ride: true,
    );
    if (compatibleDrivers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No hay conductores compatibles con la zona y categoría del viaje.',
          ),
        ),
      );
      return;
    }

    String? driverId = compatibleDrivers.first['id']?.toString();
    final fare = TextEditingController(
      text: ride['proposed_fare']?.toString() ?? '',
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Asignar viaje'),
          content: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  (ride['pickup_address'] ?? 'Origen').toString() +
                      ' → ' +
                      (ride['destination_address'] ?? 'Destino').toString(),
                ),
                const SizedBox(height: 14),
                AdminDropdownField<String>(
                  initialValue: driverId,
                  decoration:
                      const InputDecoration(labelText: 'Conductor disponible'),
                  items: compatibleDrivers
                      .map(
                        (driver) => DropdownMenuItem(
                          value: driver['id'].toString(),
                          child: Text(
                            (driver['name'] ?? 'Conductor').toString() +
                                ' · ★ ' +
                                (driver['rating'] ?? '—').toString(),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setLocal(() => driverId = value),
                ),
                const SizedBox(height: 10),
                _NumberField(
                  controller: fare,
                  label: 'Tarifa final',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: driverId == null
                  ? null
                  : () => Navigator.pop(dialogContext, true),
              child: const Text('Asignar'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && driverId != null) {
      try {
        await supabase.rpc(
          'admin_assign_ride_v2',
          params: {
            'p_ride_request_id': ride['id'],
            'p_driver_id': driverId,
            'p_final_fare': _num(fare.text),
            'p_channel': widget.channel,
          },
        );
        if (mounted) {
          setState(() => revision++);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Viaje asignado.')),
          );
        }
      } catch (e) {
        if (mounted) _snack(context, e);
      }
    }

    fare.dispose();
  }

  Future<void> _assignDelivery(
    Map<String, dynamic> delivery,
    List<Map<String, dynamic>> drivers,
  ) async {
    final compatibleDrivers = _driversForService(
      delivery,
      drivers,
      ride: false,
    );
    if (compatibleDrivers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No hay repartidores disponibles en esta zona.'),
        ),
      );
      return;
    }

    String? driverId = compatibleDrivers.first['id']?.toString();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Asignar delivery'),
          content: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  (delivery['pickup_address'] ?? 'Origen').toString() +
                      ' → ' +
                      (delivery['dropoff_address'] ?? 'Destino').toString(),
                ),
                const SizedBox(height: 14),
                AdminDropdownField<String>(
                  initialValue: driverId,
                  decoration:
                      const InputDecoration(labelText: 'Repartidor disponible'),
                  items: compatibleDrivers
                      .map(
                        (driver) => DropdownMenuItem(
                          value: driver['id'].toString(),
                          child: Text(
                            (driver['name'] ?? 'Conductor').toString() +
                                ' · ★ ' +
                                (driver['rating'] ?? '—').toString(),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setLocal(() => driverId = value),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: driverId == null
                  ? null
                  : () => Navigator.pop(dialogContext, true),
              child: const Text('Asignar'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && driverId != null) {
      try {
        await supabase.rpc(
          'admin_assign_delivery_v2',
          params: {
            'p_delivery_id': delivery['id'],
            'p_driver_id': driverId,
            'p_channel': widget.channel,
          },
        );
        if (mounted) {
          setState(() => revision++);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Delivery asignado.')),
          );
        }
      } catch (e) {
        if (mounted) _snack(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<
        ({
          List<Map<String, dynamic>> rides,
          List<Map<String, dynamic>> deliveries,
          List<Map<String, dynamic>> drivers,
        })>(
      key: ValueKey(revision),
      future: _load(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const _Loading(title: 'Cargando despacho');
        }
        if (snapshot.hasError) {
          return _Error(
            error: snapshot.error,
            onRetry: () => setState(() => revision++),
          );
        }

        final data = snapshot.data ??
            (
              rides: <Map<String, dynamic>>[],
              deliveries: <Map<String, dynamic>>[],
              drivers: <Map<String, dynamic>>[],
            );

        return ListView(
          padding: const EdgeInsets.all(22),
          children: [
            _Header(
              title: widget.channel == 'preview'
                  ? 'Despacho manual · Prueba'
                  : 'Despacho manual · Producción',
              subtitle: widget.channel == 'preview'
                  ? 'Solo solicitudes y conductores de Prueba.'
                  : 'Solo servicios reales de clientes en Producción.',
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              decoration: BoxDecoration(
                color: adminUiBlueSoft,
                border: Border.all(color: const Color(0xFFCFDCF7)),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.directions_car_rounded,
                      color: _blue,
                      size: 17,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Conductores disponibles ahora: ' +
                        data.drivers.length.toString(),
                    style: const TextStyle(
                      color: _blue,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Solicitudes de viaje',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            if (data.rides.isEmpty)
              const _Empty(text: 'No hay viajes esperando asignación.')
            else
              ...data.rides.map(
                (row) => _DispatchItem(
                  icon: Icons.local_taxi_rounded,
                  title:
                      friendlyAddress(
                        (row['pickup_address'] ?? 'Origen').toString(),
                      ) +
                      ' → ' +
                      friendlyAddress(
                        (row['destination_address'] ?? 'Destino').toString(),
                      ),
                  subtitle:
                      (row['passenger_name'] ?? 'Pasajero').toString() +
                      ' · ' +
                      adminMoney(
                        row['proposed_fare'],
                        row['currency']?.toString(),
                      ),
                  onAssign: () => _assignRide(row, data.drivers),
                ),
              ),
            const SizedBox(height: 22),
            const Text(
              'Delivery esperando',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            if (data.deliveries.isEmpty)
              const _Empty(text: 'No hay delivery esperando asignación.')
            else
              ...data.deliveries.map(
                (row) => _DispatchItem(
                  icon: Icons.local_shipping_rounded,
                  title:
                      friendlyAddress(
                        (row['pickup_address'] ?? 'Origen').toString(),
                      ) +
                      ' → ' +
                      friendlyAddress(
                        (row['dropoff_address'] ?? 'Destino').toString(),
                      ),
                  subtitle:
                      (row['customer_name'] ?? 'Cliente').toString() +
                      ' · ' +
                      adminMoney(
                        row['proposed_fare'],
                        row['currency']?.toString(),
                      ),
                  onAssign: () => _assignDelivery(row, data.drivers),
                ),
              ),
          ],
        );
      },
    );
  }
}

class AdminAuditPage extends StatefulWidget {
  const AdminAuditPage({super.key});

  @override
  State<AdminAuditPage> createState() => _AdminAuditPageState();
}

class _AdminAuditPageState extends State<AdminAuditPage> {
  int revision = 0;

  String _actionLabel(Object? raw, [Object? entityType]) {
    final action = raw?.toString();
    final entity = entityType?.toString();

    if (action == 'upsert' && entity == 'service_zone_polygon') {
      return 'Polígono de cobertura actualizado';
    }
    if (action == 'resolve' && entity == 'emergency') {
      return 'Emergencia resuelta';
    }
    if (action == 'create' && entity == 'build_job') {
      return 'Compilación solicitada';
    }
    if (action == 'update' && entity == 'app_settings') {
      return 'Configuración actualizada';
    }

    return switch (action) {
      'update_user_profile' => 'Perfil de usuario actualizado',
      'update_driver_profile' => 'Perfil de conductor actualizado',
      'upsert_driver_document' => 'Documento de conductor actualizado',
      'send_announcement' => 'Aviso / promoción enviada',
      'set_driver_approval' => 'Estado de conductor cambiado',
      'set_account_status' => 'Estado de cuenta cambiado',
      'service_zone_polygon' => 'Polígono de cobertura actualizado',
      'upsert_service_zone_polygon' => 'Polígono de cobertura actualizado',
      'update_service_zone_polygon' => 'Polígono de cobertura actualizado',
      'upsert_zone' => 'Zona actualizada',
      'set_zone_service' => 'Servicio de zona actualizado',
      'update_fare_rule' => 'Tarifa actualizada',
      'set_fare_rule' => 'Tarifa actualizada',
      final value when value != null && value.isNotEmpty =>
        value.replaceAll('_', ' '),
      _ => 'Acción administrativa',
    };
  }

  String _entityLabel(Object? raw) {
    return switch (raw?.toString()) {
      'driver_profile' => 'Conductor',
      'driver_document' => 'Documento',
      'user' => 'Usuario',
      'notifications' => 'Notificaciones',
      'service_zone_polygon' => 'Polígono de zona',
      'service_zone' => 'Zona',
      'fare_rule' => 'Tarifa',
      'zone_service' => 'Servicio',
      'driver_subscription' => 'Suscripción',
      final value when value != null && value.isNotEmpty =>
        value.replaceAll('_', ' '),
      _ => 'Sistema',
    };
  }

  List<String> _detailLines(Object? raw) {
    if (raw is! Map || raw.isEmpty) return const [];
    final map = Map<String, dynamic>.from(raw);
    return map.entries
        .map((entry) {
          final key = entry.key
              .replaceAll('_', ' ')
              .replaceFirstMapped(
                RegExp(r'^[a-z]'),
                (m) => m.group(0)!.toUpperCase(),
              );
          final value = entry.value;
          final rendered = value is Map || value is List
              ? value.toString()
              : (value?.toString() ?? '—');
          return '$key: $rendered';
        })
        .toList();
  }

  Future<void> _showDetail(Map<String, dynamic> row) async {
    final lines = _detailLines(row['details']);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_actionLabel(row['action'], row['entity_type'])),
        content: SizedBox(
          width: 620,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ReadOnlyRow(
                  label: 'Módulo',
                  value: _entityLabel(row['entity_type']),
                ),
                _ReadOnlyRow(
                  label: 'Administrador',
                  value: (row['admin_name'] ?? 'Administrador').toString(),
                ),
                _ReadOnlyRow(
                  label: 'Fecha',
                  value: _formatDate(row['created_at']),
                ),
                _ReadOnlyRow(
                  label: 'ID',
                  value: (row['entity_id'] ?? '—').toString(),
                ),
                if (lines.isNotEmpty) ...[
                  const Divider(height: 26),
                  const Text(
                    'Cambios registrados',
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  ...lines.map(
                    (line) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: SelectableText(
                        line,
                        style: const TextStyle(
                          color: _muted,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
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
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final value = await supabase.rpc(
      'admin_audit_list',
      params: {'p_limit': 300},
    );
    return _list(value);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      key: ValueKey(revision),
      future: _load(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const _Loading(title: 'Cargando auditoría');
        }
        if (snapshot.hasError) {
          return _Error(
            error: snapshot.error,
            onRetry: () => setState(() => revision++),
          );
        }

        final rows = snapshot.data ?? const [];
        return ListView(
          padding: const EdgeInsets.all(22),
          children: [
            const _Header(
              title: 'Auditoría',
              subtitle:
                  'Registro de cambios sensibles realizados desde Express Admin.',
            ),
            const SizedBox(height: 18),
            if (rows.isEmpty)
              const _Empty(text: 'Todavía no hay acciones auditadas.')
            else
              ...rows.map(
                (row) => Card(
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading:
                        const Icon(Icons.history_rounded, color: _blue),
                    title: Text(
                      _actionLabel(row['action'], row['entity_type']),
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                    subtitle: Text(
                      _entityLabel(row['entity_type']) +
                          ' · ' +
                          (row['admin_name'] ?? 'Administrador').toString() +
                          ' · ' +
                          _formatDate(row['created_at']) +
                          '\nID: ' +
                          (row['entity_id'] ?? '—').toString(),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _showDetail(row),
                    isThreeLine: true,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class AdminZonesPage extends StatefulWidget {
  final String channel;
  final String? countryCode;
  final String? zoneId;
  // Entorno elegido arriba en «Mostrar datos»: el editor configura los
  // servicios y la portada de pasajeros de ese entorno.
  final String servicesChannel;

  const AdminZonesPage({
    super.key,
    this.channel = 'production',
    this.countryCode,
    this.zoneId,
    this.servicesChannel = 'production',
  });

  @override
  State<AdminZonesPage> createState() => _AdminZonesPageState();
}

class _AdminZonesPageState extends State<AdminZonesPage> {
  int revision = 0;

  AdminEnvironmentStore get _environment =>
      AdminEnvironmentStore(widget.channel);

  Future<List<Map<String, dynamic>>> _load() async {
    final selectedZoneId = widget.zoneId;
    if (selectedZoneId == null || selectedZoneId.isEmpty) return const [];

    if (_environment.isPreview) {
      final zones = (await _environment.previewList('service_zones'))
          .where((zone) => zone['id']?.toString() == selectedZoneId)
          .toList();
      final methods = await _environment.previewList('zone_payment_methods');
      return zones.map((zone) {
        final id = zone['id']?.toString();
        return <String, dynamic>{
          ...zone,
          'payment_methods': methods
              .where((method) => method['zone_id']?.toString() == id)
              .toList(),
        };
      }).toList();
    }

    final countryCode = widget.countryCode;
    if (countryCode == null || countryCode.isEmpty) return const [];
    final value = await supabase.rpc(
      'admin_zone_list_for_country',
      params: {'p_country_code': countryCode},
    );
    return _list(value)
        .where((row) => row['id']?.toString() == selectedZoneId)
        .toList();
  }

  Future<List<Map<String, dynamic>>> _loadCountries() async {
    final countryCode = widget.countryCode;
    if (countryCode == null || countryCode.isEmpty) return const [];
    if (_environment.isPreview) {
      return (await _environment.previewList('service_countries'))
          .where(
            (row) =>
                row['country_code']?.toString().trim().toUpperCase() ==
                countryCode.trim().toUpperCase(),
          )
          .toList();
    }
    // This form needs the full country name and its real currency.
    // admin_country_list_scoped returns only country_code/country and led
    // to misleading labels like "País · BO" and missing currency defaults.
    // Still filter to the currently authorized country scope.
    return _list(await supabase.rpc('admin_country_list'))
        .where(
          (row) =>
              row['country_code']?.toString().trim().toUpperCase() ==
              countryCode.trim().toUpperCase(),
        )
        .toList();
  }

  Future<List<Map<String, dynamic>>> _loadPartners(String zoneId) async {
    if (_environment.isPreview) {
      return (await _environment.previewList('partners'))
          .where((row) => row['zone_id']?.toString() == zoneId)
          .toList();
    }
    final value = await supabase.rpc(
      'admin_partner_list',
      params: {'p_zone_id': zoneId},
    );
    return _list(value);
  }

  Future<bool> _editPartner(
    Map<String, dynamic> zone, [
    Map<String, dynamic>? row,
  ]) async {
    final name = TextEditingController(text: row?['name']?.toString() ?? '');
    final code =
        TextEditingController(text: row?['partner_code']?.toString() ?? '');
    final commission = TextEditingController(
      text: row?['commission_percent']?.toString() ?? '0',
    );
    final contactName =
        TextEditingController(text: row?['contact_name']?.toString() ?? '');
    final contactPhone =
        TextEditingController(text: row?['contact_phone']?.toString() ?? '');
    final contactEmail =
        TextEditingController(text: row?['contact_email']?.toString() ?? '');
    final notes =
        TextEditingController(text: row?['notes']?.toString() ?? '');
    final logoUrl = TextEditingController(text: row?['logo_url']?.toString() ?? '');
    final brandColor = TextEditingController(text: row?['brand_color']?.toString() ?? '#ED6B1F');
    XFile? pickedLogo;
    var type = row?['organization_type']?.toString() ?? 'syndicate';
    var status = row?['status']?.toString() ?? 'active';

    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text(
            row == null
                ? 'Nuevo sindicato · ${zone['name'] ?? 'Zona'}'
                : 'Editar aliado · ${zone['name'] ?? 'Zona'}',
          ),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if ((_environment.isPreview && row != null))
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text(
                        'El nombre y la descripción del servicio son los mismos en Prueba y Producción.',
                        style: TextStyle(fontSize: 11, color: _muted),
                      ),
                    ),
                  TextField(
                    controller: name,
                    enabled: !(_environment.isPreview && row != null),
                    decoration: const InputDecoration(
                      labelText: 'Nombre del sindicato o aliado',
                    ),
                  ),
                  if (type == 'syndicate') ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: brandColor,
                      decoration: const InputDecoration(
                        labelText: 'Color del sindicato',
                        hintText: '#ED6B1F',
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: logoUrl,
                      decoration: const InputDecoration(
                        labelText: 'URL del logo',
                        helperText: 'Puedes pegar un enlace o elegir una imagen al guardar.',
                      ),
                    ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final image = await ImagePicker().pickImage(
                            source: ImageSource.gallery,
                            imageQuality: 85,
                          );
                          if (image != null) setLocal(() => pickedLogo = image);
                        },
                        icon: const Icon(Icons.upload_rounded),
                        label: Text(pickedLogo?.name ?? 'Elegir logo'),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: code,
                    decoration: const InputDecoration(
                      labelText: 'Código interno',
                      hintText: 'Se genera automáticamente si queda vacío',
                    ),
                  ),
                  const SizedBox(height: 10),
                  AdminDropdownField<String>(
                    initialValue: type,
                    decoration:
                        const InputDecoration(labelText: 'Tipo de organización'),
                    items: const [
                      DropdownMenuItem(
                        value: 'syndicate',
                        child: Text('Sindicato'),
                      ),
                      DropdownMenuItem(
                        value: 'allied_company',
                        child: Text('Empresa aliada'),
                      ),
                      DropdownMenuItem(
                        value: 'cooperative',
                        child: Text('Cooperativa'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) setLocal(() => type = value);
                    },
                  ),
                  const SizedBox(height: 10),
                  AdminDropdownField<String>(
                    initialValue: status,
                    decoration: const InputDecoration(labelText: 'Estado'),
                    items: const [
                      DropdownMenuItem(value: 'active', child: Text('Activo')),
                      DropdownMenuItem(
                        value: 'suspended',
                        child: Text('Suspendido'),
                      ),
                      DropdownMenuItem(
                        value: 'inactive',
                        child: Text('Inactivo'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) setLocal(() => status = value);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: commission,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Comisión para el aliado (%)',
                      helperText:
                          'Se calcula solo sobre pagos de sus conductores.',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: contactName,
                    decoration:
                        const InputDecoration(labelText: 'Responsable / presidente'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: contactPhone,
                    decoration: const InputDecoration(labelText: 'Teléfono'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: contactEmail,
                    decoration: const InputDecoration(labelText: 'Correo'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: notes,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Notas'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );

    var saved = false;
    if (save == true) {
      try {
        if (!RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(brandColor.text.trim())) {
          throw const FormatException('El color debe tener formato #RRGGBB.');
        }
        if (_environment.isPreview) {
          final key = row == null
              ? _environment.createRecordKey('partner')
              : AdminEnvironmentStore.recordKey(row);
          await _environment.previewUpsert(
            'partners',
            key,
            <String, dynamic>{
              ...?row,
              'id': row?['id'] ?? key,
              'zone_id': zone['id'],
              'partner_code': code.text.trim().isEmpty ? key : code.text.trim(),
              'name': name.text.trim(),
              'organization_type': type,
              'status': status,
              'commission_percent':
                  double.tryParse(commission.text.trim()) ?? 0,
              'contact_name': contactName.text.trim(),
              'contact_phone': contactPhone.text.trim(),
              'contact_email': contactEmail.text.trim(),
              'notes': notes.text.trim(),
              'logo_url': logoUrl.text.trim(),
              'brand_color': brandColor.text.trim().toUpperCase(),
            },
          );
        } else {
          final colorValue = brandColor.text.trim();
          if (!RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(colorValue)) {
            throw const FormatException('El color debe tener formato #RRGGBB.');
          }
          final savedId = await supabase.rpc(
            'admin_upsert_partner',
            params: {
              'p_id': row?['id'],
              'p_zone_id': zone['id'],
              'p_partner_code': code.text.trim(),
              'p_name': name.text.trim(),
              'p_organization_type': type,
              'p_status': status,
              'p_commission_percent':
                  double.tryParse(commission.text.trim()) ?? 0,
              'p_contact_name': contactName.text.trim(),
              'p_contact_phone': contactPhone.text.trim(),
              'p_contact_email': contactEmail.text.trim(),
              'p_notes': notes.text.trim(),
            },
          );
          final partnerId = row?['id'] ?? savedId;
          var resolvedLogoUrl = logoUrl.text.trim();
          if (pickedLogo != null) {
            final path = '$partnerId/logo-${DateTime.now().millisecondsSinceEpoch}.jpg';
            await supabase.storage.from('partner-logos').uploadBinary(
                  path,
                  await pickedLogo!.readAsBytes(),
                );
            resolvedLogoUrl = supabase.storage.from('partner-logos').getPublicUrl(path);
          }
          await supabase.rpc('partner_save_branding', params: {
            'p_partner_id': partnerId,
            'p_name': name.text.trim(),
            'p_logo_url': resolvedLogoUrl,
            'p_brand_color': colorValue.toUpperCase(),
          });
        }
        saved = true;
      } catch (e) {
        if (mounted) _snack(context, e);
      }
    }

    name.dispose();
    code.dispose();
    commission.dispose();
    contactName.dispose();
    contactPhone.dispose();
    contactEmail.dispose();
    notes.dispose();
    logoUrl.dispose();
    brandColor.dispose();
    return saved;
  }

  Future<List<Map<String, dynamic>>> _loadPartnerMembers(
    String partnerId,
  ) async {
    if (_environment.isPreview) {
      return (await _environment.previewList('partner_members'))
          .where((row) => row['partner_id']?.toString() == partnerId)
          .toList();
    }
    final value = await supabase.rpc(
      'admin_partner_member_list',
      params: {'p_partner_id': partnerId},
    );
    return _list(value);
  }

  Future<void> _managePartnerAccess(
    Map<String, dynamic> partner,
  ) async {
    var localRevision = 0;

    Future<void> addAccess(
      BuildContext dialogContext,
      void Function(VoidCallback) setLocal,
    ) async {
      final email = TextEditingController();
      var role = 'manager';
      final save = await showDialog<bool>(
        context: dialogContext,
        builder: (accessContext) => StatefulBuilder(
          builder: (context, setAccess) => AlertDialog(
            title: const Text('Asignar acceso al panel'),
            content: SizedBox(
              width: 500,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'La persona debe tener una cuenta Express registrada. '
                    'Usará el mismo correo y contraseña, pero verá solo el '
                    'panel de esta organización.',
                    style: TextStyle(
                      color: _muted,
                      fontSize: 11,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Correo de la cuenta Express',
                      prefixIcon: Icon(Icons.mail_outline_rounded),
                    ),
                  ),
                  const SizedBox(height: 10),
                  AdminDropdownField<String>(
                    initialValue: role,
                    decoration: const InputDecoration(labelText: 'Rol'),
                    items: const [
                      DropdownMenuItem(
                        value: 'owner',
                        child: Text('Propietario / presidente'),
                      ),
                      DropdownMenuItem(
                        value: 'manager',
                        child: Text('Administrador'),
                      ),
                      DropdownMenuItem(
                        value: 'operator',
                        child: Text('Operador'),
                      ),
                      DropdownMenuItem(
                        value: 'treasurer',
                        child: Text('Tesorería'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) setAccess(() => role = value);
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(accessContext, false),
                child: const Text('Cancelar'),
              ),
              FilledButton.icon(
                onPressed: () => Navigator.pop(accessContext, true),
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: const Text('Asignar'),
              ),
            ],
          ),
        ),
      );

      if (save == true && email.text.trim().isNotEmpty) {
        try {
          if (_environment.isPreview) {
            final key = _environment.createRecordKey('partner-member');
            await _environment.previewUpsert(
              'partner_members',
              key,
              <String, dynamic>{
                'id': key,
                'partner_id': partner['id'],
                'email': email.text.trim(),
                'full_name': email.text.trim(),
                'role': role,
                'active': true,
              },
            );
          } else {
            await supabase.rpc(
              'admin_assign_partner_member_by_email',
              params: {
                'p_partner_id': partner['id'],
                'p_email': email.text.trim(),
                'p_role': role,
                'p_active': true,
              },
            );
          }
          setLocal(() => localRevision++);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Acceso asignado. Ya puede iniciar sesión en Adminexpress.',
                ),
              ),
            );
          }
        } catch (e) {
          if (mounted) _snack(context, e);
        }
      }
      email.dispose();
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.admin_panel_settings_outlined, color: _blue),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  'Accesos · ' + (partner['name'] ?? 'Organización').toString(),
                ),
              ),
              FilledButton.icon(
                onPressed: () => addAccess(dialogContext, setLocal),
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: const Text('Asignar acceso'),
              ),
            ],
          ),
          content: SizedBox(
            width: 760,
            height: 430,
            child: FutureBuilder<List<Map<String, dynamic>>>(
              key: ValueKey(localRevision),
              future: _loadPartnerMembers(partner['id'].toString()),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const _Loading(title: 'Cargando accesos');
                }
                if (snapshot.hasError) {
                  return _Error(
                    error: snapshot.error,
                    onRetry: () => setLocal(() => localRevision++),
                  );
                }
                final rows =
                    snapshot.data ?? const <Map<String, dynamic>>[];
                if (rows.isEmpty) {
                  return const _Empty(
                    text:
                        'Esta organización todavía no tiene usuarios con acceso al panel.',
                  );
                }

                return ListView.separated(
                  itemCount: rows.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 7),
                  itemBuilder: (context, index) {
                    final row = rows[index];
                    final active = row['active'] == true;
                    final roleLabel = switch (row['role']?.toString()) {
                      'owner' => 'Propietario / presidente',
                      'manager' => 'Administrador',
                      'operator' => 'Operador',
                      'treasurer' => 'Tesorería',
                      _ => row['role']?.toString() ?? 'Usuario',
                    };
                    return Card(
                      elevation: 0,
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: const Color(0xFFEAF2FF),
                          child: Icon(
                            active
                                ? Icons.verified_user_outlined
                                : Icons.person_off_outlined,
                            color: _blue,
                          ),
                        ),
                        title: Text(
                          (row['full_name']?.toString().trim().isNotEmpty ==
                                      true
                                  ? row['full_name']
                                  : row['email'])
                              .toString(),
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        subtitle: Text(
                          (row['email'] ?? '—').toString() +
                              ' · ' +
                              roleLabel,
                        ),
                        trailing: Switch.adaptive(
                          value: active,
                          onChanged: (value) async {
                            try {
                              if (_environment.isPreview) {
                                await _environment.previewUpsert(
                                  'partner_members',
                                  AdminEnvironmentStore.recordKey(row),
                                  <String, dynamic>{
                                    ...row,
                                    'active': value,
                                  },
                                );
                              } else {
                                await supabase.rpc(
                                  'admin_set_partner_member_active',
                                  params: {
                                    'p_partner_id': partner['id'],
                                    'p_user_id': row['user_id'],
                                    'p_active': value,
                                  },
                                );
                              }
                              setLocal(() => localRevision++);
                            } catch (e) {
                              if (context.mounted) _snack(context, e);
                            }
                          },
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showPartnerDashboard(Map<String, dynamic> partner) async {
    var localRevision = 0;
    final now = DateTime.now();
    var range = DateTimeRange(
      start: DateTime(now.year, now.month, 1),
      end: DateTime(now.year, now.month, now.day),
    );

    Future<Map<String, dynamic>> load() async {
      final endExclusive = DateTime(
        range.end.year,
        range.end.month,
        range.end.day,
      ).add(const Duration(days: 1));
      if (_environment.isPreview) {
        final partnerId = partner['id']?.toString();
        final payments = (await _environment.previewList('partner_payments'))
            .where((row) =>
                row['partner_id']?.toString() == partnerId &&
                row['status']?.toString() == 'approved')
            .toList();
        final settlements =
            (await _environment.previewList('partner_settlements'))
                .where((row) => row['partner_id']?.toString() == partnerId)
                .toList();
        num sum(String key, Iterable<Map<String, dynamic>> rows) =>
            rows.fold<num>(
              0,
              (total, row) => total + ((row[key] as num?) ?? 0),
            );
        final paid = settlements.where((row) => row['status'] == 'paid');
        final pending = settlements.where((row) => row['status'] != 'paid');
        return <String, dynamic>{
          'partner': partner,
          'metrics': <String, dynamic>{
            'drivers_total': 0,
            'drivers_online': 0,
            'payments_count': payments.length,
            'gross_amount': sum('amount', payments),
            'commission_generated':
                sum('partner_commission_amount', payments),
            'commission_pending': sum('commission_amount', pending),
            'commission_paid': sum('commission_amount', paid),
          },
          'payments': payments,
          'settlements': settlements,
        };
      }
      final value = await supabase.rpc(
        'admin_partner_dashboard',
        params: {
          'p_partner_id': partner['id'],
          'p_from': range.start.toUtc().toIso8601String(),
          'p_to': endExclusive.toUtc().toIso8601String(),
        },
      );
      return _map(value);
    }

    Future<void> createSettlement(StateSetter setLocal) async {
      try {
        final endExclusive = DateTime(
          range.end.year,
          range.end.month,
          range.end.day,
          23,
          59,
          59,
        );
        if (_environment.isPreview) {
          final key = _environment.createRecordKey('settlement');
          await _environment.previewUpsert(
            'partner_settlements',
            key,
            <String, dynamic>{
              'id': key,
              'partner_id': partner['id'],
              'period_start': range.start.toUtc().toIso8601String(),
              'period_end': endExclusive.toUtc().toIso8601String(),
              'gross_amount': 0,
              'commission_amount': 0,
              'status': 'pending',
              'notes': 'Liquidación creada desde Adminexpress (Prueba)',
              'created_at': DateTime.now().toUtc().toIso8601String(),
            },
          );
        } else {
          await supabase.rpc(
            'admin_create_partner_settlement',
            params: {
              'p_partner_id': partner['id'],
              'p_period_start': range.start.toUtc().toIso8601String(),
              'p_period_end': endExclusive.toUtc().toIso8601String(),
              'p_notes': 'Liquidación creada desde Adminexpress',
            },
          );
        }
        setLocal(() => localRevision++);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Liquidación creada.')),
          );
        }
      } catch (e) {
        if (mounted) _snack(context, e);
      }
    }

    Future<void> markPaid(
      Map<String, dynamic> settlement,
      StateSetter setLocal,
    ) async {
      final reference = TextEditingController();
      final notes = TextEditingController();
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Marcar liquidación como pagada'),
          content: SizedBox(
            width: 460,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: reference,
                  decoration: const InputDecoration(
                    labelText: 'Referencia / comprobante',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notes,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Nota opcional',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Confirmar pago'),
            ),
          ],
        ),
      );
      if (confirmed != true) {
        reference.dispose();
        notes.dispose();
        return;
      }
      try {
        if (_environment.isPreview) {
          await _environment.previewUpsert(
            'partner_settlements',
            AdminEnvironmentStore.recordKey(settlement),
            <String, dynamic>{
              ...settlement,
              'status': 'paid',
              'reference': reference.text.trim(),
              'notes': notes.text.trim(),
              'paid_at': DateTime.now().toUtc().toIso8601String(),
            },
          );
        } else {
          await supabase.rpc(
            'admin_mark_partner_settlement_paid',
            params: {
              'p_settlement_id': settlement['id'],
              'p_reference': reference.text.trim(),
              'p_notes': notes.text.trim(),
            },
          );
        }
        setLocal(() => localRevision++);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Liquidación marcada como pagada.')),
          );
        }
      } catch (e) {
        if (mounted) _snack(context, e);
      } finally {
        reference.dispose();
        notes.dispose();
      }
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.dashboard_customize_outlined, color: _blue),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Dashboard · ' + (partner['name'] ?? 'Aliado').toString(),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDateRangePicker(
                    context: context,
                    firstDate: DateTime(now.year - 3),
                    lastDate: DateTime(now.year + 1, 12, 31),
                    initialDateRange: range,
                  );
                  if (picked != null) {
                    setLocal(() {
                      range = picked;
                      localRevision++;
                    });
                  }
                },
                icon: const Icon(Icons.date_range_outlined, size: 17),
                label: const Text('Período'),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: () => createSettlement(setLocal),
                icon: const Icon(Icons.receipt_long_outlined, size: 17),
                label: const Text('Crear liquidación'),
              ),
            ],
          ),
          content: SizedBox(
            width: 1020,
            height: 650,
            child: FutureBuilder<Map<String, dynamic>>(
              key: ValueKey(localRevision),
              future: load(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const _Loading(title: 'Cargando dashboard del aliado');
                }
                if (snapshot.hasError) {
                  return _Error(
                    error: snapshot.error,
                    onRetry: () => setLocal(() => localRevision++),
                  );
                }
                final data = snapshot.data ?? const <String, dynamic>{};
                final info = _map(data['partner']);
                final metrics = _map(data['metrics']);
                final payments = _list(data['payments']);
                final settlements = _list(data['settlements']);
                final currency =
                    (info['currency_code'] ?? '').toString();

                Widget metric(String label, Object? value) {
                  return Container(
                    width: 180,
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      border: Border.all(color: const Color(0xFFE7ECF3)),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          value?.toString() ?? '0',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          label,
                          style: const TextStyle(
                            color: _muted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return ListView(
                  children: [
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        metric('Conductores', metrics['drivers_total']),
                        metric('Conductores online', metrics['drivers_online']),
                        metric('Pagos aprobados', metrics['payments_count']),
                        metric(
                          'Facturación ' + currency,
                          metrics['gross_amount'],
                        ),
                        metric(
                          'Comisión generada ' + currency,
                          metrics['commission_generated'],
                        ),
                        metric(
                          'Comisión pendiente ' + currency,
                          metrics['commission_pending'],
                        ),
                        metric(
                          'Comisión liquidada ' + currency,
                          metrics['commission_paid'],
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Liquidaciones',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (settlements.isEmpty)
                      const _Empty(text: 'Todavía no hay liquidaciones.')
                    else
                      for (final settlement in settlements)
                        Card(
                          elevation: 0,
                          child: ListTile(
                            leading: const Icon(
                              Icons.account_balance_outlined,
                              color: _blue,
                            ),
                            title: Text(
                              currency +
                                  ' ' +
                                  (settlement['commission_amount'] ?? 0)
                                      .toString(),
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            subtitle: Text(
                              'Bruto: ' +
                                  currency +
                                  ' ' +
                                  (settlement['gross_amount'] ?? 0).toString() +
                                  ' · ' +
                                  _formatDate(settlement['created_at']),
                            ),
                            trailing: settlement['status'] == 'paid'
                                ? _MiniStatus(
                                    text: 'Pagada',
                                    positive: true,
                                  )
                                : FilledButton(
                                    onPressed: () =>
                                        markPaid(settlement, setLocal),
                                    child: const Text('Marcar pagada'),
                                  ),
                          ),
                        ),
                    const SizedBox(height: 18),
                    const Text(
                      'Pagos de conductores',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (payments.isEmpty)
                      const _Empty(text: 'No hay pagos en este período.')
                    else
                      for (final payment in payments.take(30))
                        ListTile(
                          dense: true,
                          leading: const Icon(
                            Icons.receipt_long_rounded,
                            color: _blue,
                          ),
                          title: Text(
                            (payment['driver_name'] ?? 'Conductor').toString(),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          subtitle: Text(
                            (payment['provider'] ?? '—').toString() +
                                ' · ' +
                                _formatDate(
                                  payment['paid_at'] ?? payment['created_at'],
                                ),
                          ),
                          trailing: Text(
                            (payment['currency_code'] ?? currency).toString() +
                                ' ' +
                                (payment['amount'] ?? 0).toString() +
                                '\nComisión ' +
                                (payment['partner_commission_amount'] ?? 0)
                                    .toString(),
                            textAlign: TextAlign.right,
                          ),
                        ),
                  ],
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showPartners(Map<String, dynamic> zone) async {
    var localRevision = 0;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.groups_2_outlined, color: _blue),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Aliados y sindicatos · ${zone['name'] ?? 'Zona'}',
                ),
              ),
              FilledButton.icon(
                onPressed: () async {
                  final saved = await _editPartner(zone);
                  if (saved) setLocal(() => localRevision++);
                },
                icon: const Icon(Icons.add_rounded),
                label: const Text('Nuevo'),
              ),
            ],
          ),
          content: SizedBox(
            width: 920,
            height: 560,
            child: FutureBuilder<List<Map<String, dynamic>>>(
              key: ValueKey(localRevision),
              future: _loadPartners(zone['id'].toString()),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const _Loading(title: 'Cargando aliados');
                }
                if (snapshot.hasError) {
                  return _Error(
                    error: snapshot.error,
                    onRetry: () => setLocal(() => localRevision++),
                  );
                }
                final rows =
                    snapshot.data ?? const <Map<String, dynamic>>[];
                if (rows.isEmpty) {
                  return const _Empty(
                    text:
                        'Esta zona todavía no tiene sindicatos o empresas aliadas.',
                  );
                }
                return ListView.separated(
                  itemCount: rows.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final row = rows[index];
                    final active = row['status']?.toString() == 'active';
                    final generated =
                        row['commission_generated']?.toString() ?? '0';
                    final paid = row['commission_paid']?.toString() ?? '0';
                    final payments =
                        row['payments_approved']?.toString() ?? '0';
                    return Card(
                      elevation: 0,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              backgroundColor:
                                  _partnerBrandColorValue(row['brand_color']),
                              backgroundImage:
                                  (row['logo_url']?.toString().isNotEmpty ?? false)
                                      ? NetworkImage(row['logo_url'].toString())
                                      : null,
                              child: (row['logo_url']?.toString().isNotEmpty ?? false)
                                  ? null
                                  : Icon(
                                      row['organization_type'] == 'syndicate'
                                          ? Icons.groups_2_rounded
                                          : Icons.business_outlined,
                                      color: _blue,
                                    ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    row['name']?.toString() ?? 'Aliado',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Comisión: ${row['commission_percent'] ?? 0}% · '
                                    'Conductores activos: ${row['drivers_active'] ?? 0}',
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'Pagos de conductores: $payments · '
                                    'Comisión generada: $generated · '
                                    'Liquidada: $paid',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: _muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            _MiniStatus(
                              text: active ? 'Activo' : 'No activo',
                              positive: active,
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              tooltip: _environment.isPreview
                                  ? 'El panel real está separado de Preview'
                                  : 'Abrir panel del sindicato',
                              onPressed: _environment.isPreview
                                  ? null
                                  : () => showDialog<void>(
                                context: context,
                                builder: (panelContext) => Dialog.fullscreen(
                                  child: PartnerExpressPanel(
                                    initialPartnerId: row['id']?.toString(),
                                    onExit: () => Navigator.pop(panelContext),
                                  ),
                                ),
                              ),
                              icon: const Icon(Icons.open_in_full_rounded, size: 19),
                            ),
                            IconButton(
                              tooltip: 'Panel financiero',
                              onPressed: () => _showPartnerDashboard(row),
                              icon: const Icon(
                                Icons.dashboard_customize_outlined,
                                size: 19,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Usuarios del panel',
                              onPressed: () => _managePartnerAccess(row),
                              icon: const Icon(
                                Icons.admin_panel_settings_outlined,
                                size: 19,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Editar aliado',
                              onPressed: () async {
                                final saved = await _editPartner(zone, row);
                                if (saved) {
                                  setLocal(() => localRevision++);
                                }
                              },
                              icon: const Icon(Icons.edit_outlined, size: 18),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _edit([Map<String, dynamic>? row]) async {
    var countries = await _loadCountries();
    if (!mounted) return;
    if (countries.isEmpty) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => AdminCountryCoveragePage(channel: widget.channel),
        ),
      );
      if (!mounted) return;
      countries = await _loadCountries();
      if (!mounted) return;
      if (countries.isEmpty) {
        _snack(context, 'Primero crea un país antes de crear una ciudad.');
        return;
      }
    }

    // Read the actual persisted mode and polygon before editing other fields.
    var coverageMode = row?['coverage_mode'] == 'polygon' ? 'polygon' : 'radius';
    var polygonPoints = <LatLng>[];
    if (_environment.isPreview && row?['polygon'] is List) {
      final rawPoints = row!['polygon'] as List;
      polygonPoints = rawPoints.whereType<Map>().map((point) {
        final y = double.tryParse(point['lat']?.toString() ?? '');
        final x = double.tryParse(point['lng']?.toString() ?? '');
        return y == null || x == null ? null : LatLng(y, x);
      }).whereType<LatLng>().toList();
    }
    if (row?['id'] != null && !_environment.isPreview) {
      try {
        final raw = await supabase.rpc('admin_zone_coverage_get', params: {
          'p_zone_id': row!['id'],
          'p_channel': widget.channel,
        });
        if (!mounted) return;
        if (raw is Map) {
          final data = Map<String, dynamic>.from(raw);
          coverageMode = data['coverage_mode'] == 'polygon' ? 'polygon' : 'radius';
          final rawPoints = data['polygon'];
          if (rawPoints is List) {
            polygonPoints = rawPoints.whereType<Map>().map((point) {
              final y = double.tryParse(point['lat']?.toString() ?? '');
              final x = double.tryParse(point['lng']?.toString() ?? '');
              return y == null || x == null ? null : LatLng(y, x);
            }).whereType<LatLng>().toList();
          }
        }
      } catch (error) {
        if (mounted) _snack(context, 'No se pudo cargar la cobertura: ${friendlyError(error)}');
        return;
      }
    }

    final name = TextEditingController(text: row?['name']?.toString() ?? '');
    final city =
        TextEditingController(text: row?['city']?.toString() ?? '');
    final regionDepartment = TextEditingController(
      text: row?['region_department']?.toString() ?? '',
    );
    final zoneKey =
        TextEditingController(text: row?['zone_key']?.toString() ?? '');
    final currency = TextEditingController(
      text: row?['currency_code']?.toString() ?? '',
    );
    final lat = TextEditingController(
      text: row?['center_latitude']?.toString() ?? '',
    );
    final lng = TextEditingController(
      text: row?['center_longitude']?.toString() ?? '',
    );
    final radius = TextEditingController(
      text: row?['radius_km']?.toString() ?? '25',
    );
    final landingTitle = TextEditingController(
      text: row?['passenger_landing_title']?.toString() ??
          '¿Qué necesitas hoy?',
    );
    final landingSubtitle = TextEditingController(
      text: row?['passenger_landing_subtitle']?.toString() ??
          'Elige un servicio de Express',
    );
    // One source of truth: the checked modules and their actual passenger
    // availability. The old landing mode/order/default controls are retired.
    // La portada de pasajeros se guarda por entorno: Prueba tiene su propia lista.
    List<String> landingOrderFor(String channel) {
      final raw = channel == 'preview'
          ? (row?['passenger_landing_order_preview'] ??
              row?['passenger_landing_order'])
          : row?['passenger_landing_order'];
      return raw is List
          ? raw.map((item) => item.toString()).toList()
          : <String>['ride', 'delivery', 'market'];
    }
    final currentZoneId = row?['id']?.toString() ?? '';
    var zoneServiceRows = <Map<String, dynamic>>[];
    var marketSettings = <String, dynamic>{};
    var marketHasVisibleMerchants = false;
    var marketChannelEnabled = false;
    // Estado de Restaurante y Supermercado en esta zona, del entorno elegido.
    var marketModulesAvailable = false;
    var marketModuleStates = <String, String>{
      'restaurants': 'active',
      'markets': 'active',
    };
    var marketModuleInitial = <String, String>{...marketModuleStates};
    // Orden de los botones de servicio de la barra inferior del pasajero.
    var barOrderAvailable = false;
    var barOrder = <String>[...serviceBarDefaultOrder];
    var barOrderSaving = false;
    // Los servicios de la zona se configuran por entorno (Prueba / Producción):
    // la misma zona, con filas independientes en cada uno.
    var servicesChannel =
        widget.servicesChannel == 'preview' ? 'preview' : 'production';
    try {
      final productionAllowed = await supabase.rpc(
        'admin_environment_allowed',
        params: {'p_channel': 'production'},
      );
      if (productionAllowed != true) servicesChannel = 'preview';
    } catch (_) {}

    Future<void> loadServices(String channel) async {
      if (currentZoneId.isEmpty) return;
      // Se carga todo en variables locales y se asigna al final: si algo falla
      // a medias, el editor conserva intactos los datos del entorno anterior.
      final nextRows = _list(await supabase.rpc(
        'admin_zone_service_list_env_v1',
        params: {'p_zone_id': currentZoneId, 'p_channel': channel},
      ));
      final marketData = await supabase.rpc(
        'admin_marketplace_state_scoped',
        params: {
          'p_country_code': row?['country_code']?.toString() ?? '',
          'p_zone_id': currentZoneId,
        },
      );
      var nextSettings = <String, dynamic>{};
      var nextHasMerchants = false;
      var nextChannelEnabled = false;
      if (marketData is Map) {
        final state = Map<String, dynamic>.from(marketData);
        if (state['settings'] is Map) {
          nextSettings = Map<String, dynamic>.from(state['settings'] as Map);
        }
        final merchants = state['merchants'];
        // Cada entorno tiene su propia visibilidad del comercio.
        nextHasMerchants = merchants is List &&
            merchants.whereType<Map>().any((merchant) =>
                merchant['active'] == true &&
                merchant['${channel == 'preview' ? 'preview' : 'production'}_visible'] == true);
        nextChannelEnabled = nextSettings[channel == 'preview'
            ? 'preview_enabled' : 'production_enabled'] == true;
      }
      try {
        final raw = await supabase.rpc('admin_zone_market_modules_v1',
            params: {'p_zone_id': currentZoneId, 'p_channel': channel});
        final next = <String, String>{
          'restaurants': 'active',
          'markets': 'active',
        };
        if (raw is List) {
          for (final item in raw.whereType<Map>()) {
            final key = item['module_key']?.toString();
            final state = item['state']?.toString();
            if (key != null && next.containsKey(key) &&
                (state == 'active' || state == 'coming_soon' || state == 'hidden')) {
              next[key] = state!;
            }
          }
        }
        marketModuleStates = next;
        marketModuleInitial = <String, String>{...next};
        marketModulesAvailable = true;
      } catch (_) {
        // La función aún no existe en la base: el bloque queda deshabilitado.
        marketModulesAvailable = false;
      }
      try {
        final rawOrder = await supabase.rpc('admin_zone_service_bar_order_v1',
            params: {'p_zone_id': currentZoneId, 'p_channel': channel});
        barOrder = normalizeServiceBarOrder(rawOrder);
        barOrderAvailable = true;
      } catch (_) {
        barOrderAvailable = false;
      }
      zoneServiceRows = nextRows;
      marketSettings = nextSettings;
      marketHasVisibleMerchants = nextHasMerchants;
      marketChannelEnabled = nextChannelEnabled;
    }

    if (currentZoneId.isNotEmpty) {
      try {
        await loadServices(servicesChannel);
      } catch (error) {
        if (mounted) {
          _snack(context, 'No fue posible consultar los servicios: ${friendlyError(error)}');
        }
        return;
      }
    }
    // Estado de cada servicio de la barra en esta zona; null si no se conoce.
    String? barServiceState(String key) {
      if (key == 'restaurants' || key == 'markets') {
        if (!marketModulesAvailable) return null;
        switch (marketModuleStates[key]) {
          case 'active': return 'Activo';
          case 'coming_soon': return 'Muy pronto';
          default: return 'Apagado';
        }
      }
      final keys = key == 'ride' ? zonePassengerRideServiceKeys : zonePassengerParcelServiceKeys;
      final on = zoneServiceRows.any((service) =>
          keys.contains(service['service_key']?.toString()) &&
          zonePassengerServiceActive(service));
      return on ? 'Activo' : 'Apagado';
    }
    List<String> barVisibleKeys() => serviceBarVisibleKeys(barOrder, {
          for (final key in serviceBarDefaultOrder)
            if (barServiceState(key) == 'Activo') key,
        });
    var showRides = row == null;
    var showParcels = false;
    var showMarket = false;
    void recomputeShowFlags() {
      final landingOrder = landingOrderFor(servicesChannel);
      final effectiveRides = zoneServiceRows.any((service) =>
          zonePassengerRideServiceKeys.contains(
            service['service_key']?.toString(),
          ) && zonePassengerServiceActive(service));
      final effectiveParcel = zoneServiceRows.any((service) =>
          service['service_key'] == 'parcel' &&
          zonePassengerServiceActive(service));
      final effectiveDelivery = zoneServiceRows.any((service) =>
          service['service_key'] == 'delivery' &&
          zonePassengerServiceActive(service));
      // Lo guardado en la zona es una lista de visibilidad, no prueba de que el
      // servicio opere: nunca mostrar una casilla marcada por herencia.
      showRides = row == null ||
          (landingOrder.contains('ride') && effectiveRides);
      showParcels = row != null &&
          landingOrder.contains('delivery') &&
          (effectiveParcel || effectiveDelivery);
      showMarket = row != null &&
          landingOrder.contains('market') &&
          marketChannelEnabled && marketHasVisibleMerchants;
    }
    recomputeShowFlags();
    var active = row?['active'] != false;
    var driverRegistrationEnabled =
        row?['driver_registration_enabled'] != false;
    var selectedCountryCode = row?['country_code']?.toString().toUpperCase();
    if (selectedCountryCode == null ||
        !countries.any(
          (countryRow) =>
              countryRow['country_code']?.toString().toUpperCase() ==
              selectedCountryCode,
        )) {
      final activeCountries =
          countries.where((countryRow) => countryRow['active'] == true);
      final selected = activeCountries.isNotEmpty
          ? activeCountries.first
          : countries.first;
      selectedCountryCode =
          selected['country_code']?.toString().toUpperCase();
    }

    Map<String, dynamic>? selectedCountry() {
      for (final countryRow in countries) {
        if (countryRow['country_code']?.toString().toUpperCase() ==
            selectedCountryCode) {
          return countryRow;
        }
      }
      return null;
    }

    if (currency.text.trim().isEmpty) {
      currency.text =
          selectedCountry()?['currency_code']?.toString().toUpperCase() ?? '';
    }

    if (!mounted) return;
    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text(row == null ? 'Nueva zona' : 'Editar zona'),
          content: SizedBox(
            width: 500,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF2FF),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.hub_outlined, color: _blue),
                        SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            'Cada zona puede tener servicios, tarifas, suscripciones y varios métodos de pago propios. Las credenciales sensibles se administran de forma segura por integración.',
                            style: TextStyle(fontSize: 11, height: 1.35),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: name,
                    decoration: const InputDecoration(labelText: 'Nombre'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: zoneKey,
                    enabled: row == null,
                    decoration: const InputDecoration(
                      labelText: 'Clave de zona',
                      hintText: 'Ej. trinidad, iquique, santa_cruz',
                      helperText:
                          'Se genera desde la ciudad si la dejas vacía. No cambia después de crearla.',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: city,
                    decoration: const InputDecoration(labelText: 'Ciudad'),
                  ),
                  const SizedBox(height: 10),
                  AdminDropdownField<String>(
                    initialValue: selectedCountryCode,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'País',
                      prefixIcon: Icon(Icons.public_rounded),
                    ),
                    items: countries
                        .map(
                          (countryRow) => DropdownMenuItem<String>(
                            value: countryRow['country_code']
                                ?.toString()
                                .toUpperCase(),
                            child: Text(
                              (countryRow['name'] ?? 'País').toString() +
                                  ' · ' +
                                  (countryRow['country_code'] ?? '').toString(),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value == null) return;
                      setLocal(() {
                        selectedCountryCode = value;
                        final selected = selectedCountry();
                        final suggestedCurrency =
                            selected?['currency_code']?.toString();
                        if (suggestedCurrency != null &&
                            suggestedCurrency.isNotEmpty) {
                          currency.text = suggestedCurrency.toUpperCase();
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => AdminCountryCoveragePage(
                              channel: widget.channel,
                            ),
                          ),
                        );
                        final refreshed = await _loadCountries();
                        if (!context.mounted || refreshed.isEmpty) return;
                        setLocal(() {
                          countries = refreshed;
                          final stillExists = countries.any(
                            (countryRow) =>
                                countryRow['country_code']
                                    ?.toString()
                                    .toUpperCase() ==
                                selectedCountryCode,
                          );
                          if (!stillExists) {
                            selectedCountryCode = countries.first['country_code']
                                ?.toString()
                                .toUpperCase();
                            currency.text = countries.first['currency_code']
                                    ?.toString()
                                    .toUpperCase() ??
                                currency.text;
                          }
                        });
                      },
                      icon: const Icon(Icons.settings_outlined, size: 17),
                      label: const Text('Administrar países'),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: regionDepartment,
                    decoration: const InputDecoration(
                      labelText: 'Región / departamento',
                      hintText: 'Ej. Tarapacá / Beni',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: currency,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Moneda',
                      hintText: 'BOB / CLP',
                    ),
                  ),
                  const SizedBox(height: 14),
                  AdminZoneCoverageEditor(
                    mode: coverageMode,
                    latitude: lat,
                    longitude: lng,
                    radiusKm: radius,
                    polygonPoints: polygonPoints,
                    onModeChanged: (mode) => setLocal(() => coverageMode = mode),
                    onPositionChanged: () => setLocal(() {}),
                    onPolygonChanged: (points) => setLocal(() {
                      polygonPoints = points;
                    }),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(children: [
                          Icon(Icons.dashboard_customize_outlined, color: _blue),
                          SizedBox(width: 8),
                          Expanded(child: Text(
                            'Servicios para pasajeros',
                            style: TextStyle(fontWeight: FontWeight.w900),
                          )),
                        ]),
                        const SizedBox(height: 6),
                        const Text(
                          'Elige qué servicios ofreces en esta zona. '
                          'Se sincronizan con su disponibilidad real al guardar.',
                          style: TextStyle(
                            color: _muted, fontSize: 11, height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          servicesChannel == 'preview'
                              ? 'Estás configurando los servicios de Prueba. Producción no cambia. '
                                  'Cámbialo arriba en «Mostrar datos».'
                              : 'Estás configurando los servicios de Producción. Prueba no cambia. '
                                  'Cámbialo arriba en «Mostrar datos».',
                          style: const TextStyle(
                            color: _blue, fontSize: 11, height: 1.4,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Material(type: MaterialType.transparency, child: CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: showRides,
                          title: const Text('Viajes · Taxi / mototaxi'),
                          subtitle: const Text('Traslados de pasajeros'),
                          onChanged: (value) =>
                              setLocal(() => showRides = value == true),
                        )),
                        Material(type: MaterialType.transparency, child: CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: showParcels,
                          title: const Text('Envíos · Paquetería'),
                          subtitle: const Text('Paquetes y documentos'),
                          onChanged: (value) =>
                              setLocal(() => showParcels = value == true),
                        )),
                        Material(type: MaterialType.transparency, child: CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: showMarket,
                          title: const Text('Express Market · Delivery'),
                          subtitle: Text(
                            marketHasVisibleMerchants
                                ? marketChannelEnabled
                                    ? 'Restaurantes, tiendas y productos'
                                    : 'Se habilitará Market para este entorno al guardar'
                                : 'Sin comercios disponibles en esta zona',
                          ),
                          onChanged: marketHasVisibleMerchants
                              ? (value) =>
                                  setLocal(() => showMarket = value == true)
                              : null,
                        )),
                        const SizedBox(height: 6),
                        Text(
                          marketModulesAvailable
                              ? 'Estado de Restaurante y Supermercado en esta zona (${servicesChannel == 'preview' ? 'Prueba' : 'Producción'}).'
                              : 'Estado de Restaurante y Supermercado no disponible todavía: la base de datos aún no tiene esta función.',
                          style: const TextStyle(
                            color: _muted, fontSize: 11, height: 1.4,
                          ),
                        ),
                        for (final module in const <(String, String)>[
                          ('restaurants', 'Restaurante'),
                          ('markets', 'Supermercado'),
                        ])
                          Row(children: [
                            Expanded(child: Text(module.$2,
                                style: const TextStyle(fontWeight: FontWeight.w700))),
                            DropdownButton<String>(
                              value: marketModuleStates[module.$1],
                              items: const [
                                DropdownMenuItem(value: 'active', child: Text('Activo')),
                                DropdownMenuItem(value: 'coming_soon', child: Text('Muy pronto')),
                                DropdownMenuItem(value: 'hidden', child: Text('Oculto')),
                              ],
                              onChanged: marketModulesAvailable
                                  ? (value) => setLocal(() {
                                        if (value != null) {
                                          marketModuleStates[module.$1] = value;
                                        }
                                      })
                                  : null,
                            ),
                          ]),
                        const Divider(height: 22),
                        // Barra de la app: orden de los botones de servicio.
                        const Text('Barra de la app',
                            style: TextStyle(fontWeight: FontWeight.w900)),
                        const SizedBox(height: 4),
                        if (!barOrderAvailable || currentZoneId.isEmpty)
                          const Text(
                            'El orden de la barra no está disponible todavía: la base de datos aún no tiene esta función.',
                            style: TextStyle(color: _muted, fontSize: 11, height: 1.4),
                          )
                        else ...[
                          const Text(
                            'En la app solo se ven los servicios activos en la zona, en este orden. '
                            'Si la zona tiene un solo servicio activo, la app muestra Inicio, Historial, Billetera y Perfil.',
                            style: TextStyle(color: _muted, fontSize: 11, height: 1.4),
                          ),
                          const SizedBox(height: 4),
                          for (var i = 0; i < barOrder.length; i++)
                            Builder(builder: (_) {
                              final key = barOrder[i];
                              final label = serviceBarLabels[key] ?? key;
                              final state = barServiceState(key);
                              return Row(children: [
                                SizedBox(width: 24, child: Text('${i + 1}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w900, color: _muted))),
                                Expanded(child: Text(label,
                                    style: const TextStyle(fontWeight: FontWeight.w700))),
                                if (state != null)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: Text(state,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: state == 'Activo' ? _blue : _muted,
                                        )),
                                  ),
                                IconButton(
                                  tooltip: 'Subir $label',
                                  constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                                  icon: const Icon(Icons.arrow_upward_rounded),
                                  onPressed: i == 0 || barOrderSaving
                                      ? null
                                      : () => setLocal(() =>
                                          barOrder = moveServiceBarItem(barOrder, i, -1)),
                                ),
                                IconButton(
                                  tooltip: 'Bajar $label',
                                  constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                                  icon: const Icon(Icons.arrow_downward_rounded),
                                  onPressed: i == barOrder.length - 1 || barOrderSaving
                                      ? null
                                      : () => setLocal(() =>
                                          barOrder = moveServiceBarItem(barOrder, i, 1)),
                                ),
                              ]);
                            }),
                          const SizedBox(height: 4),
                          Text(
                            'Vista previa: ${serviceBarPreviewText([
                              for (final key in barVisibleKeys()) serviceBarLabels[key] ?? key,
                            ])}',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 6),
                          Wrap(spacing: 8, runSpacing: 4, children: [
                            FilledButton(
                              onPressed: barOrderSaving
                                  ? null
                                  : () async {
                                      setLocal(() => barOrderSaving = true);
                                      try {
                                        final res = await supabase.rpc(
                                          'admin_set_zone_service_bar_order_v1',
                                          params: {
                                            'p_zone_id': currentZoneId,
                                            'p_channel': servicesChannel,
                                            'p_order': barOrder,
                                          },
                                        );
                                        if (res is Map && res['order'] != null) {
                                          barOrder = normalizeServiceBarOrder(res['order']);
                                        }
                                        if (mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            const SnackBar(content: Text('Orden de la barra guardado.')),
                                          );
                                        }
                                      } catch (e) {
                                        if (mounted) _snack(context, e);
                                      } finally {
                                        setLocal(() => barOrderSaving = false);
                                      }
                                    },
                              child: const Text('Guardar orden'),
                            ),
                            TextButton(
                              onPressed: barOrderSaving
                                  ? null
                                  : () => setLocal(() =>
                                      barOrder = [...serviceBarDefaultOrder]),
                              child: const Text('Volver al orden normal'),
                            ),
                          ]),
                        ],
                        const Divider(height: 22),
                        Row(children: [
                          const Icon(Icons.auto_awesome_rounded,
                              color: _blue, size: 20),
                          const SizedBox(width: 9),
                          Expanded(child: Text(
                            zonePassengerStartHint(<String>[
                              if (showRides) 'ride',
                              if (showParcels) 'delivery',
                              if (showMarket) 'market',
                            ]),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 12,
                            ),
                          )),
                        ]),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: active,
                    onChanged: (value) => setLocal(() => active = value),
                    title: const Text('Zona activa'),
                    subtitle: const Text(
                      'La app puede detectarla automáticamente por GPS.',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: driverRegistrationEnabled,
                    onChanged: active
                        ? (value) => setLocal(
                              () => driverRegistrationEnabled = value,
                            )
                        : null,
                    title: const Text('Registro de conductores en esta zona'),
                    subtitle: const Text(
                      'Si está apagado, un conductor ubicado aquí verá que Express todavía no está disponible para registrarse.',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Guardar zona y cobertura'),
            ),
          ],
        ),
      ),
    );

    if (!mounted) return;
    if (save == true) {
      if (!showRides && !showParcels && !showMarket) {
        if (mounted) _snack(context, 'Selecciona al menos un servicio.');
        return;
      }
      if (coverageMode == 'polygon' && polygonPoints.length < 3) {
        _snack(context, 'Dibuja tres o más puntos para el polígono.');
        return;
      }
      if (coverageMode == 'radius' &&
          (_num(lat.text) == null || _num(lng.text) == null ||
           (_num(radius.text) ?? 0) <= 0)) {
        _snack(context, 'Selecciona un centro y un radio válido.');
        return;
      }
      try {
        Object? savedZoneId;
        final zoneRecordKey = row == null
            ? _environment.createRecordKey('zone')
            : AdminEnvironmentStore.recordKey(row);
        if (_environment.isPreview) {
          savedZoneId = row?['id'] ?? zoneRecordKey;
        } else {
          savedZoneId = await supabase.rpc(
            'admin_zone_coverage_save',
            params: {
              'p_channel': widget.channel,
              'p_coverage_mode': coverageMode,
              'p_polygon': coverageMode == 'polygon'
                  ? polygonPoints.map((point) => <String, double>{
                      'lat': point.latitude, 'lng': point.longitude,
                    }).toList()
                  : null,
              'p_id': row?['id'],
              'p_name': name.text.trim(),
              'p_city': city.text.trim(),
              'p_region_department': regionDepartment.text.trim(),
              'p_country_code': selectedCountryCode,
              'p_active': active,
              'p_driver_registration_enabled':
                  driverRegistrationEnabled,
              'p_center_latitude': _num(lat.text),
              'p_center_longitude': _num(lng.text),
              'p_radius_km': _num(radius.text) ?? 25,
              'p_zone_key':
                  row?['zone_key']?.toString() ?? zoneKey.text.trim(),
              'p_currency_code': currency.text.trim().toUpperCase(),
            },
          );
        }
        final landingModules = <String>[
          if (showRides) 'ride',
          if (showParcels) 'delivery',
          if (showMarket) 'market',
        ];
        final landingDefault = landingModules.first;
        const landingMode = 'auto';

        // The same Save synchronizes the actual zone service flags. This
        // eliminates the need to edit module checkboxes elsewhere.
        final moduleUpdates = zonePassengerServiceChanges(
          services: zoneServiceRows,
          rides: showRides,
          parcels: showParcels,
          countryCode: selectedCountryCode ?? '',
        );
        for (final serviceRow in moduleUpdates) {
          final key = serviceRow['service_key']!.toString();
          final desiredEnabled = serviceRow['enabled'] == true;
          final desiredVisible = serviceRow['passenger_visible'] == true;
          await supabase.rpc('admin_set_zone_service_env_v1', params: {
            'p_channel': servicesChannel,
            'p_zone_id': savedZoneId,
            'p_service_key': key,
            'p_enabled': desiredEnabled,
            'p_passenger_visible': desiredVisible,
            'p_driver_visible': serviceRow['driver_visible'] == true,
            'p_allow_bidding': serviceRow['allow_bidding'] != false,
            'p_allow_fixed_price': serviceRow['allow_fixed_price'] != false,
            'p_scheduled_enabled': serviceRow['scheduled_enabled'] != false,
            'p_sort_order': (serviceRow['sort_order'] as num?)?.toInt() ?? 100,
          });
        }

        if (marketModulesAvailable) {
          for (final entry in marketModuleStates.entries) {
            if (entry.value == marketModuleInitial[entry.key]) continue;
            await supabase.rpc('admin_set_zone_market_module_v1', params: {
              'p_zone_id': savedZoneId,
              'p_channel': servicesChannel,
              'p_module_key': entry.key,
              'p_state': entry.value,
            });
          }
        }

        // Market has a separate global commercial readiness gate. Enable
        // only the selected channel, only with an active visible merchant;
        // never turn off another zone's business availability.
        if (showMarket && !marketChannelEnabled) {
          await supabase.rpc('admin_marketplace_update_settings', params: {
            'p_preview_enabled':
                servicesChannel == 'preview' || marketSettings['preview_enabled'] == true,
            'p_production_enabled':
                servicesChannel == 'production' || marketSettings['production_enabled'] == true,
            'p_module_name': marketSettings['module_name']?.toString() ??
                'Express Delivery',
            'p_search_placeholder':
                marketSettings['search_placeholder']?.toString() ??
                'Busca restaurantes, tiendas o productos',
            'p_hero_title': marketSettings['hero_title']?.toString() ??
                'Pide lo que quieras con Express Delivery',
            'p_hero_subtitle': marketSettings['hero_subtitle']?.toString() ??
                'Restaurantes, supermercados y más.',
          });
        }

        if (_environment.isPreview) {
          await _environment.previewUpsert(
            'service_zones',
            zoneRecordKey,
            <String, dynamic>{
              ...?row,
              'id': savedZoneId?.toString(),
              'name': name.text.trim(),
              'city': city.text.trim(),
              'region_department': regionDepartment.text.trim(),
              'country': selectedCountry()?['name']?.toString() ?? '',
              'country_code': selectedCountryCode,
              'active': active,
              'driver_registration_enabled':
                  driverRegistrationEnabled,
              'center_latitude': _num(lat.text),
              'center_longitude': _num(lng.text),
              'radius_km': _num(radius.text) ?? 25,
              'coverage_mode': coverageMode,
              'polygon': coverageMode == 'polygon'
                  ? polygonPoints.map((point) => <String, double>{
                      'lat': point.latitude,
                      'lng': point.longitude,
                    }).toList()
                  : null,
              'zone_key': row?['zone_key']?.toString() ?? zoneKey.text.trim(),
              'currency_code': currency.text.trim().toUpperCase(),
              'passenger_landing_mode': landingMode,
              'passenger_default_module': landingDefault,
              'passenger_landing_title': landingTitle.text.trim(),
              'passenger_landing_subtitle': landingSubtitle.text.trim(),
              'passenger_landing_order': landingModules,
            },
          );
        } else if (servicesChannel == 'preview') {
          // Prueba tiene su propia lista de servicios en la portada.
          await supabase.rpc(
            'admin_update_zone_landing_order_env_v1',
            params: {
              'p_zone_id': savedZoneId,
              'p_channel': 'preview',
              'p_order': landingModules,
            },
          );
        } else {
          // Producción: portada completa de la zona (título, texto y servicios).
          await supabase.rpc(
            'admin_update_zone_landing',
            params: {
              'p_zone_id': savedZoneId,
              'p_mode': landingMode,
              'p_default_module': landingDefault,
              'p_title': landingTitle.text.trim(),
              'p_subtitle': landingSubtitle.text.trim(),
              'p_order': landingModules,
            },
          );
        }

        if (mounted) {
          setState(() => revision++);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(
              'Zona guardada. ${zonePassengerStartHint(landingModules)}.',
            )),
          );
        }
      } catch (e) {
        if (mounted) _snack(context, e);
      }
    }

    name.dispose();
    city.dispose();
    regionDepartment.dispose();
    zoneKey.dispose();
    currency.dispose();
    lat.dispose();
    lng.dispose();
    radius.dispose();
    landingTitle.dispose();
    landingSubtitle.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      key: ValueKey(revision),
      future: _load(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const _Loading(title: 'Cargando zonas');
        }
        if (snapshot.hasError) {
          return _Error(
            error: snapshot.error,
            onRetry: () => setState(() => revision++),
          );
        }

        final rows = snapshot.data ?? const <Map<String, dynamic>>[];
        return ListView(
          padding: const EdgeInsets.all(22),
          children: [
            _Header(
              title: 'Zonas de operación',
              subtitle:
                  'Cada ciudad funciona como una unidad independiente de servicios, tarifas y suscripciones.',
              action: Wrap(
                spacing: 8,
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54)),
                    onPressed: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => AdminCountryCoveragePage(
                            channel: widget.channel,
                          ),
                        ),
                      );
                      if (mounted) setState(() => revision++);
                    },
                    icon: const Icon(Icons.public_rounded),
                    label: const Text('Países'),
                  ),
                  FilledButton.icon(
                    onPressed: () => _edit(),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Nueva zona'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            if (rows.isEmpty)
              const _Empty(text: 'No hay zonas configuradas.')
            else
              ...rows.map(
                (row) => Container(
                  margin: const EdgeInsets.only(bottom: 7),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: const Color(0xFFE7ECF3)),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Material(type: MaterialType.transparency, child: AdminRowWithActions(
                    leading: CircleAvatar(
                      radius: 18,
                      backgroundColor: const Color(0xFFEAF2FF),
                      child: Icon(
                        row['active'] == true
                            ? Icons.location_on_rounded
                            : Icons.location_off_outlined,
                        color: _blue,
                      ),
                    ),
                    body: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(
                      row['name']?.toString() ?? 'Zona',
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                    Text(
                      (row['city'] ?? '—').toString() +
                          ' · ' +
                          (row['country'] ?? '—').toString() +
                          ' · ' +
                          (row['currency_code'] ?? 'BOB').toString() +
                          ' · Cobertura: ' +
                          adminZoneCoverageSummary(row) +
                          '\nRegistro de conductores: ' +
                          (row['driver_registration_enabled'] == false
                              ? 'pausado'
                              : 'activado'),
                      style: const TextStyle(fontSize: 12.5, color: _muted),
                    )]),
                    actions: [
                        _MiniStatus(
                          text: row['country_active'] == false
                              ? 'País OFF'
                              : row['active'] == true
                                  ? 'Activa'
                                  : 'Inactiva',
                          positive: row['active'] == true &&
                              row['country_active'] != false,
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          tooltip: 'Aliados / sindicatos',
                          onPressed: () => _showPartners(row),
                          icon: const Icon(Icons.groups_2_outlined, size: 19),
                        ),
                        IconButton(
                          tooltip: 'Métodos de pago',
                          onPressed: () async {
                            final changed =
                                await showAdminZonePaymentMethodsEditor(
                              context,
                              row,
                              channel: widget.channel,
                            );
                            if (changed && mounted) {
                              setState(() => revision++);
                            }
                          },
                          icon: const Icon(
                            Icons.account_balance_wallet_outlined,
                            size: 18,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Editar zona',
                          onPressed: () => _edit(row),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                        ),
                      ],
                  )),
                ),
              ),
          ],
        );
      },
    );
  }
}


class AdminGeoSafetyPage extends StatefulWidget {
  final String channel;
  final String? countryCode;
  final String? zoneId;

  const AdminGeoSafetyPage({
    super.key,
    this.channel = 'production',
    this.countryCode,
    this.zoneId,
  });

  @override
  State<AdminGeoSafetyPage> createState() => _AdminGeoSafetyPageState();
}

class _AdminGeoSafetyPageState extends State<AdminGeoSafetyPage> {
  int revision = 0;

  AdminEnvironmentStore get _environment =>
      AdminEnvironmentStore(widget.channel);

  Future<({
    List<Map<String, dynamic>> zones,
    List<Map<String, dynamic>> coverage,
    List<Map<String, dynamic>> safety,
  })> _load() async {
    final selectedZoneId = widget.zoneId;
    final countryCode = widget.countryCode;
    if (selectedZoneId == null ||
        selectedZoneId.isEmpty ||
        countryCode == null ||
        countryCode.isEmpty) {
      return (
        zones: <Map<String, dynamic>>[],
        coverage: <Map<String, dynamic>>[],
        safety: <Map<String, dynamic>>[],
      );
    }

    if (_environment.isPreview) {
      final values = await Future.wait([
        _environment.previewList('service_zones'),
        _environment.previewList('service_zone_polygons'),
        _environment.previewList('security_zones'),
      ]);
      return (
        zones: values[0]
            .where((row) => row['id']?.toString() == selectedZoneId)
            .toList(),
        coverage: values[1]
            .where((row) => row['zone_id']?.toString() == selectedZoneId)
            .toList(),
        safety: values[2]
            .where((row) => row['zone_id']?.toString() == selectedZoneId)
            .toList(),
      );
    }

    final values = await Future.wait([
      supabase.rpc(
        'admin_zone_list_for_country',
        params: {'p_country_code': countryCode},
      ),
      supabase.rpc('admin_zone_polygon_list'),
      supabase.rpc('admin_security_zone_list'),
    ]);
    return (
      zones: _list(values[0])
          .where((row) => row['id']?.toString() == selectedZoneId)
          .toList(),
      coverage: _list(values[1])
          .where((row) => row['zone_id']?.toString() == selectedZoneId)
          .toList(),
      safety: _list(values[2])
          .where((row) => row['zone_id']?.toString() == selectedZoneId)
          .toList(),
    );
  }

  List<LatLng> _points(Object? raw) {
    if (raw is! List) return <LatLng>[];
    return raw
        .whereType<Map>()
        .map((row) {
          final lat = _double(row['lat']);
          final lng = _double(row['lng']);
          if (lat == null || lng == null) return null;
          return LatLng(lat, lng);
        })
        .whereType<LatLng>()
        .toList();
  }

  List<Map<String, double>> _jsonPoints(List<LatLng> points) => points
      .map((point) => {'lat': point.latitude, 'lng': point.longitude})
      .toList();

  Future<void> _editSafety([Map<String, dynamic>? row]) async {
    var type = row?['zone_type']?.toString() ?? 'red';
    var applies = row?['applies_to']?.toString() ?? 'both';
    var severity = ((row?['severity'] as num?)?.toInt() ?? 3).clamp(1, 5);
    var active = row?['active'] != false;
    var points = _points(row?['polygon']);
    final name = TextEditingController(text: row?['name']?.toString() ?? '');
    final message = TextEditingController(text: row?['message']?.toString() ?? '');
    final city = TextEditingController(text: row?['city']?.toString() ?? 'Trinidad');
    final country = TextEditingController(text: row?['country']?.toString() ?? 'Bolivia');

    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text(row == null ? 'Crear zona de seguridad' : 'Editar zona de seguridad'),
          content: SizedBox(
            width: 780,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  TextField(
                    controller: name,
                    decoration: const InputDecoration(
                      labelText: 'Nombre',
                      hintText: 'Ej. Zona roja nocturna',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: AdminDropdownField<String>(
                          initialValue: type,
                          decoration: const InputDecoration(labelText: 'Tipo'),
                          items: const [
                            DropdownMenuItem(value: 'red', child: Text('Zona roja')),
                            DropdownMenuItem(value: 'caution', child: Text('Precaución')),
                            DropdownMenuItem(value: 'safe', child: Text('Zona segura')),
                          ],
                          onChanged: (value) {
                            if (value != null) setLocal(() => type = value);
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: AdminDropdownField<String>(
                          initialValue: applies,
                          decoration: const InputDecoration(labelText: 'Aplica a'),
                          items: const [
                            DropdownMenuItem(value: 'both', child: Text('Pasajero y conductor')),
                            DropdownMenuItem(value: 'driver', child: Text('Solo conductor')),
                            DropdownMenuItem(value: 'passenger', child: Text('Solo pasajero')),
                          ],
                          onChanged: (value) {
                            if (value != null) setLocal(() => applies = value);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: city,
                          decoration: const InputDecoration(labelText: 'Ciudad'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: country,
                          decoration: const InputDecoration(labelText: 'País'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: message,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Mensaje preventivo',
                      hintText: 'Este sector requiere mayor precaución.',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Text('Nivel de riesgo', style: TextStyle(fontWeight: FontWeight.w800)),
                      Expanded(
                        child: Slider(
                          value: severity.toDouble(),
                          min: 1,
                          max: 5,
                          divisions: 4,
                          label: severity.toString(),
                          onChanged: (value) => setLocal(() => severity = value.round()),
                        ),
                      ),
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: _securityTone(type).withOpacity(.12),
                        child: Text(
                          severity.toString(),
                          style: TextStyle(
                            color: _securityTone(type),
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                  AdminPolygonEditor(
                    points: points,
                    tone: _securityTone(type),
                    title: 'Dibuja el perímetro de seguridad',
                    onAdd: (point) => setLocal(() => points = [...points, point]),
                    onUndo: () {
                      if (points.isNotEmpty) {
                        setLocal(() => points = points.sublist(0, points.length - 1));
                      }
                    },
                    onClear: () => setLocal(() => points = <LatLng>[]),
                  ),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: active,
                    onChanged: (value) => setLocal(() => active = value),
                    title: const Text('Zona activa'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton.icon(
              onPressed: points.length < 3
                  ? null
                  : () => Navigator.pop(dialogContext, true),
              icon: const Icon(Icons.shield_outlined),
              label: const Text('Guardar zona'),
            ),
          ],
        ),
      ),
    );

    if (save == true) {
      try {
        if (_environment.isPreview) {
          final key = row == null
              ? _environment.createRecordKey('safety')
              : AdminEnvironmentStore.recordKey(row);
          await _environment.previewUpsert(
            'security_zones',
            key,
            <String, dynamic>{
              ...?row,
              'name': name.text.trim(),
              'zone_type': type,
              'applies_to': applies,
              'severity': severity,
              'polygon': _jsonPoints(points),
              'message': message.text.trim(),
              'active': active,
              'city': city.text.trim(),
              'country': country.text.trim(),
            },
          );
        } else {
          await supabase.rpc(
            'admin_upsert_security_zone',
            params: {
              'p_id': row?['id'],
              'p_name': name.text.trim(),
              'p_zone_type': type,
              'p_applies_to': applies,
              'p_severity': severity,
              'p_polygon': _jsonPoints(points),
              'p_message': message.text.trim(),
              'p_active': active,
              'p_city': city.text.trim(),
              'p_country': country.text.trim(),
            },
          );
        }
        if (mounted) setState(() => revision++);
      } catch (e) {
        if (mounted) _snack(context, e);
      }
    }

    name.dispose();
    message.dispose();
    city.dispose();
    country.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<
        ({
          List<Map<String, dynamic>> zones,
          List<Map<String, dynamic>> coverage,
          List<Map<String, dynamic>> safety,
        })>(
      key: ValueKey(revision),
      future: _load(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return const _Loading(title: 'Cargando cobertura y seguridad');
        }
        if (snapshot.hasError) {
          return _Error(error: snapshot.error, onRetry: () => setState(() => revision++));
        }
        final data = snapshot.data ??
            (
              zones: <Map<String, dynamic>>[],
              coverage: <Map<String, dynamic>>[],
              safety: <Map<String, dynamic>>[],
            );

        return ListView(
          padding: const EdgeInsets.all(22),
          children: [
            _AdminHero(
              icon: Icons.shield_outlined,
              title: 'Seguridad de zonas',
              subtitle: 'La cobertura por radio o polígono se configura '
                  'directamente al crear o editar la zona. Aquí solo se '
                  'administran sectores de seguridad, precaución o riesgo.',
              stats: [
                ('Zonas', data.zones.length.toString()),
                ('Sectores de seguridad', data.safety.length.toString()),
              ],
            ),
            const SizedBox(height: 16),
            _Header(
              title: 'Zonas rojas y prevención',
              subtitle: 'Sectores de riesgo y zonas seguras para '
                  'conductores y pasajeros.',
              action: FilledButton.icon(
                onPressed: () => _editSafety(),
                icon: const Icon(Icons.add_moderator_outlined),
                label: const Text('Crear sector'),
              ),
            ),
            const SizedBox(height: 14),
            if (data.safety.isEmpty)
              const _Empty(text: 'Todavía no hay sectores de seguridad.')
            else
              ...data.safety.map((row) => _GeoRow(
                tone: _securityTone(row['zone_type']?.toString()),
                icon: row['zone_type'] == 'safe'
                    ? Icons.verified_user_outlined
                    : Icons.warning_amber_rounded,
                title: row['name']?.toString() ?? 'Zona de seguridad',
                subtitle:
                    _securityLabel(row['zone_type']?.toString()) +
                    ' · nivel ' + (row['severity'] ?? 3).toString(),
                badge: row['active'] == true ? 'Activa' : 'Inactiva',
                onTap: () => _editSafety(row),
              )),
          ],
        );
      },
    );
  }
}

/// Admin identity configuration is document-based and manual-only.
///
/// Historical third-party sessions live in the audit trail, not in active
/// driver verification. Never query legacy identity_verifications here:
/// old provider records (including test sessions) must not appear as
/// production requests or count towards pending reviews.
class AdminIdentitySecurityPage extends StatelessWidget {
  final String channel;
  final String? countryCode;
  final String? zoneId;

  const AdminIdentitySecurityPage({
    super.key,
    this.channel = 'production',
    this.countryCode,
    this.zoneId,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(22),
      children: [
        const _Header(
          title: 'Verificación de identidad',
          subtitle: 'Documentos de conductores y revisión manual de fotografías. '
              'Los servicios de identidad automáticos y la verificación por SMS '
              'están deshabilitados.',
        ),
        const SizedBox(height: 16),
        const _AdminHero(
          icon: Icons.verified_user_rounded,
          title: 'Centro de identidad',
          subtitle: 'Las aprobaciones se realizan manualmente desde la pestaña '
              'Revisión de documentos. Los registros históricos de servicios '
              'anteriores no son solicitudes activas.',
          stats: [
            ('Motor', 'Manual'),
            ('Proveedor externo', 'Deshabilitado'),
          ],
        ),
        const SizedBox(height: 16),
        AdminDriverDocumentRequirementsPanel(
          channel: channel,
          countryCode: countryCode,
          zoneId: zoneId,
        ),
        const SizedBox(height: 16),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(18),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.fact_check_outlined, color: _blue),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Para revisar, aprobar, rechazar o reactivar por separado '
                    'el frente, reverso y la selfie de un conductor, '
                    'usa la pestaña «Revisión de documentos». '
                    'Las solicitudes de Prueba y Producción se gestionan '
                    'por separado.',
                    style: TextStyle(color: _dark, height: 1.5),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _AdminHero extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final List<(String, String)> stats;

  const _AdminHero({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.stats,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0B57D0), Color(0xFF5B74F5)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(color: Color(0x2A0B57D0), blurRadius: 24, offset: Offset(0, 10)),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final info = Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: Colors.white, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: Color(0xFFE7EEFF),
                        fontSize: 11,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );

          final statRow = Wrap(
            spacing: 10,
            runSpacing: 10,
            children: stats
                .map(
                  (stat) => Container(
                    constraints: const BoxConstraints(minWidth: 105),
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(.13),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white.withOpacity(.14)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          stat.$2,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          stat.$1,
                          style: const TextStyle(color: Color(0xFFE7EEFF), fontSize: 9),
                        ),
                      ],
                    ),
                  ),
                )
                .toList(),
          );

          if (constraints.maxWidth < 780) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [info, const SizedBox(height: 14), statRow],
            );
          }
          return Row(
            children: [
              Expanded(child: info),
              const SizedBox(width: 20),
              statRow,
            ],
          );
        },
      ),
    );
  }
}

class _GeoRow extends StatelessWidget {
  final Color tone;
  final IconData icon;
  final String title;
  final String subtitle;
  final String badge;
  final VoidCallback? onTap;

  const _GeoRow({
    required this.tone,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.badge,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: const Color(0xFFE4EAF2)),
      ),
      child: Material(type: MaterialType.transparency, child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: tone.withOpacity(.10),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, color: tone, size: 20),
        ),
        title: Text(
          title,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: _dark),
        ),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 9, color: _muted)),
        trailing: Wrap(
          spacing: 7,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: tone.withOpacity(.10),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                badge,
                style: TextStyle(color: tone, fontSize: 8.5, fontWeight: FontWeight.w900),
              ),
            ),
            if (onTap != null)
              IconButton(
                onPressed: onTap,
                icon: const Icon(Icons.edit_outlined, size: 18),
              ),
          ],
        ),
        onTap: onTap,
      )),
    );
  }
}

Color _securityTone(String? type) {
  switch (type) {
    case 'safe':
      return const Color(0xFF12B76A);
    case 'caution':
      return const Color(0xFFF79009);
    default:
      return const Color(0xFFD92D20);
  }
}

String _securityLabel(String? type) {
  switch (type) {
    case 'safe':
      return 'Zona segura';
    case 'caution':
      return 'Precaución';
    default:
      return 'Zona roja';
  }
}

double? _double(Object? value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '');
}


Future<bool> showAdminZonePaymentMethodsEditor(
  BuildContext context,
  Map<String, dynamic> zone, {
  String channel = 'production',
}) async {
  final environment = AdminEnvironmentStore(channel);
  final zoneId = zone['id']?.toString();
  if (zoneId == null || zoneId.isEmpty) return false;

  try {
    final catalog =
        _list(await supabase.rpc('admin_payment_method_catalog_list'));
    final existing = environment.isPreview
        ? (await environment.previewList('zone_payment_methods'))
            .where((row) => row['zone_id']?.toString() == zoneId)
            .toList()
        : _list(
            await supabase.rpc(
              'admin_zone_payment_methods',
              params: {'p_zone_id': zoneId},
            ),
          );
    final state = <String, Map<String, dynamic>>{};

    for (final provider in catalog) {
      final key = provider['provider_key']?.toString() ?? '';
      if (key.isEmpty) continue;
      Map<String, dynamic> current = <String, dynamic>{};
      for (final item in existing) {
        if (item['provider_key']?.toString() == key) {
          current = item;
          break;
        }
      }
      state[key] = <String, dynamic>{
        'selected': current.isNotEmpty,
        'enabled': current.isEmpty ? true : current['enabled'] != false,
        'use_rides': current.isEmpty
            ? provider['supports_rides'] == true
            : current['use_rides'] == true,
        'use_delivery': current.isEmpty
            ? provider['supports_delivery'] == true
            : current['use_delivery'] == true,
        'use_subscriptions': current.isEmpty
            ? provider['supports_subscriptions'] == true
            : current['use_subscriptions'] == true,
        'use_wallet': current.isEmpty
            ? provider['supports_wallet'] == true
            : current['use_wallet'] == true,
        'is_primary': current['is_primary'] == true,
        'sort_order': current['sort_order'] ?? 100,
      };
    }

    if (!context.mounted) return false;
    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text(
            'Métodos de pago · ' + (zone['name'] ?? 'Zona').toString(),
          ),
          content: SizedBox(
            width: 720,
            height: 590,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _AdminPaymentNotice(
                  text:
                      'Puedes habilitar varios métodos en una misma zona y decidir si cada uno se usa en Viajes, Delivery, Suscripciones y/o Billetera. “Principal” mantiene compatibilidad con la app móvil publicada.',
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: ListView.separated(
                    itemCount: catalog.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final provider = catalog[index];
                      final key = provider['provider_key']?.toString() ?? '';
                      final row = state[key]!;
                      final selected = row['selected'] == true;
                      final supportedRides =
                          provider['supports_rides'] == true;
                      final supportedDelivery =
                          provider['supports_delivery'] == true;
                      final supportedSubscriptions =
                          provider['supports_subscriptions'] == true;
                      final supportedWallet =
                          provider['supports_wallet'] == true;

                      void setFlag(String name, bool value) {
                        setLocal(() => row[name] = value);
                      }

                      return Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: selected
                              ? const Color(0xFFF8FAFF)
                              : Colors.white,
                          border: Border.all(
                            color: selected
                                ? const Color(0xFFB8CDF8)
                                : const Color(0xFFE7ECF3),
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          children: [
                            Material(type: MaterialType.transparency, child: CheckboxListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              value: selected,
                              onChanged: (value) {
                                setLocal(() {
                                  row['selected'] = value == true;
                                  if (value != true) {
                                    row['is_primary'] = false;
                                  }
                                });
                              },
                              title: Text(
                                provider['display_name']?.toString() ?? key,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              subtitle: Text(
                                (provider['provider_type'] ?? 'gateway')
                                        .toString() +
                                    ' · credenciales ' +
                                    (provider['credential_scope'] ?? 'zone')
                                        .toString(),
                                style: const TextStyle(fontSize: 10),
                              ),
                              secondary: Switch(
                                value: row['enabled'] == true,
                                onChanged: selected
                                    ? (value) => setFlag('enabled', value)
                                    : null,
                              ),
                            )),
                            if (selected)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Wrap(
                                  spacing: 7,
                                  runSpacing: 7,
                                  children: [
                                    FilterChip(
                                      label: const Text('Viajes'),
                                      selected: row['use_rides'] == true,
                                      onSelected: supportedRides
                                          ? (value) =>
                                              setFlag('use_rides', value)
                                          : null,
                                    ),
                                    FilterChip(
                                      label: const Text('Delivery'),
                                      selected: row['use_delivery'] == true,
                                      onSelected: supportedDelivery
                                          ? (value) =>
                                              setFlag('use_delivery', value)
                                          : null,
                                    ),
                                    FilterChip(
                                      label: const Text('Suscripciones'),
                                      selected:
                                          row['use_subscriptions'] == true,
                                      onSelected: supportedSubscriptions
                                          ? (value) => setFlag(
                                                'use_subscriptions',
                                                value,
                                              )
                                          : null,
                                    ),
                                    FilterChip(
                                      label: const Text('Billetera'),
                                      selected: row['use_wallet'] == true,
                                      onSelected: supportedWallet
                                          ? (value) =>
                                              setFlag('use_wallet', value)
                                          : null,
                                    ),
                                    ChoiceChip(
                                      avatar: const Icon(
                                        Icons.star_outline_rounded,
                                        size: 16,
                                      ),
                                      label: const Text('Principal'),
                                      selected: row['is_primary'] == true,
                                      onSelected: (value) {
                                        setLocal(() {
                                          for (final item in state.values) {
                                            item['is_primary'] = false;
                                          }
                                          row['is_primary'] = value;
                                        });
                                      },
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(dialogContext, true),
              icon: const Icon(Icons.save_outlined),
              label: const Text('Guardar métodos'),
            ),
          ],
        ),
      ),
    );

    if (save != true) return false;

    final selected = <MapEntry<String, Map<String, dynamic>>>[
      for (final entry in state.entries)
        if (entry.value['selected'] == true) entry,
    ];
    if (selected.isNotEmpty &&
        !selected.any((entry) => entry.value['is_primary'] == true)) {
      selected.first.value['is_primary'] = true;
    }
    selected.sort(
      (a, b) => (b.value['is_primary'] == true ? 1 : 0)
          .compareTo(a.value['is_primary'] == true ? 1 : 0),
    );

    final selectedKeys = selected.map((entry) => entry.key).toSet();
    for (final entry in selected) {
      final row = entry.value;
      if (environment.isPreview) {
        Map<String, dynamic>? previous;
        for (final item in existing) {
          if (item['provider_key']?.toString() == entry.key) {
            previous = item;
            break;
          }
        }
        final recordKey = previous == null
            ? zoneId + ':' + entry.key
            : AdminEnvironmentStore.recordKey(previous);
        await environment.previewUpsert(
          'zone_payment_methods',
          recordKey,
          <String, dynamic>{
            ...?previous,
            'id': previous?['id'] ?? recordKey,
            'zone_id': zoneId,
            'provider_key': entry.key,
            'enabled': row['enabled'] == true,
            'use_rides': row['use_rides'] == true,
            'use_delivery': row['use_delivery'] == true,
            'use_subscriptions': row['use_subscriptions'] == true,
            'use_wallet': row['use_wallet'] == true,
            'is_primary': row['is_primary'] == true,
            'sort_order': row['sort_order'] ?? 100,
          },
        );
      } else {
        await supabase.rpc(
          'admin_upsert_zone_payment_method',
          params: {
            'p_zone_id': zoneId,
            'p_provider_key': entry.key,
            'p_enabled': row['enabled'] == true,
            'p_use_rides': row['use_rides'] == true,
            'p_use_delivery': row['use_delivery'] == true,
            'p_use_subscriptions': row['use_subscriptions'] == true,
            'p_use_wallet': row['use_wallet'] == true,
            'p_is_primary': row['is_primary'] == true,
            'p_sort_order': row['sort_order'] ?? 100,
          },
        );
      }
    }

    for (final row in existing) {
      final key = row['provider_key']?.toString() ?? '';
      if (key.isEmpty || selectedKeys.contains(key)) continue;
      if (environment.isPreview) {
        await environment.previewSoftDelete('zone_payment_methods', row);
      } else {
        await supabase.rpc(
          'admin_delete_zone_payment_method',
          params: {
            'p_zone_id': zoneId,
            'p_provider_key': key,
          },
        );
      }
    }

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Métodos de pago actualizados para ' +
                (zone['name'] ?? 'la zona').toString() +
                '.',
          ),
        ),
      );
    }
    return true;
  } catch (e) {
    if (context.mounted) _snack(context, e);
    return false;
  }
}

class AdminPaymentsPage extends StatefulWidget {
  final String channel;
  final String? countryCode;
  final String? zoneId;

  const AdminPaymentsPage({
    super.key,
    this.channel = 'production',
    this.countryCode,
    this.zoneId,
  });

  @override
  State<AdminPaymentsPage> createState() => _AdminPaymentsPageState();
}

class _AdminPaymentsPageState extends State<AdminPaymentsPage> {
  int revision = 0;

  AdminEnvironmentStore get _environment =>
      const AdminEnvironmentStore('production');
  String paymentPeriod = 'today';
  DateTimeRange? paymentCustomRange;
  String? selectedPaymentZoneId;
  final Set<String> savingZonePayments = <String>{};
  final Set<String> savingMercadoPagoZones = <String>{};

  @override
  void initState() {
    super.initState();
    selectedPaymentZoneId = widget.zoneId;
  }

  ({DateTime from, DateTime to}) _paymentBounds() {
    final now = zoneNow();
    final today = DateTime(now.year, now.month, now.day);
    switch (paymentPeriod) {
      case 'week':
        final from = today.subtract(Duration(days: today.weekday - 1));
        return (from: from, to: from.add(const Duration(days: 7)));
      case 'month':
        final from = DateTime(now.year, now.month, 1);
        final to = now.month == 12
            ? DateTime(now.year + 1, 1, 1)
            : DateTime(now.year, now.month + 1, 1);
        return (from: from, to: to);
      case 'custom':
        final range = paymentCustomRange;
        if (range != null) {
          final from = DateTime(
            range.start.year,
            range.start.month,
            range.start.day,
          );
          final end = DateTime(
            range.end.year,
            range.end.month,
            range.end.day,
          );
          return (from: from, to: end.add(const Duration(days: 1)));
        }
        return (from: today, to: today.add(const Duration(days: 1)));
      default:
        return (from: today, to: today.add(const Duration(days: 1)));
    }
  }

  String _currencyTotals(Object? raw) {
    final values = _map(raw);
    if (values.isEmpty) return '0';
    return values.entries
        .map((entry) => adminMoney(entry.value, entry.key.toString()))
        .join(' · ');
  }

  bool _zoneHasMethod(Map<String, dynamic> zone, String providerKey) {
    final methods = _list(zone['payment_methods']);
    return methods.any(
      (row) =>
          row['provider_key']?.toString() == providerKey &&
          row['enabled'] != false,
    );
  }

  Future<({
    Map<String, dynamic> overview,
    List<Map<String, dynamic>> topups,
    List<Map<String, dynamic>> zones,
    Map<String, Map<String, dynamic>> mercadoPago,
  })> _load() async {
    final range = _paymentBounds();

    if (_environment.isPreview) {
      final zoneBase = (await _environment.previewList('service_zones'))
          .where((row) => row['id']?.toString() == widget.zoneId)
          .toList();
      final methods = await _environment.previewList('zone_payment_methods');
      final zoneRows = zoneBase.map((zone) {
        final zoneId = zone['id']?.toString();
        return <String, dynamic>{
          ...zone,
          'payment_methods': methods
              .where((row) => row['zone_id']?.toString() == zoneId)
              .toList(),
        };
      }).toList();

      final allTopups = await _environment.previewList('wallet_topups');
      final topups = allTopups
          .where((row) => (row['status'] ?? 'pending') == 'pending')
          .toList();

      final allRecent =
          await _environment.previewList('payment_transactions');
      final recent = allRecent.where((row) {
        final created = DateTime.tryParse(row['created_at']?.toString() ?? '');
        if (created == null) return true;
        final local = zoneLocal(created);
        return !local.isBefore(range.from) && local.isBefore(range.to);
      }).where((row) {
        if (selectedPaymentZoneId == null) return true;
        return row['zone_id']?.toString() == selectedPaymentZoneId;
      }).toList();

      final totals = <String, num>{};
      final pendingTotals = <String, num>{};
      var paidCount = 0;
      var pendingCount = 0;
      for (final row in recent) {
        final currency = (row['currency'] ?? row['currency_code'] ?? 'BOB')
            .toString();
        final amount = (row['amount'] as num?) ?? 0;
        totals[currency] = (totals[currency] ?? 0) + amount;
        if (row['status'] == 'paid' || row['status'] == 'approved') {
          paidCount++;
        } else {
          pendingCount++;
          pendingTotals[currency] = (pendingTotals[currency] ?? 0) + amount;
        }
      }

      final credentials =
          await _environment.previewList('zone_payment_credentials');
      final mercadoPago = <String, Map<String, dynamic>>{};
      for (final zone in zoneRows) {
        final zoneId = zone['id']?.toString();
        if (zoneId == null || zoneId.isEmpty) continue;
        Map<String, dynamic>? stored;
        for (final row in credentials) {
          if (row['zone_id']?.toString() == zoneId &&
              row['provider_key']?.toString() == 'mercado_pago') {
            stored = row;
            break;
          }
        }
        if (stored != null) {
          mercadoPago[zoneId] = <String, dynamic>{
            'ok': true,
            'configured': stored['configured'] == true,
            'credentials_configured':
                stored['credentials_configured'] == true,
            'settings': <String, dynamic>{
              'public_key': stored['public_key'] ?? '',
              'has_access_token': stored['has_access_token'] == true,
              'nickname': stored['nickname'] ?? 'Prueba',
              'account_email': stored['account_email'] ?? '',
            },
          };
        }
      }

      return (
        overview: <String, dynamic>{
          'summary': <String, dynamic>{
            'totals_by_currency': totals,
            'pending_by_currency': pendingTotals,
            'paid_count': paidCount,
            'pending_count': pendingCount,
          },
          'recent': recent,
        },
        topups: topups,
        zones: zoneRows,
        mercadoPago: mercadoPago,
      );
    }

    final values = await Future.wait([
      supabase.rpc(
        'admin_payment_overview_v2',
        params: {
          'p_from': zoneInstant(range.from).toIso8601String(),
          'p_to': zoneInstant(range.to).toIso8601String(),
          'p_zone_id': selectedPaymentZoneId,
          'p_limit': 150,
          'p_offset': 0,
        },
      ),
      supabase.rpc(
        'admin_topup_requests',
        params: {'p_status': 'pending'},
      ),
      supabase.rpc(
        'admin_zone_list_for_country',
        params: {'p_country_code': widget.countryCode},
      ),
    ]);
    final zoneRows = _list(values[2])
        .where((row) => row['id']?.toString() == widget.zoneId)
        .toList();
    final mercadoPago = <String, Map<String, dynamic>>{};
    for (final zone in zoneRows) {
      if (!_zoneHasMethod(zone, 'mercado_pago') &&
          zone['payment_provider']?.toString() != 'mercado_pago') {
        continue;
      }
      final zoneId = zone['id']?.toString();
      if (zoneId == null || zoneId.isEmpty) continue;
      try {
        final response = await supabase.functions.invoke(
          'zone-payment-admin',
          body: {'action': 'get', 'zone_id': zoneId},
        );
        if (response.data is Map) {
          mercadoPago[zoneId] =
              Map<String, dynamic>.from(response.data as Map);
        }
      } catch (e) {
        mercadoPago[zoneId] = {
          'ok': false,
          'configured': false,
          'error': e.toString(),
        };
      }
    }
    return (
      overview: _map(values[0]),
      topups: _list(values[1]),
      zones: zoneRows,
      mercadoPago: mercadoPago,
    );
  }

  String _zonePaymentProvider(Map<String, dynamic> zone) {
    final methods = _list(zone['payment_methods']);
    for (final method in methods) {
      if (method['is_primary'] == true && method['enabled'] != false) {
        return method['provider_key']?.toString() ?? '';
      }
    }
    final configured = zone['payment_provider']?.toString();
    return configured ?? '';
  }

  String _zonePaymentLabel(Map<String, dynamic> zone) {
    final methods = _list(zone['payment_methods'])
        .where((row) => row['enabled'] != false)
        .toList();
    if (methods.isEmpty) return 'Sin métodos activos';
    return methods
        .map(
          (row) =>
              row['display_name']?.toString() ??
              row['provider_key']?.toString() ??
              'Método',
        )
        .join(' · ');
  }

  Future<void> _setZonePaymentEnabled(
    Map<String, dynamic> zone,
    bool enabled,
  ) async {
    final id = zone['id']?.toString();
    if (id == null || id.isEmpty || savingZonePayments.contains(id)) return;
    final methods = _list(zone['payment_methods']);
    if (methods.isEmpty) {
      _snack(context, 'Esta zona todavía no tiene métodos configurados.');
      return;
    }

    setState(() => savingZonePayments.add(id));
    try {
      for (final method in methods) {
        if (_environment.isPreview) {
          await _environment.previewUpsert(
            'zone_payment_methods',
            AdminEnvironmentStore.recordKey(
              method,
              fallback: id + ':' + (method['provider_key'] ?? '').toString(),
            ),
            <String, dynamic>{
              ...method,
              'zone_id': id,
              'enabled': enabled,
            },
          );
        } else {
          await supabase.rpc(
            'admin_upsert_zone_payment_method',
            params: {
              'p_zone_id': id,
              'p_provider_key': method['provider_key'],
              'p_enabled': enabled,
              'p_use_rides': method['use_rides'] == true,
              'p_use_delivery': method['use_delivery'] == true,
              'p_use_subscriptions': method['use_subscriptions'] == true,
              'p_use_wallet': method['use_wallet'] == true,
              'p_is_primary': method['is_primary'] == true,
              'p_sort_order': method['sort_order'] ?? 100,
            },
          );
        }
      }
      if (!mounted) return;
      setState(() => revision++);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            enabled
                ? 'Método de pago habilitado para ${zone['name'] ?? 'la zona'}.'
                : 'Método de pago deshabilitado para ${zone['name'] ?? 'la zona'}.',
          ),
        ),
      );
    } catch (e) {
      if (mounted) _snack(context, e);
    } finally {
      if (mounted) setState(() => savingZonePayments.remove(id));
    }
  }

  Future<void> _configureMercadoPago(
    Map<String, dynamic> zone,
    Map<String, dynamic> state,
  ) async {
    final zoneId = zone['id']?.toString();
    if (zoneId == null || zoneId.isEmpty) return;

    final settings = state['settings'] is Map
        ? Map<String, dynamic>.from(state['settings'] as Map)
        : <String, dynamic>{};
    final publicKey = TextEditingController(
      text: settings['public_key']?.toString() ?? '',
    );
    final accessToken = TextEditingController();
    final hasToken = settings['has_access_token'] == true;

    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          'Mercado Pago · ${zone['name'] ?? 'Zona'}',
        ),
        content: SizedBox(
          width: 540,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Las credenciales se verifican desde el backend y el Access Token no se expone en la aplicación.',
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: publicKey,
                  decoration: const InputDecoration(
                    labelText: 'Public Key',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: accessToken,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: hasToken
                        ? 'Access Token · dejar vacío para conservar'
                        : 'Access Token',
                  ),
                ),
                const SizedBox(height: 12),
                const _AdminPaymentNotice(
                  text:
                      'Usa las credenciales de producción de Mercado Pago Chile. Al guardar, Express verificará la cuenta antes de marcarlas como conectadas.',
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.verified_rounded),
            label: const Text('Guardar y verificar'),
          ),
        ],
      ),
    );

    if (ok != true || !mounted) {
      publicKey.dispose();
      accessToken.dispose();
      return;
    }

    setState(() => savingMercadoPagoZones.add(zoneId));
    try {
      if (_environment.isPreview) {
        await _environment.previewUpsert(
          'zone_payment_credentials',
          zoneId + ':mercado_pago',
          <String, dynamic>{
            'zone_id': zoneId,
            'provider_key': 'mercado_pago',
            'configured': true,
            'credentials_configured': true,
            'public_key': publicKey.text.trim(),
            'has_access_token':
                accessToken.text.trim().isNotEmpty || hasToken,
            'verified': true,
            'nickname': 'Mercado Pago (Prueba)',
          },
        );
      } else {
        final response = await supabase.functions.invoke(
          'zone-payment-admin',
          body: {
            'action': 'save_and_verify',
            'zone_id': zoneId,
            'public_key': publicKey.text.trim(),
            'access_token': accessToken.text.trim(),
          },
        );
        final data = response.data is Map
            ? Map<String, dynamic>.from(response.data as Map)
            : <String, dynamic>{};
        if (data['ok'] != true) {
          throw StateError(
            data['error']?.toString() ??
                'Mercado Pago no pudo verificar las credenciales.',
          );
        }
      }
      if (!mounted) return;
      setState(() => revision++);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Mercado Pago conectado y verificado para esta zona.'),
        ),
      );
    } catch (e) {
      if (mounted) _snack(context, e);
    } finally {
      publicKey.dispose();
      accessToken.dispose();
      if (mounted) setState(() => savingMercadoPagoZones.remove(zoneId));
    }
  }

  Future<void> _verifyMercadoPago(Map<String, dynamic> zone) async {
    final zoneId = zone['id']?.toString();
    if (zoneId == null ||
        zoneId.isEmpty ||
        savingMercadoPagoZones.contains(zoneId)) {
      return;
    }
    setState(() => savingMercadoPagoZones.add(zoneId));
    try {
      if (_environment.isPreview) {
        final current = await _environment.previewGet(
          'zone_payment_credentials',
          recordKey: zoneId + ':mercado_pago',
        );
        await _environment.previewUpsert(
          'zone_payment_credentials',
          zoneId + ':mercado_pago',
          <String, dynamic>{
            ...current,
            'zone_id': zoneId,
            'provider_key': 'mercado_pago',
            'configured': true,
            'credentials_configured': true,
            'verified': true,
          },
        );
      } else {
        final response = await supabase.functions.invoke(
          'zone-payment-admin',
          body: {'action': 'verify', 'zone_id': zoneId},
        );
        final data = response.data is Map
            ? Map<String, dynamic>.from(response.data as Map)
            : <String, dynamic>{};
        if (data['ok'] != true) {
          throw StateError(
            data['error']?.toString() ?? 'No se pudo verificar Mercado Pago.',
          );
        }
      }
      if (!mounted) return;
      setState(() => revision++);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Conexión Mercado Pago verificada.')),
      );
    } catch (e) {
      if (mounted) _snack(context, e);
    } finally {
      if (mounted) setState(() => savingMercadoPagoZones.remove(zoneId));
    }
  }

  Future<void> _resolveTopup(
    Map<String, dynamic> row,
    String status,
  ) async {
    final approved = status == 'approved';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(approved ? 'Aprobar recarga' : 'Rechazar recarga'),
        content: Text(
          (approved
                  ? 'Se acreditará '
                  : 'Se rechazará la solicitud de ') +
              adminMoney(
                row['amount'],
                (row['currency'] ?? row['currency_code'])?.toString(),
              ) +
              ' para ' +
              (row['full_name'] ?? 'este usuario').toString() +
              '.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: approved
                ? null
                : FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFD92D20),
                  ),
            child: Text(approved ? 'Aprobar' : 'Rechazar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      if (_environment.isPreview) {
        await _environment.previewUpsert(
          'wallet_topups',
          AdminEnvironmentStore.recordKey(row),
          <String, dynamic>{
            ...row,
            'status': status,
            'resolved_at': DateTime.now().toUtc().toIso8601String(),
          },
        );
      } else {
        await supabase.rpc(
          'admin_resolve_wallet_topup',
          params: {
            'p_request_id': row['id'],
            'p_status': status,
          },
        );
      }
      if (!mounted) return;
      setState(() => revision++);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            approved
                ? 'Recarga aprobada y saldo acreditado.'
                : 'Recarga rechazada.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      _snack(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<
        ({
          Map<String, dynamic> overview,
          List<Map<String, dynamic>> topups,
          List<Map<String, dynamic>> zones,
          Map<String, Map<String, dynamic>> mercadoPago,
        })>(
      key: ValueKey(revision),
      future: _load(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const _Loading(title: 'Cargando pagos');
        }
        if (snapshot.hasError) {
          return _Error(
            error: snapshot.error,
            onRetry: () => setState(() => revision++),
          );
        }

        final data = snapshot.data ??
            (
              overview: <String, dynamic>{},
              topups: <Map<String, dynamic>>[],
              zones: <Map<String, dynamic>>[],
              mercadoPago: <String, Map<String, dynamic>>{},
            );
        final summary = _map(data.overview['summary']);
        final recent = _list(data.overview['recent']);
        final topups = data.topups;
        final zones = data.zones;
        final mercadoPago = data.mercadoPago;

        return RefreshIndicator(
          onRefresh: () async => setState(() => revision++),
          child: ListView(
            padding: const EdgeInsets.all(22),
            children: [
              const _Header(
                title: 'Pagos y Billetera',
                subtitle:
                    'Cobros, recargas pendientes, saldos y movimientos.',
              ),
              const SizedBox(height: 18),
              const Text(
                'Método de pago por zona',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Cada zona puede tener uno o varios métodos. Puedes activarlos, desactivarlos y decidir si sirven para Viajes, Delivery, Suscripciones y Billetera.',
                style: TextStyle(color: Color(0xFF667085)),
              ),
              const SizedBox(height: 12),
              if (zones.isEmpty)
                const _Empty(text: 'No hay zonas configuradas.')
              else
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: zones.map((zone) {
                    final id = zone['id']?.toString() ?? '';
                    final busy = savingZonePayments.contains(id);
                    final zoneMethods = _list(zone['payment_methods']);
                    final enabled = zoneMethods.isNotEmpty
                        ? zoneMethods.any((method) => method['enabled'] != false)
                        : zone['payment_enabled'] != false;
                    final currency =
                        (zone['currency_code'] ?? '—').toString();
                    final country = (zone['country'] ?? '—').toString();
                    final provider = _zonePaymentProvider(zone);
                    final mpState =
                        mercadoPago[id] ?? const <String, dynamic>{};
                    final mpConfigured = mpState['configured'] == true;
                    final mpSettings = mpState['settings'] is Map
                        ? Map<String, dynamic>.from(
                            mpState['settings'] as Map,
                          )
                        : <String, dynamic>{};
                    final mpBusy = savingMercadoPagoZones.contains(id);
                    return SizedBox(
                      width: 360,
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border.all(color: const Color(0xFFE7ECF3)),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    (zone['name'] ?? 'Zona').toString(),
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                                Switch(
                                  value: enabled,
                                  onChanged: busy
                                      ? null
                                      : (value) =>
                                          _setZonePaymentEnabled(zone, value),
                                ),
                              ],
                            ),
                            Text(
                              '$country · $currency',
                              style: const TextStyle(
                                color: Color(0xFF667085),
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                const Icon(
                                  Icons.payments_outlined,
                                  color: _blue,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _zonePaymentLabel(zone),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                                _MiniStatus(
                                  text: enabled ? 'Activos' : 'Pausados',
                                  positive: enabled,
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 7,
                              runSpacing: 7,
                              children: [
                                for (final method
                                    in _list(zone['payment_methods']))
                                  _MiniStatus(
                                    text:
                                        (method['display_name'] ??
                                                method['provider_key'] ??
                                                'Método')
                                            .toString(),
                                    positive: method['enabled'] != false,
                                  ),
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    final changed =
                                        await showAdminZonePaymentMethodsEditor(
                                      context,
                                      zone,
                                      channel: widget.channel,
                                    );
                                    if (changed && mounted) {
                                      setState(() => revision++);
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.tune_rounded,
                                    size: 17,
                                  ),
                                  label: const Text('Configurar métodos'),
                                ),
                              ],
                            ),
                            if (_zoneHasMethod(zone, 'veripagos_qr') ||
                                provider == 'veripagos_qr') ...[
                              const SizedBox(height: 10),
                              const Text(
                                'VeriPagos está disponible en esta zona. Sus credenciales se administran de forma segura y el método puede convivir con otras pasarelas.',
                                style: TextStyle(
                                  color: Color(0xFF667085),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                            if (_zoneHasMethod(zone, 'mercado_pago') ||
                                provider == 'mercado_pago') ...[
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  _MiniStatus(
                                    text: mpConfigured
                                        ? 'Credenciales verificadas'
                                        : 'Falta conectar',
                                    positive: mpConfigured,
                                  ),
                                  const Spacer(),
                                  if (mpConfigured)
                                    Text(
                                      (mpSettings['nickname'] ??
                                              mpSettings['account_email'] ??
                                              '')
                                          .toString(),
                                      style: const TextStyle(
                                        color: Color(0xFF667085),
                                        fontSize: 10,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  FilledButton.icon(
                                    onPressed: mpBusy
                                        ? null
                                        : () => _configureMercadoPago(
                                              zone,
                                              mpState,
                                            ),
                                    icon: const Icon(
                                      Icons.manage_accounts_rounded,
                                      size: 18,
                                    ),
                                    label: Text(
                                      mpConfigured
                                          ? 'Editar credenciales'
                                          : 'Conectar Mercado Pago',
                                    ),
                                  ),
                                  if (mpState['credentials_configured'] ==
                                      true)
                                    OutlinedButton.icon(
                                      onPressed: mpBusy
                                          ? null
                                          : () => _verifyMercadoPago(zone),
                                      icon: const Icon(
                                        Icons.verified_outlined,
                                        size: 18,
                                      ),
                                      label: const Text('Verificar'),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: const Color(0xFFE7ECF3)),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 210,
                      child: AdminDropdownField<String?>(
                        value: selectedPaymentZoneId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          isDense: true,
                          labelText: 'Zona de movimientos',
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('Todas las zonas'),
                          ),
                          ...zones.map(
                            (zone) => DropdownMenuItem<String?>(
                              value: zone['id']?.toString(),
                              child: Text(
                                (zone['name'] ?? 'Zona').toString(),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (value) {
                          setState(() {
                            selectedPaymentZoneId = value;
                            revision++;
                          });
                        },
                      ),
                    ),
                    ChoiceChip(
                      label: const Text('Hoy'),
                      selected: paymentPeriod == 'today',
                      onSelected: (_) => setState(() {
                        paymentPeriod = 'today';
                        revision++;
                      }),
                    ),
                    ChoiceChip(
                      label: const Text('Semana'),
                      selected: paymentPeriod == 'week',
                      onSelected: (_) => setState(() {
                        paymentPeriod = 'week';
                        revision++;
                      }),
                    ),
                    ChoiceChip(
                      label: const Text('Mes'),
                      selected: paymentPeriod == 'month',
                      onSelected: (_) => setState(() {
                        paymentPeriod = 'month';
                        revision++;
                      }),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final now = DateTime.now();
                        final picked = await showDateRangePicker(
                          context: context,
                          firstDate: DateTime(now.year - 3),
                          lastDate: DateTime(now.year + 1, 12, 31),
                          initialDateRange: paymentCustomRange ??
                              DateTimeRange(
                                start: DateTime(
                                  now.year,
                                  now.month,
                                  now.day,
                                ),
                                end: DateTime(
                                  now.year,
                                  now.month,
                                  now.day,
                                ),
                              ),
                        );
                        if (picked == null || !mounted) return;
                        setState(() {
                          paymentCustomRange = picked;
                          paymentPeriod = 'custom';
                          revision++;
                        });
                      },
                      icon: const Icon(Icons.date_range_outlined, size: 17),
                      label: Text(
                        paymentPeriod == 'custom' &&
                                paymentCustomRange != null
                            ? paymentCustomRange!.start.day.toString() +
                                '/' +
                                paymentCustomRange!.start.month.toString() +
                                ' – ' +
                                paymentCustomRange!.end.day.toString() +
                                '/' +
                                paymentCustomRange!.end.month.toString()
                            : 'Fecha',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              AdminTileWrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  _Kpi(
                    'Cobrado en período',
                    _currencyTotals(summary['totals_by_currency']),
                  ),
                  _Kpi(
                    'Pendiente en período',
                    _currencyTotals(summary['pending_by_currency']),
                  ),
                  _Kpi(
                    'Pagos en período',
                    (summary['paid_count'] ?? 0).toString(),
                  ),
                  _Kpi(
                    'Pendientes',
                    (summary['pending_count'] ?? 0).toString(),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Recargas pendientes',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  _MiniStatus(
                    text: topups.length.toString(),
                    positive: topups.isEmpty,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (topups.isEmpty)
                const _Empty(text: 'No hay recargas pendientes.')
              else
                ...topups.map(
                  (row) => Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: const Color(0xFFE7ECF3)),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Material(type: MaterialType.transparency, child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      leading: const CircleAvatar(
                        backgroundColor: Color(0xFFFFF4E5),
                        child: Icon(
                          Icons.account_balance_wallet_outlined,
                          color: Color(0xFFB54708),
                        ),
                      ),
                      title: Text(
                        (row['full_name'] ?? 'Usuario Express').toString(),
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      subtitle: Text(
                        adminMoney(
                              row['amount'],
                              (row['currency'] ?? row['currency_code'])
                                  ?.toString(),
                            ) +
                            ' · ' +
                            _formatDate(row['created_at']) +
                            (row['phone'] == null
                                ? ''
                                : ' · ' + row['phone'].toString()),
                      ),
                      trailing: Wrap(
                        spacing: 6,
                        children: [
                          OutlinedButton(
                            onPressed: () => _resolveTopup(row, 'rejected'),
                            child: const Text('Rechazar'),
                          ),
                          FilledButton(
                            onPressed: () => _resolveTopup(row, 'approved'),
                            child: const Text('Aprobar'),
                          ),
                        ],
                      ),
                    )),
                  ),
                ),
              const SizedBox(height: 24),
              const Text(
                'Movimientos del período',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 10),
              if (recent.isEmpty)
                const _Empty(text: 'No hay movimientos.')
              else
                ...recent.map(
                  (row) => Container(
                    margin: const EdgeInsets.only(bottom: 7),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: const Color(0xFFE7ECF3)),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Material(type: MaterialType.transparency, child: ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      leading: Icon(
                        row['method'] == 'wallet'
                            ? Icons.account_balance_wallet_rounded
                            : row['method'] == 'cash'
                                ? Icons.payments_outlined
                                : Icons.credit_card_rounded,
                        color: _blue,
                      ),
                      title: Text(
                        adminMoney(row['amount'] ?? 0, (row['currency'] ?? 'BOB').toString()),
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      subtitle: Text(
                        friendlyPaymentMethod((row['method'] ?? '—').toString()) +
                            ' · ' +
                            friendlyStatus((row['status'] ?? '—').toString()) +
                            ' · ' +
                            _formatDate(row['created_at']),
                      ),
                    )),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}


class _AdminPaymentNotice extends StatelessWidget {
  final String text;
  const _AdminPaymentNotice({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Color(0xFF475467),
          fontSize: 12,
          height: 1.4,
        ),
      ),
    );
  }
}

class AdminCommunicationsPage extends StatefulWidget {
  final String channel;
  final String? countryCode;
  final String? zoneId;
  final bool operatorOnly;

  const AdminCommunicationsPage({
    super.key,
    this.channel = 'production',
    this.countryCode,
    this.zoneId,
    this.operatorOnly = false,
  });

  @override
  State<AdminCommunicationsPage> createState() =>
      _AdminCommunicationsPageState();
}

class _AdminCommunicationsPageState
    extends State<AdminCommunicationsPage> {
  int revision = 0;
  final announcementTitle = TextEditingController();
  final announcementBody = TextEditingController();
  String audience = 'drivers';
  bool sendingAnnouncement = false;
  bool loadingCampaignTargets = true;
  List<Map<String, dynamic>> campaignZones = const [];
  List<Map<String, dynamic>> campaignPartners = const [];
  String? campaignZoneId;
  String? campaignPartnerId;

  @override
  void initState() {
    super.initState();
    unawaited(_loadCampaignTargets());
  }

  Future<void> _loadCampaignTargets() async {
    try {
      if (widget.operatorOnly) {
        // Los operadores no consultan socios/datos centrales: la zona es fija.
        final zones = await supabase.rpc(
          'admin_zone_list_for_country',
          params: {'p_country_code': widget.countryCode},
        );
        if (!mounted) return;
        setState(() {
          campaignZones = _list(zones)
              .where((row) => row['id']?.toString() == widget.zoneId)
              .toList();
          campaignPartners = const [];
          campaignZoneId = widget.zoneId;
          campaignPartnerId = null;
          loadingCampaignTargets = false;
        });
        return;
      }
      final values = await Future.wait([
        supabase.rpc(
          'admin_zone_list_for_country',
          params: {'p_country_code': widget.countryCode},
        ),
        supabase.rpc(
          'admin_partner_list',
          params: {'p_zone_id': widget.zoneId},
        ),
      ]);
      if (!mounted) return;
      final scopedZones = _list(values[0])
          .where((row) => row['id']?.toString() == widget.zoneId)
          .toList();
      setState(() {
        campaignZones = scopedZones;
        campaignPartners = _list(values[1]);
        campaignZoneId = widget.zoneId;
        loadingCampaignTargets = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        // Nunca convertir un fallo de carga en una campaña global.
        campaignZoneId = widget.zoneId;
        campaignPartnerId = null;
        loadingCampaignTargets = false;
      });
    }
  }

  @override
  void dispose() {
    announcementTitle.dispose();
    announcementBody.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _estimateAnnouncementAudience() async {
    final value = await supabase.rpc(
      'admin_push_audience_estimate_v2',
      params: {
        'p_channel': widget.channel,
        'p_audience': audience,
        'p_zone_id': campaignZoneId,
        'p_partner_id': campaignPartnerId,
      },
    );
    return _map(value);
  }

  Future<List<Map<String, dynamic>>> _campaignHistory() async {
    final zoneId = widget.zoneId;
    if (zoneId == null || zoneId.isEmpty) return const [];
    final value = await supabase.rpc(
      'admin_notification_campaign_list_scoped',
      params: {
        'p_channel': widget.channel,
        'p_zone_id': zoneId,
        'p_from': null,
        'p_to': null,
        'p_limit': 100,
      },
    );
    return _list(value);
  }

  Future<void> _sendAnnouncement() async {
    final title = announcementTitle.text.trim();
    final body = announcementBody.text.trim();
    if (title.isEmpty || body.isEmpty || sendingAnnouncement) return;

    final audienceLabel = switch (audience) {
      'drivers' => 'conductores',
      'passengers' => 'pasajeros',
      _ => 'todos los usuarios',
    };
    Map<String, dynamic>? zone;
    for (final row in campaignZones) {
      if (row['id']?.toString() == campaignZoneId) {
        zone = row;
        break;
      }
    }
    Map<String, dynamic>? partner;
    for (final row in campaignPartners) {
      if (row['id']?.toString() == campaignPartnerId) {
        partner = row;
        break;
      }
    }
    final targetLabel = partner != null
        ? audienceLabel + ' de ' + (partner['name'] ?? 'la organización').toString()
        : zone != null
            ? audienceLabel + ' de ' + (zone['name'] ?? 'la zona').toString()
            : audienceLabel;

    Map<String, dynamic> estimate = const {};
    try {
      estimate = await _estimateAnnouncementAudience();
    } catch (_) {}

    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          widget.channel == 'preview'
              ? 'Enviar push · Prueba'
              : 'Enviar push · Producción',
        ),
        content: Text(
          'Se enviará “' +
              title +
              '” a ' +
              targetLabel +
              '.\n\nDestinatarios: ' +
              (estimate['recipients'] ?? '—').toString() +
              '\nCon push activo: ' +
              (estimate['push_enabled'] ?? '—').toString() +
              '\nAndroid: ' +
              (estimate['native_enabled'] ?? '—').toString() +
              ' · Web: ' +
              (estimate['web_enabled'] ?? '—').toString(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Enviar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => sendingAnnouncement = true);
    try {
      final result = await supabase.rpc(
        AdminCommRpc.sendPush,
        params: {
          'p_channel': widget.channel,
          'p_mode': 'push_only',
          'p_title': title,
          'p_body': body,
          'p_audience': audience,
          'p_zone_id': campaignZoneId,
          'p_partner_id': campaignPartnerId,
        },
      );
      announcementTitle.clear();
      announcementBody.clear();
      if (!mounted) return;
      setState(() => revision++);
      final resultMap = _map(result);
      final recipients = resultMap['recipients'] ?? 0;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Notificación push enviada a ' +
                recipients.toString() +
                ' destinatarios.',
          ),
        ),
      );
    } catch (e) {
      if (mounted) _snack(context, e);
    } finally {
      if (mounted) setState(() => sendingAnnouncement = false);
    }
  }

  String? _campaignZoneName() {
    for (final row in campaignZones) {
      if (row['id']?.toString() == (campaignZoneId ?? widget.zoneId)) {
        return row['name']?.toString();
      }
    }
    return null;
  }

  Widget _announcementsTab() {
    return ListView(
      padding: const EdgeInsets.all(22),
      children: [
        const _Header(
          title: 'Notificaciones push',
          subtitle:
              'Solo notificación push: llega al teléfono, pero no queda guardada en “Avisos”. Para un comunicado que el usuario pueda abrir cuando quiera, usa la pestaña Avisos.',
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: const Color(0xFFE7ECF3)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AdminDropdownField<String>(
                initialValue: audience,
                decoration: const InputDecoration(
                  labelText: 'Destinatarios',
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'drivers',
                    child: Text('Conductores'),
                  ),
                  DropdownMenuItem(
                    value: 'passengers',
                    child: Text('Pasajeros'),
                  ),
                  DropdownMenuItem(
                    value: 'all',
                    child: Text('Todos'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      audience = value;
                      if (value != 'drivers') campaignPartnerId = null;
                    });
                  }
                },
              ),
              const SizedBox(height: 12),
              AdminDropdownField<String?>(
                initialValue: campaignZoneId,
                decoration: const InputDecoration(
                  labelText: 'Zona',
                  helperText:
                      'Bloqueada al ámbito seleccionado en la barra superior.',
                ),
                items: [
                  ...campaignZones.map(
                    (zone) => DropdownMenuItem<String?>(
                      value: zone['id']?.toString(),
                      child: Text(
                        (zone['name'] ?? 'Zona').toString() +
                            ' · ' +
                            (zone['currency_code'] ?? '').toString(),
                      ),
                    ),
                  ),
                ],
                onChanged: null,
              ),
              if (audience == 'drivers' && campaignPartners.isNotEmpty) ...[
                const SizedBox(height: 12),
                AdminDropdownField<String?>(
                  initialValue: campaignPartnerId,
                  decoration: const InputDecoration(
                    labelText: 'Empresa / sindicato / cooperativa',
                    helperText:
                        'Opcional: limita el aviso a los conductores afiliados.',
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Todas las organizaciones'),
                    ),
                    ...campaignPartners
                        .where(
                          (partner) =>
                              campaignZoneId == null ||
                              partner['zone_id']?.toString() ==
                                  campaignZoneId,
                        )
                        .map(
                          (partner) => DropdownMenuItem<String?>(
                            value: partner['id']?.toString(),
                            child: Text(
                              (partner['name'] ?? 'Organización').toString() +
                                  ' · ' +
                                  (partner['organization_type'] ?? '')
                                      .toString(),
                            ),
                          ),
                        ),
                  ],
                  onChanged: (value) =>
                      setState(() => campaignPartnerId = value),
                ),
              ],
              const SizedBox(height: 12),
              FutureBuilder<Map<String, dynamic>>(
                key: ValueKey(
                  'push-estimate-' +
                      audience +
                      '-' +
                      (campaignZoneId ?? 'all') +
                      '-' +
                      (campaignPartnerId ?? 'all'),
                ),
                future: _estimateAnnouncementAudience(),
                builder: (context, snapshot) {
                  final estimate = snapshot.data ?? const <String, dynamic>{};
                  return Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Wrap(
                      spacing: 18,
                      runSpacing: 8,
                      children: [
                        _MiniStatus(
                          text: 'Destinatarios ' +
                              (estimate['recipients'] ?? '…').toString(),
                          positive: true,
                        ),
                        _MiniStatus(
                          text: 'Push activo ' +
                              (estimate['push_enabled'] ?? '…').toString(),
                          positive: true,
                        ),
                        _MiniStatus(
                          text: 'Android ' +
                              (estimate['native_enabled'] ?? '…').toString(),
                          positive: true,
                        ),
                        _MiniStatus(
                          text: 'Web ' +
                              (estimate['web_enabled'] ?? '…').toString(),
                          positive: true,
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF4F8FF),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFD5E3FF)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.notifications_active_outlined, color: _blue),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Solo se envía la notificación push. No aparece en el menú Avisos de la app.',
                        style: TextStyle(
                          color: _muted,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: announcementTitle,
                maxLength: 90,
                decoration: const InputDecoration(
                  labelText: 'Título',
                  hintText: 'Ej. Actualización de Express',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: announcementBody,
                maxLength: 1000,
                minLines: 4,
                maxLines: 8,
                decoration: const InputDecoration(
                  labelText: 'Mensaje',
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed:
                    sendingAnnouncement ? null : _sendAnnouncement,
                icon: sendingAnnouncement
                    ? const SizedBox.square(
                        dimension: 17,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(Icons.campaign_rounded),
                label: const Text('Enviar push'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        AdminNotificationSchedulesSection(
          channel: widget.channel,
          zoneId: campaignZoneId ?? widget.zoneId,
          zoneName: _campaignZoneName(),
          countryCode: widget.countryCode,
          partners: widget.operatorOnly ? const [] : campaignPartners,
          operatorOnly: widget.operatorOnly,
        ),
        const SizedBox(height: 22),
        const Text(
          'Historial y telemetría push',
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 6),
        const Text(
          '“Aceptados” son envíos aceptados por Web Push/FCM. “Abiertos” requiere que la app reporte el toque de la notificación.',
          style: TextStyle(color: _muted, fontSize: 11),
        ),
        const SizedBox(height: 10),
        FutureBuilder<List<Map<String, dynamic>>>(
          key: ValueKey('campaigns-' + revision.toString()),
          future: _campaignHistory(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const LinearProgressIndicator();
            }
            if (snapshot.hasError) {
              return _AdminPaymentNotice(
                text: 'No se pudo cargar la telemetría: ' +
                    friendlyError(snapshot.error),
              );
            }
            final campaigns =
                snapshot.data ?? const <Map<String, dynamic>>[];
            if (campaigns.isEmpty) {
              return const _Empty(
                text: 'Todavía no hay campañas con telemetría.',
              );
            }
            return Column(
              children: [
                for (final campaign in campaigns)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: const Color(0xFFE7ECF3)),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                campaign['title']?.toString() ?? 'Aviso',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            Text(
                              _formatDate(campaign['created_at']),
                              style: const TextStyle(
                                color: _muted,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          (campaign['zone_name'] ??
                                  campaign['partner_name'] ??
                                  campaign['audience'] ??
                                  'Todos')
                              .toString(),
                          style: const TextStyle(
                            color: _muted,
                            fontSize: 10,
                          ),
                        ),
                        const SizedBox(height: 9),
                        Wrap(
                          spacing: 7,
                          runSpacing: 7,
                          children: [
                            _MiniStatus(
                              text: 'Destinatarios ' +
                                  (campaign['recipients_targeted'] ?? 0)
                                      .toString(),
                              positive: true,
                            ),
                            _MiniStatus(
                              text: 'Push activo ' +
                                  (campaign['push_enabled_recipients'] ?? 0)
                                      .toString(),
                              positive: true,
                            ),
                            _MiniStatus(
                              text: 'Aceptados ' +
                                  (campaign['provider_accepted_users'] ?? 0)
                                      .toString(),
                              positive:
                                  (campaign['provider_accepted_users'] ?? 0) !=
                                      0,
                            ),
                            _MiniStatus(
                              text: 'Abiertos ' +
                                  (campaign['opened_users'] ?? 0).toString(),
                              positive: (campaign['opened_users'] ?? 0) != 0,
                            ),
                            _MiniStatus(
                              text: 'Leídos ' +
                                  (campaign['read_users'] ?? 0).toString(),
                              positive: (campaign['read_users'] ?? 0) != 0,
                            ),
                            if ((campaign['provider_invalid_attempts'] ?? 0) !=
                                0)
                              _MiniStatus(
                                text: 'Tokens inválidos ' +
                                    (campaign['provider_invalid_attempts'] ?? 0)
                                        .toString(),
                                positive: false,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(22, 20, 22, 14),
            child: AdminHero(
              icon: Icons.notifications_active_rounded,
              title: 'Notificaciones / Avisos',
              subtitle:
                  'Notificaciones push, avisos de la empresa y reuniones en directo.',
            ),
          ),
          const Material(
            color: Colors.white,
            child: TabBar(
              tabs: [
                Tab(
                  icon: Icon(Icons.notifications_active_outlined),
                  text: 'Push',
                ),
                Tab(
                  icon: Icon(Icons.campaign_outlined),
                  text: 'Avisos',
                ),
                Tab(
                  icon: Icon(Icons.sensors_rounded),
                  text: 'En directo',
                ),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _announcementsTab(),
                AdminAvisosTab(
                  channel: widget.channel,
                  zoneId: widget.zoneId,
                  zoneName: _campaignZoneName(),
                  partners: widget.operatorOnly ? const [] : campaignPartners,
                ),
                AdminLiveMeetingTab(
                  channel: widget.channel,
                  zoneId: widget.zoneId,
                  zoneName: _campaignZoneName(),
                  operatorOnly: widget.operatorOnly,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}


class _Header extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget? action;

  const _Header({
    required this.title,
    required this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 23,
            fontWeight: FontWeight.w900,
            color: Colors.white,
            letterSpacing: -.35,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          subtitle,
          style: const TextStyle(
            color: Color(0xFFD7E7FA),
            height: 1.4,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF102A56), Color(0xFF174B91), Color(0xFF0D6B8D)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x2B174B91),
            blurRadius: 24,
            offset: Offset(0, 9),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (action == null) {
            return Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(.12),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: Colors.white.withOpacity(.16)),
                  ),
                  child: const Icon(
                    Icons.dashboard_customize_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(child: copy),
              ],
            );
          }

          if (constraints.maxWidth < 680) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                copy,
                const SizedBox(height: 14),
                action!,
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(.12),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: Colors.white.withOpacity(.16)),
                ),
                child: const Icon(
                  Icons.dashboard_customize_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(child: copy),
              const SizedBox(width: 16),
              action!,
            ],
          );
        },
      ),
    );
  }
}

class _Kpi extends StatelessWidget {
  final String title;
  final String value;

  const _Kpi(this.title, this.value);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 220,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFDDE6F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x120F172A),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFFE1ECFF),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.auto_graph_rounded,
              color: _blue,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Si el importe es largo, el texto se reduce en vez de partirse en dos líneas.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 23,
                      height: 1,
                      fontWeight: FontWeight.w900,
                      color: _dark,
                      letterSpacing: -.5,
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  title,
                  style: const TextStyle(
                    color: _muted,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NumberField extends StatelessWidget {
  final TextEditingController controller;
  final String label;

  const _NumberField({
    required this.controller,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(
        decimal: true,
        signed: true,
      ),
      decoration: InputDecoration(labelText: label),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> children;

  const _SettingsCard({
    required this.title,
    this.subtitle,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D101828),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Material(type: MaterialType.transparency, child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF2FF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(_settingsIcon(title), color: _blue, size: 20),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: _dark,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        subtitle!,
                        style: const TextStyle(
                          color: _muted,
                          fontSize: 10,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: Color(0xFFEEF1F5)),
          const SizedBox(height: 8),
          ...children,
        ],
      )),
    );
  }
}

IconData _settingsIcon(String title) {
  final value = title.toLowerCase();
  if (value.contains('pago')) return Icons.account_balance_wallet_outlined;
  if (value.contains('servicio') || value.contains('módulo')) return Icons.apps_rounded;
  if (value.contains('operación') || value.contains('dispatch')) return Icons.alt_route_rounded;
  if (value.contains('tarifa') || value.contains('alcance')) return Icons.payments_outlined;
  if (value.contains('soporte') || value.contains('localización')) return Icons.support_agent_rounded;
  return Icons.tune_rounded;
}

class _ReadOnlyRow extends StatelessWidget {
  final String label;
  final String value;

  const _ReadOnlyRow({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: _muted,
                fontSize: 11,
              ),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: _dark,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _DispatchItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onAssign;

  const _DispatchItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onAssign,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 7),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE7ECF3)),
        borderRadius: BorderRadius.circular(11),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final info = Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF2FF),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, color: _blue, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _dark,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );

          if (constraints.maxWidth < 560) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                info,
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: onAssign,
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
                  label: const Text('Asignar conductor'),
                ),
              ],
            );
          }

          return Row(
            children: [
              Expanded(child: info),
              const SizedBox(width: 12),
              FilledButton(
                onPressed: onAssign,
                child: const Text('Asignar'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MiniStatus extends StatelessWidget {
  final String text;
  final bool positive;

  const _MiniStatus({
    required this.text,
    required this.positive,
  });

  @override
  Widget build(BuildContext context) {
    final bg =
        positive ? const Color(0xFFE8F8EF) : const Color(0xFFF2F4F7);
    final fg =
        positive ? const Color(0xFF14804A) : const Color(0xFF667085);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: fg,
          fontSize: 9,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  final String text;
  const _Empty({required this.text});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Text(text, style: const TextStyle(color: _muted)),
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  final String title;
  const _Loading({required this.title});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(22),
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 18),
        const LinearProgressIndicator(),
      ],
    );
  }
}

class _Error extends StatelessWidget {
  final Object? error;
  final VoidCallback onRetry;

  const _Error({
    required this.error,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded, size: 46),
              const SizedBox(height: 10),
              Text(friendlyError(error)),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Map<String, dynamic> _map(Object? value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  return const {};
}

List<Map<String, dynamic>> _list(Object? value) {
  if (value is! List) return const [];
  return value
      .whereType<Map>()
      .map((row) => Map<String, dynamic>.from(row))
      .toList();
}

num? _num(String value) {
  return num.tryParse(value.trim().replaceAll(',', '.'));
}

void _snack(BuildContext context, Object error) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(friendlyError(error))),
  );
}

String _formatDate(Object? raw) {
  final date = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
  if (date == null) return '—';
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  final hour = date.hour.toString().padLeft(2, '0');
  final minute = date.minute.toString().padLeft(2, '0');
  return day +
      '/' +
      month +
      '/' +
      date.year.toString() +
      ' · ' +
      hour +
      ':' +
      minute;
}

/// Redes sociales del menú de la app (pasajero y conductor).
///
/// Es configuración compartida, no de entorno: no usa AdminEnvironmentStore.
/// Solo el super admin edita (RPC admin_app_social_links_save_v1). Los demás
/// ven los enlaces guardados en solo lectura, leídos de la RPC pública.
/// Un campo vacío oculta su botón en la app.
class AdminSocialLinksSettingsCard extends StatefulWidget {
  final bool canEdit;

  const AdminSocialLinksSettingsCard({super.key, required this.canEdit});

  @override
  State<AdminSocialLinksSettingsCard> createState() =>
      _AdminSocialLinksSettingsCardState();
}

class _AdminSocialLinksSettingsCardState
    extends State<AdminSocialLinksSettingsCard> {
  static const Map<String, String> _audiences = {
    'passenger': 'Pasajero',
    'driver': 'Conductor',
  };
  static const Map<String, String> _networks = {
    'tiktok': 'TikTok',
    'facebook': 'Facebook',
    'instagram': 'Instagram',
  };

  final Map<String, TextEditingController> _controllers = {};
  final Set<String> _saving = <String>{};
  bool _loading = true;
  String? _loadError;

  static String _key(String audience, String network) =>
      '$audience:$network';

  @override
  void initState() {
    super.initState();
    for (final audience in _audiences.keys) {
      for (final network in _networks.keys) {
        _controllers[_key(audience, network)] = TextEditingController();
      }
    }
    _load();
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final values = <String, String>{};
      if (widget.canEdit) {
        final rows =
            _list(await supabase.rpc('admin_app_social_links_list_v1'));
        for (final row in rows) {
          values[_key(row['audience'].toString(), row['network'].toString())] =
              (row['url'] ?? '').toString();
        }
      } else {
        final raw = _map(await supabase.rpc('app_social_links_public_v1'));
        for (final audience in _audiences.keys) {
          final block = raw[audience];
          if (block is! Map) continue;
          for (final network in _networks.keys) {
            final url = block[network];
            if (url is String) values[_key(audience, network)] = url;
          }
        }
      }
      if (!mounted) return;
      for (final entry in _controllers.entries) {
        entry.value.text = values[entry.key] ?? '';
      }
    } catch (e) {
      if (mounted) setState(() => _loadError = friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String? _validate(String url) {
    if (url.isEmpty) return null;
    if (!url.startsWith('https://')) {
      return 'El enlace debe empezar con https://';
    }
    if (url.length > 300) {
      return 'El enlace no puede superar 300 caracteres';
    }
    return null;
  }

  Future<void> _saveField(String audience, String network) async {
    final key = _key(audience, network);
    final url = _controllers[key]!.text.trim();
    final problem = _validate(url);
    if (problem != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(problem)));
      return;
    }
    setState(() => _saving.add(key));
    try {
      final row = _map(await supabase.rpc(
        'admin_app_social_links_save_v1',
        params: {
          'p_audience': audience,
          'p_network': network,
          'p_url': url,
        },
      ));
      if (!mounted) return;
      _controllers[key]!.text = (row['url'] ?? url).toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            url.isEmpty
                ? 'Enlace quitado: su botón no se mostrará en la app.'
                : 'Enlace guardado.',
          ),
        ),
      );
    } catch (e) {
      if (mounted) _snack(context, e);
    } finally {
      if (mounted) setState(() => _saving.remove(key));
    }
  }

  Widget _linkField(String audience, String network) {
    final key = _key(audience, network);
    final saving = _saving.contains(key);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: _controllers[key],
              enabled: widget.canEdit,
              decoration: InputDecoration(
                labelText: _networks[network],
                hintText: 'https://',
              ),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: !widget.canEdit || saving
                ? null
                : () => _saveField(audience, network),
            child: saving
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const _Loading(title: 'Cargando redes sociales');

    return _SettingsCard(
      title: 'Redes sociales',
      subtitle: widget.canEdit
          ? 'Enlaces de los botones de TikTok, Facebook e Instagram del menú de la app. Si un campo queda vacío, su botón no se muestra. Es configuración compartida por Prueba y Producción.'
          : 'Solo el super admin puede editar estos enlaces. Aquí se ven los enlaces guardados.',
      children: [
        if (_loadError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              'No se pudieron cargar los enlaces: $_loadError',
              style: TextStyle(color: Colors.red.shade700),
            ),
          ),
        for (final audience in _audiences.entries) ...[
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 8),
            child: Text(
              audience.value,
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
          for (final network in _networks.keys)
            _linkField(audience.key, network),
        ],
      ],
    );
  }
}
