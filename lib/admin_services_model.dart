import 'package:flutter/material.dart';

import 'core/admin_friendly_labels.dart';
import 'core/admin_money.dart';
import 'core/admin_zone_clock.dart';

// Reglas de «Pedidos y viajes»: qué dice cada estado, en qué lista va y qué botones tiene.
// Los datos y los permisos («can») los decide el servidor; aquí solo se les pone nombre.

const Color svBlue = Color(0xFF2563EB);
const Color svAmber = Color(0xFFB54708);
const Color svPurple = Color(0xFF7C3AED);
const Color svGreen = Color(0xFF14804A);
const Color svRed = Color(0xFFD92D20);
const Color svGray = Color(0xFF64748B);
const Color svInk = Color(0xFF0F172A);

class ServiceKind {
  final String name;
  final IconData icon;
  final Color color;
  const ServiceKind(this.name, this.icon, this.color);
}

const Map<String, ServiceKind> serviceKinds = {
  'viaje': ServiceKind('Viaje', Icons.local_taxi_rounded, svBlue),
  'envio': ServiceKind('Envío', Icons.inventory_2_outlined, svPurple),
  'rest': ServiceKind('Restaurante', Icons.restaurant_rounded, Color(0xFFC2410C)),
  'super': ServiceKind('Súper', Icons.shopping_cart_outlined, svGreen),
};

typedef ServiceRow = Map<String, dynamic>;

String svText(Object? value) => value?.toString().trim() ?? '';

ServiceKind serviceKindOf(ServiceRow p) => serviceKinds[p['service']] ?? serviceKinds['viaje']!;
bool serviceIsRide(ServiceRow p) => p['service'] == 'viaje';
bool serviceHasMerchant(ServiceRow p) => p['kind'] == 'order';
String serviceWho(ServiceRow p) => serviceIsRide(p) ? 'conductor' : 'repartidor';
String serviceWhoTitle(ServiceRow p) => serviceIsRide(p) ? 'Conductor' : 'Repartidor';
String serviceNoun(ServiceRow p) => serviceIsRide(p) ? 'viaje' : p['service'] == 'envio' ? 'envío' : 'pedido';
String serviceMoney(ServiceRow p, [Object? value]) {
  final amount = value ?? p['total'];
  // Un viaje puede no tener precio: se dice con palabras, nunca «0» ni un guion.
  if (amount == null && p['kind'] == 'ride') {
    return rideNoPrice(
        mode: serviceIsAgreed(p) ? 'agreed' : 'driver_offer', open: const {'busca', 'prog'}.contains(p['state']));
  }
  return adminMoney(amount, svText(p['currency']));
}

const rideNoDestination = 'Sin destino';

/// Texto en lugar del precio de un viaje que no lo tiene: `agreed` nunca lo tiene;
/// `driver_offer` no lo tiene hasta que se acepta una oferta.
String rideNoPrice({Object? mode, bool open = true}) => switch (mode) {
      'agreed' => 'Precio acordado entre ellos',
      'driver_offer' when open => 'Sin precio todavía',
      _ => 'Sin precio',
    };

/// Viaje «Sin destino». La lista del servidor no manda la forma de pedir: se
/// reconoce porque es el único viaje que llega sin destino.
bool serviceIsAgreed(ServiceRow p) =>
    p['pricing_mode'] == 'agreed' || (p['kind'] == 'ride' && p.containsKey('destination') && svText(p['destination']).isEmpty);

/// «Tarifa propuesta por el conductor» sin oferta aceptada: asignarlo a mano exige la tarifa.
bool serviceNeedsFare(ServiceRow p) => p['kind'] == 'ride' && p['total'] == null && !serviceIsAgreed(p);
bool serviceCan(ServiceRow p, String action) => p['can'] is List && (p['can'] as List).contains(action);

String serviceFrom(ServiceRow p) => serviceHasMerchant(p) && svText(p['merchant_name']).isNotEmpty
    ? svText(p['merchant_name'])
    : friendlyAddress(svText(p['origin']));
String serviceTo(ServiceRow p) => serviceIsAgreed(p) ? rideNoDestination : friendlyAddress(svText(p['destination']));

(String, Color) serviceState(ServiceRow p) {
  final ride = serviceIsRide(p);
  return switch (p['state']) {
    'nuevo' => ('Espera al local', svAmber),
    'pago' => ('Esperando pago', svAmber),
    'prep' => ('En preparación', svBlue),
    'busca' => ('Buscando ${serviceWho(p)}', svAmber),
    'prog' => ('Programado', svPurple),
    'asig' => (ride ? 'Conductor en camino' : p['service'] == 'envio' ? 'Va a retirar' : 'Va al local', svPurple),
    'curso' => (ride ? 'En viaje' : 'En camino al cliente', svBlue),
    'fin' => (ride ? 'Completado' : 'Entregado', svGreen),
    _ => ('Cancelado', svRed),
  };
}

