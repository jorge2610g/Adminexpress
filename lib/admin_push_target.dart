import 'package:flutter/foundation.dart';

/// Lo que abre un aviso al tocarlo.
class AdminPushTarget {
  final String kind;
  final String ref;
  final String channel;
  final String? country;
  final String? zoneId;

  const AdminPushTarget({
    required this.kind,
    required this.ref,
    required this.channel,
    this.country,
    this.zoneId,
  });

  static AdminPushTarget? fromData(Map<String, dynamic> data) {
    String read(String key) => data[key]?.toString().trim() ?? '';
    final channel = read('channel');
    if (read('kind').isEmpty || (channel != 'preview' && channel != 'production')) return null;
    return AdminPushTarget(
      kind: read('kind'),
      ref: read('ref'),
      channel: channel,
      country: read('country').isEmpty ? null : read('country'),
      zoneId: read('zone_id').isEmpty ? null : read('zone_id'),
    );
  }

  /// El conductor cuya ficha abre el aviso «Documento por revisar»; nulo = solo la lista.
  String? driverRecord(List<String> environments) =>
      kind == 'document' && ref.isNotEmpty && environments.contains(channel) ? ref : null;

  /// Secciones del panel, de la preferida a la alternativa si la cuenta no tiene acceso a la primera.
  List<int> get sections => switch (kind) {
        'sos' => const [6],
        'support' => const [41],
        'topup' || 'withdrawal' => const [38, 9],
        'change' => const [40, 4],
        'driver' => const [40, 4],
        'document' => const [4],
        'courier' || 'merchant' || 'dropped' || 'refund' || 'trip_dropped' => const [43],
        _ => const [],
      };
}

/// Aviso que se tocó y el panel todavía no abrió.
final ValueNotifier<AdminPushTarget?> adminPushTarget = ValueNotifier(null);
