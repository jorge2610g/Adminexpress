import 'package:flutter/material.dart';

import 'admin_people_board.dart';
import 'admin_services_dialogs.dart';
import 'admin_services_model.dart';
import 'core/admin_money.dart';
import 'core/supabase_client.dart';

// Conductores: quién está, qué hace ahora y qué le impide trabajar. Todo lo calcula el servidor.

// La primera es la que se abre: al entrar no se cargan todos (propietario, 2026-12-24).
const driverTabs = [
  ('por_aprobar', 'Por aprobar'),
  ('activos', 'Activos'),
  ('conectados', 'Conectados'),
  ('problema', 'Con un problema'),
  ('suspendidos', 'Suspendidos'),
  ('rechazados', 'Rechazados'),
  ('modo_pasajero', 'Modo pasajero'),
  ('todos', 'Todos'),
];

const _issueNames = <String, String>{
  'cuenta': 'Cuenta suspendida',
  'sancion': 'Sancionado',
  'documento_vencido': 'Documento vencido',
  'documento': 'Ver documento',
  'deuda': 'Deuda sobre el tope',
  'plan': 'Sin plan vigente',
  'saldo': 'Precio fijo en pausa por saldo',
  'sin_servicios': 'Sin servicios',
  'sin_avisos': 'Sin avisos',
  'sin_documentos': 'Sin documentos',
  'documento_rechazado': 'Documento rechazado',
  'por_revisar': 'Listo para revisar',
  'foto_pedida': 'Falta que mande una foto',
};

String driverIssueName(String key) => _issueNames[key] ?? key;
Color driverIssueColor(String key) => key == 'por_revisar' ? svBlue : key == 'sancion' || key == 'cuenta' || key == 'foto_pedida' ? svRed : svAmber;
List<String> driverIssues(Map row) => [for (final i in (row['issues'] as List? ?? const [])) '$i'];

/// Lo que está haciendo ahora; si no está conectado, el estado de su cuenta.
/// Con una foto pedida no está «Libre»: no puede recibir solicitudes.
(String, Color) driverNow(Map row) => switch (row['now_state']) {
      'libre' || '' || null when driverIssues(row).contains('foto_pedida') && row['approval_status'] == 'approved' =>
        (driverIssueName('foto_pedida'), svRed),
      'libre' => ('Libre', svGreen),
      'viaje' => ('En viaje', svBlue),
      'envio' => ('En envío', svPurple),
      'local' => ('Con un pedido', svPurple),
      'ocupado' => ('Ocupado', svBlue),
      _ => switch (row['approval_status']) {
          'pending' => ('Pendiente', svAmber),
          'suspended' => ('Suspendido', svRed),
          'rejected' => ('Rechazado', svRed),
          _ when row['active_mode'] == 'passenger' => ('Modo pasajero', svGray),
          _ => ('Desconectado', svGray),
        },
    };

Color? driverDot(Map row) => row['approval_status'] == 'approved' && svText(row['now_state']).isNotEmpty ? driverNow(row).$2 : null;

String driverVehicleName(Object? type) => switch (svText(type)) {
      'motorcycle' || 'moto' => 'Moto',
      'car' || 'auto' => 'Auto',
      'xl' => 'XL',
      '' => 'Sin vehículo',
      _ => 'Vehículo',
    };

String driverVehicle(Map row) =>
    [driverVehicleName(row['vehicle_type']), svText(row['vehicle']), svText(row['plate'])].where((e) => e.isNotEmpty).join(' · ');

const driverServiceNames = <String, (String, IconData, Color)>{
  'ride': ('Viajes', Icons.local_taxi_rounded, svBlue),
  'parcel': ('Envíos', Icons.inventory_2_outlined, svPurple),
  'market': ('Pedidos de locales', Icons.storefront_rounded, Color(0xFFC2410C)),
};

/// Tiempo que le queda al plan, en días u horas.
String driverPlanLeft(Object? expires, [DateTime? now]) {
  final at = DateTime.tryParse(svText(expires));
  if (at == null) return '';
  final left = at.difference(now ?? DateTime.now());
  if (left.isNegative) return 'Vencido';
  if (left.inHours >= 24) return 'vence en ${left.inDays} ${left.inDays == 1 ? 'día' : 'días'}';
  return left.inHours < 1 ? 'vence en menos de 1 h' : 'vence en ${left.inHours} h';
}

String driverLastSeen(Map row) {
  final at = serviceDate(row['location_updated_at']);
  return at == null ? 'Sin ubicación todavía' : 'Última vez ${serviceClock(at)}';
}

class AdminDriversBoard extends StatelessWidget {
  final String channel;
  final String zoneId;
  final String zoneName;
  final String initialTab;
  final int revision;
  final bool showMoney;
  final bool Function(String permission) can;
  final Future<void> Function(String id) onOpen;
  final Future<void> Function(String id, String status) onStatus;
  final VoidCallback? onSettings;
  final VoidCallback? onCreate;
  final Future<void> Function()? onExport;
  final PeopleLoader? loader;