/// Etiqueta del reembolso de un pedido cancelado; null si no hay nada que devolver.
(String, Color)? serviceRefund(ServiceRow p) => switch (p['refund']) {
      'refunded' => ('Reembolsado', svGreen),
      'none' => ('Sin reembolso', svAmber),
      'failed' => ('Reembolso con problema', svRed),
      'manual' => ('Devolver a mano', svAmber),
      'processing' => ('Reembolso en proceso', svBlue),
      'pending' => ('Reembolso por decidir', svRed),
      _ => null,
    };

const serviceTabs = ['Por atender', 'Buscando', 'En curso', 'Programados', 'Terminados', 'Cancelados', 'Todos'];
const serviceDatedTabs = {'Terminados', 'Cancelados', 'Todos'};

bool serviceInTab(ServiceRow p, String tab) => switch (tab) {
      'Por atender' => svText(p['alert']).isNotEmpty,
      'Buscando' => p['state'] == 'busca',
      'En curso' => const {'nuevo', 'pago', 'prep', 'asig', 'curso'}.contains(p['state']),
      'Programados' => p['state'] == 'prog',
      'Terminados' => p['state'] == 'fin',
      'Cancelados' => p['state'] == 'canc',
      _ => true,
    };

bool serviceMatches(ServiceRow p, String query) {
  final q = query.trim().toLowerCase().replaceAll('#', '');
  if (q.isEmpty) return true;
  final digits = q.replaceAll(RegExp(r'\D'), '');
  final phones = '${svText(p['customer_phone'])} ${svText(p['driver_phone'])}'.replaceAll(RegExp(r'\D'), '');
  return (digits.length >= 4 && phones.contains(digits)) ||
      [
        p['id'], p['ref'], p['customer_name'], p['merchant_name'], p['driver_name'], p['origin'], p['destination'],
      ].map(svText).join(' ').toLowerCase().contains(q);
}

class ServiceButton {
  final String action;
  final IconData icon;
  final String label;
  final bool primary;
  final bool danger;
  const ServiceButton(this.action, this.icon, this.label, {this.primary = false, this.danger = false});
}

/// Botones en el orden de la maqueta, solo los que el servidor permite.
List<ServiceButton> serviceButtons(ServiceRow p) {
  final ride = serviceIsRide(p);
  return [
    const ServiceButton('accept', Icons.check_circle_outline_rounded, 'Aceptar por el local', primary: true),
    const ServiceButton('ready', Icons.delivery_dining_rounded, 'Listo · buscar repartidor', primary: true),
    const ServiceButton('assign', Icons.person_add_alt_1_rounded, 'Asignar a mano', primary: true),
    ServiceButton('start', ride ? Icons.play_arrow_rounded : Icons.inventory_2_outlined,
        ride ? 'Iniciar viaje' : 'Marcar retirado', primary: true),
    ServiceButton('complete', Icons.flag_rounded, ride ? 'Completar viaje' : 'Marcar entregado', primary: true),
    const ServiceButton('reassign', Icons.swap_horiz_rounded, 'Reasignar'),
    const ServiceButton('release', Icons.replay_rounded, 'Liberar'),
    const ServiceButton('refund', Icons.payments_outlined, 'Reembolsar ahora', primary: true),
    const ServiceButton('refund_done', Icons.payments_outlined, 'Ya se devolvió', primary: true),
    const ServiceButton('cancel', Icons.cancel_outlined, 'Cancelar', danger: true),
    // Un viaje sin destino no se asigna a mano: el servidor solo deja que lo acepte un conductor.
  ].where((b) => serviceCan(p, b.action) && !(b.action == 'assign' && serviceIsAgreed(p))).toList();
}

const _rideSteps = [('Pedido', <String>[]), ('Buscando', ['busca', 'prog']), ('Asignado', ['asig']), ('En viaje', ['curso']), ('Completado', ['fin'])];
const _parcelSteps = [('Pedido', <String>[]), ('Buscando', ['busca', 'prog']), ('Asignado', ['asig']), ('Retirado', ['curso']), ('Entregado', ['fin'])];
const _orderSteps = [('Pedido', ['nuevo', 'pago']), ('Preparando', ['prep']), ('Buscando', ['busca']), ('Asignado', ['asig']), ('Retirado', ['curso']), ('Entregado', ['fin'])];

/// Pasos del servicio y en cuál está; vacío si se canceló.
(List<String>, int) serviceSteps(ServiceRow p) {
  if (p['state'] == 'canc') return (const [], -1);
  final steps = serviceHasMerchant(p) ? _orderSteps : serviceIsRide(p) ? _rideSteps : _parcelSteps;
  return (steps.map((s) => s.$1).toList(), steps.indexWhere((s) => s.$2.contains(p['state'])));
}

/// Llevan fotos de recogida y de entrega los envíos (de empresa, de la app o repartidor que
/// pide un restaurante) y los pedidos de restaurante y súper con repartidor. En un pedido
/// sin repartidor el servidor no devuelve nada.
bool serviceMayHavePhotos(ServiceRow p) =>
    serviceHasMerchant(p) || (p['kind'] == 'ride' && p['service'] == 'envio');

