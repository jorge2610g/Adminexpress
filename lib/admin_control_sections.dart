import 'dart:async';

import 'package:flutter/material.dart';
import 'admin_people_board.dart' show CountTabs;
import 'admin_module_ui.dart' show AdminDialogHeader, AdminMoreOptions, AdminWide, adminTitlePadding;
import 'core/admin_friendly_error.dart';
import 'core/admin_friendly_labels.dart';
import 'core/admin_money.dart';
import 'core/admin_ui.dart';
import 'core/admin_dropdown_field.dart';

import 'core/supabase_client.dart';
import 'core/admin_controls.dart';
import 'admin_environment_store.dart';
import 'admin_services_model.dart' show rideNoDestination, rideNoPrice;
import 'admin_driver_document_requirements.dart';

const Color _blue = Color(0xFF2563EB);
const Color _dark = Color(0xFF0F172A);
const Color _muted = Color(0xFF64748B);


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
    // «Tarifa propuesta por el conductor» sin precio: hay que escribirlo.
    final needsFare = ride['pricing_mode'] == 'driver_offer' && ride['proposed_fare'] == null;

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
                if (needsFare)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text('Este viaje todavía no tiene precio: escribe la tarifa.'),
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
                  onChanged: (_) => setLocal(() {}),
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
              onPressed: driverId == null || (needsFare && !((_num(fare.text) ?? 0) > 0))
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
                        (row['destination_address'] ??
                                (row['pricing_mode'] == 'agreed' ? rideNoDestination : 'Destino'))
                            .toString(),
                      ),
                  subtitle:
                      (row['passenger_name'] ?? 'Pasajero').toString() +
                      ' · ' +
                      (row['proposed_fare'] == null
                          ? rideNoPrice(mode: row['pricing_mode'])
                          : adminMoney(row['proposed_fare'], row['currency']?.toString())),
                  // Un viaje sin destino solo lo acepta un conductor.
                  onAssign: row['pricing_mode'] == 'agreed' ? null : () => _assignRide(row, data.drivers),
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
                    style: TextStyle(fontWeight: FontWeight.w800),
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
                      style: const TextStyle(fontWeight: FontWeight.w800),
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
                    'el frente, reverso y la foto de perfil de un conductor, '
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
                        fontWeight: FontWeight.w800,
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
                            fontWeight: FontWeight.w800,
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


Future<bool> showAdminZonePaymentMethodsEditor(
  BuildContext context,
  Map<String, dynamic> zone, {
  String channel = 'production',
}) async {
  final environment = AdminEnvironmentStore(channel);
  final zoneId = zone['id']?.toString();
  if (zoneId == null || zoneId.isEmpty) return false;

  // Lo que ya quedó guardado, para contarlo si algo falla a mitad.
  final done = <String>[];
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
          titlePadding: adminTitlePadding(context), title: AdminDialogHeader(
            child: Text('Métodos de pago · ' + (zone['name'] ?? 'Zona').toString()),
          ),
          content: SizedBox(
            width: 640,
            child: SingleChildScrollView(
              child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _AdminPaymentNotice(
                  text:
                      'Puedes habilitar varios métodos en una misma zona y decidir si cada uno se usa en Viajes, Delivery, Suscripciones y/o Billetera. “Principal” mantiene compatibilidad con la app móvil publicada.',
                ),
                const SizedBox(height: 12),
                for (var index = 0; index < catalog.length; index++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Builder(builder: (context) {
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
                              controlAffinity: ListTileControlAffinity.leading,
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
                                  fontWeight: FontWeight.w800,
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
                    }),
                  ),
                // Lo que la maqueta no dibuja: encender o apagar cada método elegido.
                AdminMoreOptions([
                  for (final provider in catalog)
                    if (state[provider['provider_key']?.toString() ?? '']?['selected'] == true)
                      AdminWide(AdminSwitchTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('${provider['display_name'] ?? provider['provider_key']} activo'),
                        value: state[provider['provider_key'].toString()]!['enabled'] == true,
                        onChanged: (value) =>
                            setLocal(() => state[provider['provider_key'].toString()]!['enabled'] = value),
                      )),
                ]),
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
      done.add('${entry.key}');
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
      done.add('$key (quitado)');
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
    if (done.isEmpty) {
      if (context.mounted) _snack(context, e);
      return false;
    }
    // Se guardó una parte: quien llama vuelve a leer del servidor.
    if (context.mounted) _snack(context, 'Se guardó solo una parte (${done.join(', ')}). Revisa los métodos. ${friendlyError(e)}');
    return true;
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
            fontWeight: FontWeight.w800,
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

class _NumberField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final ValueChanged<String>? onChanged;

  const _NumberField({
    required this.controller,
    required this.label,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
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
    final narrow = MediaQuery.sizeOf(context).width < 700;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: EdgeInsets.all(narrow ? 13 : 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(narrow ? 16 : 18),
        border: Border.all(color: const Color(0xFFDDE6F0)),
      ),
      child: Material(type: MaterialType.transparency, child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: _dark)),
          if (subtitle != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(subtitle!, style: const TextStyle(color: _muted, fontSize: 12.5, height: 1.35)),
            ),
          const Divider(height: 20),
          ...children,
        ],
      )),
    );
  }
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
  final VoidCallback? onAssign;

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
          fontWeight: FontWeight.w800,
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
            fontWeight: FontWeight.w800,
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