  const AdminDriversBoard({
    super.key,
    required this.channel,
    required this.zoneId,
    required this.zoneName,
    this.initialTab = 'por_aprobar',
    required this.revision,
    required this.showMoney,
    required this.can,
    required this.onOpen,
    required this.onStatus,
    this.onSettings,
    this.onCreate,
    this.onExport,
    this.loader,
  });

  Future<Map<String, dynamic>> _load(String search, String tab, int limit, int offset) async =>
      Map<String, dynamic>.from(await supabase.rpc('admin_drivers_board_v1', params: {
        'p_channel': channel, 'p_zone_id': zoneId, 'p_search': search.isEmpty ? null : search, 'p_tab': tab, 'p_limit': limit, 'p_offset': offset,
      }) as Map);

  Widget _services(ServiceRow r) {
    final keys = (r['services'] as List? ?? const []).where(driverServiceNames.containsKey).toList();
    if (keys.isEmpty) return const Text('Ninguno', style: TextStyle(fontSize: 12, color: svGray));
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (final k in keys)
        Padding(padding: const EdgeInsets.only(right: 4),
            child: Tooltip(message: driverServiceNames[k]!.$1, child: Icon(driverServiceNames[k]!.$2, size: 18, color: driverServiceNames[k]!.$3))),
    ]);
  }

  Widget _issue(ServiceRow r) {
    final list = driverIssues(r);
    final at = serviceDate(r['location_updated_at']);
    return list.isEmpty
        ? Text(svText(r['now_state']).isNotEmpty ? 'Ahora' : at == null ? 'Nunca' : serviceClock(at),
            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: svGray))
        : Tooltip(
            message: list.map(driverIssueName).join(' · '),
            child: SvChip('${driverIssueName(list.first)}${list.length > 1 ? ' +${list.length - 1}' : ''}', driverIssueColor(list.first)));
  }

  Widget _balance(ServiceRow r, Map<String, dynamic> data) => Text(adminMoney(r['balance'], svText(data['currency_code'])),
      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: (num.tryParse(svText(r['balance'])) ?? 0) < 0 ? svRed : svInk));

  /// El punto es gris cuando no está conectado.
  static Color _dot(Map row) => driverDot(row) ?? const Color(0xFFCBD5E1);

  /// «Semanal» (el nombre del plan sin repetir «Plan»).
  static String _plan(Map row) => svText(row['plan']).replaceFirst(RegExp(r'^Plan\s+', caseSensitive: false), '');

  /// «4 días» o «vence hoy».
  static String _planLeft(Map row) {
    final at = DateTime.tryParse(svText(row['plan_expires_at']))?.toLocal();
    if (at == null) return '';
    final now = DateTime.now();
    if (at.isBefore(now)) return 'Vencido';
    if (at.difference(now).inHours >= 24) {
      final days = at.difference(now).inDays;
      return '$days ${days == 1 ? 'día' : 'días'}';
    }
    return at.day == now.day ? 'vence hoy' : driverPlanLeft(row['plan_expires_at']);
  }

  static Widget _bold(String text) => Text(text, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: svInk));

  Widget _narrow(ServiceRow r, Map<String, dynamic> data) {
    final (now, color) = driverNow(r);
    final money = data['money'] == true, plan = _plan(r);
    return PersonName(name: _name(r), detail: driverVehicle(r), dot: _dot(r), below: [
      Wrap(spacing: 14, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        SvChip(now, color),
        PeoplePair('Nota', RatingText(r['rating'], strong: true, none: r['completed_trips'] == 0)),
        if (money) ...[
          PeoplePair('Plan', Row(mainAxisSize: MainAxisSize.min, children: [
            _bold(plan.isEmpty ? '—' : plan),
            if (plan.isNotEmpty)
              Padding(padding: const EdgeInsets.only(left: 5),
                  child: Text(_planLeft(r), style: const TextStyle(fontSize: 11.5, color: svGray, fontWeight: FontWeight.w600))),
          ])),
          PeoplePair('Saldo', _balance(r, data)),
        ],
        if (driverIssues(r).isNotEmpty) _issue(r),
      ]),
    ]);
  }

  static String _name(Map r) => svText(r['full_name']).isEmpty ? 'Sin nombre' : svText(r['full_name']);

  List<PeopleAction> _actions(BuildContext context, ServiceRow r) {
    final id = svText(r['user_id']), status = svText(r['approval_status']);
    return [
      PeopleAction(Icons.open_in_new_rounded, 'Abrir ficha', () => onOpen(id)),
      if (status != 'approved' && can('drivers.approve'))
        PeopleAction(status == 'suspended' ? Icons.replay_rounded : Icons.check_rounded, status == 'suspended' ? 'Volver a activar' : 'Aprobar', () => onStatus(id, 'approved')),
      if (personPhoneDigits(r['phone']).isNotEmpty) PeopleAction(Icons.chat_outlined, 'WhatsApp', () => openPersonWhatsApp(r['phone'])),
      if (status != 'pending' && can('drivers.suspend')) PeopleAction(Icons.schedule_rounded, 'Pasar a pendiente', () => onStatus(id, 'pending')),
      if (status == 'pending' && can('drivers.reject'))
        PeopleAction(Icons.close_rounded, 'Rechazar', () => confirmDriverStatus(context, _name(r), 'rejected', () => onStatus(id, 'rejected')), danger: true),
      if (status == 'approved' && can('drivers.suspend'))
        PeopleAction(Icons.block_rounded, 'Suspender', () => confirmDriverStatus(context, _name(r), 'suspended', () => onStatus(id, 'suspended')), danger: true),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return AdminPeopleBoard(
      title: '',
      subtitle: (d) => '${d['counts']?['todos'] ?? 0} en $zoneName · ${d['counts']?['conectados'] ?? 0} conectados ahora',
      headerActions: [
        if (onSettings != null) OutlinedButton.icon(onPressed: onSettings, icon: const Icon(Icons.tune_rounded, size: 18), label: const Text('Ajustes')),
        if (onCreate != null) FilledButton.icon(onPressed: onCreate, icon: const Icon(Icons.person_add_alt_1, size: 18), label: const Text('Crear cuenta')),
      ],
      searchHint: 'Buscar por nombre, teléfono, correo o placa',
      tabs: driverTabs,
      searchTab: 'todos',
      empty: 'No hay conductores en esta lista.',
      emptyIcon: Icons.drive_eta_rounded,
      loader: loader ?? _load,
      revision: revision,
      initialTab: initialTab,
      onOpen: (r) => onOpen(svText(r['user_id'])),
      onExport: onExport,
      actions: (r) => _actions(context, r),
      narrowRow: _narrow,
      columns: [
        PeopleColumn('Conductor', 0, (r, _) => PersonName(name: _name(r), detail: driverVehicle(r), dot: _dot(r))),
        PeopleColumn('Ahora', 134, (r, _) { final (t, c) = driverNow(r); return SvChip(t, c); }),
        PeopleColumn('Servicios', 100, (r, _) => _services(r)),
        PeopleColumn('Nota', 70, (r, _) => RatingText(r['rating'], none: r['completed_trips'] == 0)),
        if (showMoney) ...[
          PeopleColumn('Plan', 96, (r, _) => svText(r['plan']).isEmpty
              ? const Text('—', style: TextStyle(color: svGray))
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_plan(r), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                  Text(_planLeft(r), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: svGray)),
                ])),
          PeopleColumn('Saldo', 112, _balance),
        ],
        PeopleColumn('Atención', 0, (r, _) => _issue(r)),
      ],
    );
  }
}