/// Qué se dice de una etapa (`pickup` o `delivery`) sin foto.
String servicePhotoMissing(ServiceRow p, String stage, String skipReason) {
  if (skipReason.isNotEmpty) return 'No se pudo tomar: $skipReason';
  final passed = stage == 'pickup' ? const {'curso', 'fin', 'canc'} : const {'fin', 'canc'};
  return passed.contains(p['state']) ? 'No se tomó' : 'Todavía no';
}

/// Fecha con el reloj de la ciudad.
DateTime? serviceDate(Object? raw) => zoneParse(raw);

String serviceClock(DateTime at, [DateTime? now]) {
  String two(int n) => n.toString().padLeft(2, '0');
  final n = now ?? zoneNow();
  final hour = '${two(at.hour)}:${two(at.minute)}';
  final today = at.year == n.year && at.month == n.month && at.day == n.day;
  return today ? hour : '${two(at.day)}/${two(at.month)} $hour';
}

/// «Hoy 09:40», «Ayer 19:20» o «22/12 18:02».
String serviceDayClock(DateTime at, [DateTime? now]) {
  final n = now ?? zoneNow(), text = serviceClock(at, n);
  if (text.length == 5) return 'Hoy $text';
  final y = DateTime(n.year, n.month, n.day - 1);
  if (at.year == y.year && at.month == y.month && at.day == y.day) return 'Ayer ${text.substring(text.length - 5)}';
  return text;
}

/// «hace 6 min» en lo que está abierto; fecha y hora en lo programado y en lo cerrado.
String serviceWhen(ServiceRow p, [DateTime? now]) {
  final n = now ?? zoneNow();
  if (p['state'] == 'prog') {
    final at = serviceDate(p['scheduled_for']);
    if (at == null) return '';
    final text = serviceClock(at, n);
    return text.length == 5 ? 'Hoy $text' : text;
  }
  final at = serviceDate(p['since']) ?? serviceDate(p['created_at']);
  if (at == null) return '';
  if (p['state'] == 'fin' || p['state'] == 'canc') return serviceClock(at, n);
  final minutes = n.difference(at).inMinutes;
  if (minutes < 1) return 'ahora';
  if (minutes < 60) return 'hace $minutes min';
  if (minutes < 60 * 24) return 'hace ${minutes ~/ 60} h${minutes % 60 == 0 ? '' : ' ${minutes % 60} min'}';
  return 'hace ${minutes ~/ (60 * 24)} d';
}

// Un viaje sin destino no tiene forma ni estado de pago.
String servicePay(ServiceRow p) => serviceIsAgreed(p) ? '' : friendlyPaymentMethod(svText(p['payment_method']));
bool servicePaidOnline(ServiceRow p) => p['payment_status'] == 'paid' && p['payment_method'] != 'cash';

String servicePayStatus(ServiceRow p) {
  if (serviceIsAgreed(p)) return '';
  if (p['state'] == 'canc' && p['payment_status'] != 'paid' && p['payment_status'] != 'refunded') return 'Sin cobro';
  if (p['payment_method'] == 'wallet' && p['payment_status'] == 'pending') return 'Reservado';
  return friendlyStatus(svText(p['payment_status']));
}

String serviceDetail(ServiceRow p) =>
    p['kind'] == 'ride' ? friendlyService(svText(p['detail'])) : friendlyPackage(svText(p['detail']));

String serviceCancelledBy(ServiceRow p) => switch (p['cancelled_by']) {
      'merchant' => svText(p['merchant_name']).isEmpty ? 'el local' : svText(p['merchant_name']),
      'admin' => 'el administrador',
      'customer' => 'el cliente',
      'system' => 'el sistema',
      _ => '',
    };

String servicesCsv(List<ServiceRow> rows) {
  String cell(Object? v) {
    final text = svText(v).replaceAll('"', '""');
    // Un nombre que empieza con «=» o «@» no debe ejecutarse como fórmula al abrir la planilla.
    return text.startsWith(RegExp('[=@]')) ? '"\'$text"' : '"$text"';
  }
  final lines = [
    ['Número', 'Servicio', 'Estado', 'Creado', 'Local', 'Origen', 'Destino', 'Cliente', 'Teléfono', 'Conductor o repartidor', 'Total', 'Moneda', 'Forma de pago', 'Estado del pago', 'Reembolso', 'Motivo'],
    for (final p in rows)
      [
        svText(p['ref']), serviceKindOf(p).name, serviceState(p).$1, serviceDate(p['created_at'])?.toString().split('.').first,
        p['merchant_name'], friendlyAddress(svText(p['origin'])), serviceTo(p), p['customer_name'], p['customer_phone'], p['driver_name'],
        p['total'] ?? (p['kind'] == 'ride' ? serviceMoney(p) : null), p['currency'], servicePay(p), servicePayStatus(p), serviceRefund(p)?.$1, p['reason'],
      ],
  ];
  return '\uFEFF${lines.map((l) => l.map(cell).join(';')).join('\r\n')}';
}

/// Solo se pide el PIN cuando todavía sirve: antes de abordar, o hasta entregar el pedido.
bool serviceMayHavePin(ServiceRow p) => p['kind'] == 'order'
    ? const {'asig', 'curso'}.contains(p['state'])
    : serviceIsRide(p) && p['state'] == 'asig' && !serviceIsAgreed(p);