typedef AdminSocialLinksLoader = Future<Map<String, dynamic>> Function(String? zoneId);

/// [url] nulo: usar lo del nivel de arriba. Vacío: no mostrar ese botón ahí.
typedef AdminSocialLinksSaver = Future<void> Function(
    String audience, String network, String? url, String? countryCode, String? zoneId);

/// Redes sociales del menú de la app (pasajero y conductor): generales, por país o por ciudad.
///
/// Gana la ciudad, luego el país, luego lo general; se decide red por red. La ciudad es la
/// elegida arriba en el panel. Vale igual para Prueba y Producción: no usa AdminEnvironmentStore.
/// Solo el super admin edita (RPC admin_app_social_links_save_v1). Los demás ven los enlaces
/// en solo lectura.
class AdminSocialLinksSettingsCard extends StatefulWidget {
  final bool canEdit;
  final String? zoneId;
  final AdminSocialLinksLoader? loader;
  final AdminSocialLinksSaver? saver;

  const AdminSocialLinksSettingsCard(
      {super.key, required this.canEdit, this.zoneId, this.loader, this.saver, this.zoneOnly = false});

  /// Operador de zona: no cambia las redes del país ni las generales.
  final bool zoneOnly;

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

  /// De lo más específico a lo general.
  static const _levels = ['zone', 'country', 'general'];

  final Map<String, TextEditingController> _controllers = {};
  final Set<String> _saving = <String>{};

  /// Enlaces guardados por nivel, público y red. Sin entrada: ese nivel no dice nada.
  Map<String, String> _saved = {};
  Map<String, dynamic> _scope = const {};
  late String _level = widget.zoneId == null ? 'general' : 'zone';
  bool _loading = true;
  String? _loadError;

  static String _key(String audience, String network) =>
      '$audience:$network';

  String get _country => '${_scope['country_name'] ?? 'el país'}';
  String get _zone => '${_scope['zone_name'] ?? 'la ciudad'}';

  String _place(String level) => switch (level) { 'zone' => _zone, 'country' => _country, _ => 'general' };

  List<String> get _available => widget.zoneOnly
      ? const ['zone']
      : [
          if (_scope['zone_id'] != null) 'zone',
          if (_scope['country_code'] != null) 'country',
          'general',
        ];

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
  void didUpdateWidget(covariant AdminSocialLinksSettingsCard old) {
    super.didUpdateWidget(old);
    if (old.zoneId == widget.zoneId) return;
    _level = widget.zoneId == null ? 'general' : 'zone';
    _load();
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  static Future<Map<String, dynamic>> _remote(String? zoneId) async =>
      _map(await supabase.rpc('admin_app_social_links_scope_v1', params: {'p_zone_id': zoneId}));

  static Future<void> _remoteSave(
          String audience, String network, String? url, String? countryCode, String? zoneId) =>
      supabase.rpc(
        'admin_app_social_links_save_v1',
        params: {
          'p_audience': audience,
          'p_network': network,
          'p_url': url,
          'p_country_code': countryCode,
          'p_zone_id': zoneId,
        },
      );

  Future<void> _load() async {
    final zoneId = widget.zoneId;
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final data = await (widget.loader ?? _remote)(zoneId);
      // Si mientras tanto se eligió otra ciudad, manda la última.
      if (!mounted || zoneId != widget.zoneId) return;
      _scope = data;
      _saved = {
        for (final row in _list(data['links']))
          '${row['level']}:${_key('${row['audience']}', '${row['network']}')}': '${row['url'] ?? ''}',
      };
      if (!_available.contains(_level)) _level = _available.first;
      _fill();
    } catch (e) {
      if (mounted && zoneId == widget.zoneId) _loadError = friendlyError(e);
    } finally {
      if (mounted && zoneId == widget.zoneId) setState(() => _loading = false);
    }
  }

  void _fill() {
    for (final entry in _controllers.entries) {
      entry.value.text = _saved['$_level:${entry.key}'] ?? '';
    }
  }