/// Pregunta antes de suspender o rechazar.
Future<void> confirmDriverStatus(BuildContext context, String name, String status, Future<void> Function() run) async {
  final suspend = status == 'suspended';
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(suspend ? 'Suspender a $name' : 'Rechazar a $name'),
      content: Text(suspend ? 'No podrá conectarse hasta que lo vuelvas a activar.' : 'Podrá corregir y enviar de nuevo sus documentos.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: svRed),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(suspend ? 'Suspender' : 'Rechazar'),
        ),
      ],
    ),
  );
  if (ok == true) await run();
}

/// Una línea del historial de cambios, en palabras.
String driverLogText(Map row) {
  final d = row['details'] is Map ? row['details'] as Map : const {};
  final photo = switch (svText(d['slot'])) {
    'front' => 'el frente',
    'back' => 'el reverso',
    'selfie' => 'la selfie',
    'profile' => 'la foto de perfil',
    _ => 'una foto',
  };
  final state = switch (svText(d['status'] ?? d['to_status'])) {
    'approved' || 'verified' => 'aprobado',
    'rejected' => 'rechazado',
    'suspended' => 'suspendido',
    'pending' => 'pendiente',
    _ => '',
  };
  final change = switch (svText(d['kind'])) { 'name' => 'nombre', 'phone' => 'teléfono', 'photo' => 'foto', _ => 'perfil' };
  final verb = switch (state) { 'aprobado' => 'Aprobó', 'rechazado' => 'Rechazó', _ => 'Revisó' };
  final text = switch (svText(row['action'])) {
    'set_driver_approval' => state.isEmpty ? 'Cambió su estado' : 'Lo pasó a $state',
    'update_driver_profile' => 'Cambió sus datos',
    'driver_kyc_photo_review' => '$verb $photo del carné',
    'driver_license_photo_review' => '$verb $photo de la licencia',
    'driver_profile_change_approve' => 'Aprobó un cambio de $change',
    'driver_profile_change_reject' => 'Rechazó un cambio de $change',
    'driver_document_part_replaced' => 'Subió $photo de un documento',
    'upsert_driver_document' => state.isEmpty ? 'Actualizó un documento' : 'Dejó un documento $state',
    'driver_activate' => 'Activó el modo conductor',
    'driver_profile_photo_replaced' => 'Cambió la foto de perfil',
    'set_driver_name_from_identity' => 'Puso el nombre que figura en el carné',
    _ => 'Cambio en la ficha',
  };
  final reason = svText(d['reason']);
  return reason.isEmpty ? text : '$text: $reason';
}