  /// Lo que se vería sin lo de este nivel: enlace ('' si nada) y de dónde sale.
  (String, String) _above(String key) {
    for (final level in _levels.skip(_levels.indexOf(_level) + 1)) {
      final url = _saved['$level:$key'];
      if (url != null) return (url, level);
    }
    return ('', 'general');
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

  Future<void> _save(String audience, String network, String? url) async {
    final key = _key(audience, network);
    final level = _level;
    final saved = '$level:$key';
    final problem = _validate(url ?? '');
    if (problem != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(problem)));
      return;
    }
    setState(() => _saving.add(key));
    try {
      await (widget.saver ?? _remoteSave)(
        audience,
        network,
        url,
        level == 'country' ? '${_scope['country_code']}' : null,
        level == 'zone' ? '${_scope['zone_id']}' : null,
      );
      if (!mounted) return;
      if (url == null) {
        _saved.remove(saved);
      } else {
        _saved[saved] = url;
      }
      if (_level == level) _controllers[key]!.text = url ?? '';
      final above = _above(key);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            url == null
                ? above.$1.isEmpty
                    ? 'Enlace quitado: su botón no se mostrará en ${_place(level)}.'
                    : 'Listo: en ${_place(level)} se ve el enlace ${_from(above.$2)}.'
                : url.isEmpty
                    ? level == 'general'
                        ? 'Enlace quitado: su botón no se mostrará en la app.'
                        : 'Su botón no se mostrará en ${_place(level)}.'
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

  String _from(String level) => level == 'general' ? 'general' : 'de ${_place(level)}';

  Widget _linkField(String audience, String network) {
    final key = _key(audience, network);
    final saving = _saving.contains(key);
    final scoped = _level != 'general';
    final own = _saved['$_level:$key'];
    final hidden = scoped && own == '';
    final (aboveUrl, aboveLevel) = _above(key);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                key: ValueKey('social-$key'),
                controller: _controllers[key],
                enabled: widget.canEdit && !hidden,
                decoration: InputDecoration(
                  labelText: _networks[network],
                  hintText: 'https://',
                ),
              ),
            ),
            const SizedBox(width: 8),
            AdminSmallButtons(child: FilledButton(
              key: ValueKey('social-save-$key'),
              onPressed: !widget.canEdit || saving || hidden
                  ? null
                  : () {
                      final url = _controllers[key]!.text.trim();
                      _save(audience, network, scoped && url.isEmpty ? null : url);
                    },
              child: saving
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Guardar'),
            )),
          ],
        ),
        if (scoped) ...[
          if (own == null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                aboveUrl.isEmpty
                    ? 'Sin enlace: el botón no se muestra.'
                    : 'Se ve el ${_from(aboveLevel)}: $aboveUrl',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _muted, fontSize: 12.5),
              ),
            ),
          if (hidden || aboveUrl.isNotEmpty)
            CheckboxListTile(
              key: ValueKey('social-hide-$key'),
              value: hidden,
              dense: true,
              contentPadding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text('No mostrar ${_networks[network]} en ${_place(_level)}'),
              onChanged: !widget.canEdit || saving
                  ? null
                  : (value) => _save(audience, network, value == true ? '' : null),
            ),
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Va dentro de una página que ya se desplaza: aquí no sirve _Loading, que es otra lista.
    if (_loading) return const _SettingsCard(title: 'Redes sociales', children: [LinearProgressIndicator()]);

    return _SettingsCard(
      title: 'Redes sociales',
      subtitle: [
        if (!widget.canEdit) 'Solo el super admin puede editar estos enlaces.',
        'Botones de TikTok, Facebook e Instagram del menú de la app. Gana el enlace de la ciudad, luego el del país y luego el general.',
        if (widget.zoneId == null) 'Elige una ciudad arriba para poner los suyos.',
        'Vale igual para Prueba y Producción.',
      ].join(' '),
      children: [
        if (_loadError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              'No se pudieron cargar los enlaces: $_loadError',
              style: TextStyle(color: Colors.red.shade700),
            ),
          )
        else ...[
          if (_available.length > 1)
            CountTabs(
              tabs: [
                for (final level in _available)
                  (level, switch (level) { 'zone' => _zone, 'country' => 'Todo $_country', _ => 'General' }, null),
              ],
              value: _level,
              onChanged: (level) => setState(() {
                _level = level;
                _fill();
              }),
            ),
          for (final audience in _audiences.entries) ...[
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 8),
              child: Text(
                audience.value,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            for (final network in _networks.keys)
              _linkField(audience.key, network),
          ],
        ],
      ],
    );
  }
}
