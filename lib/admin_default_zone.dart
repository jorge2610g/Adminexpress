import 'package:supabase_flutter/supabase_flutter.dart' show UserAttributes;

import 'core/supabase_client.dart';

/// Zona con la que abre el panel. Se guarda en la cuenta de quien administra, así vale
/// igual en la web y en el teléfono. Es solo una preferencia: el acceso a la zona lo
/// sigue decidiendo el servidor.
class AdminDefaultZone {
  final String country;
  final String zoneId;

  const AdminDefaultZone(this.country, this.zoneId);

  static const _key = 'admin_default_zone';

  static AdminDefaultZone? parse(Object? metadata) {
    final raw = metadata is Map ? metadata[_key] : null;
    if (raw is! Map) return null;
    final country = (raw['country'] ?? '').toString().trim().toUpperCase();
    final zone = (raw['zone_id'] ?? '').toString().trim();
    return country.isEmpty || zone.isEmpty ? null : AdminDefaultZone(country, zone);
  }

  /// Lee la cuenta al día (pudo cambiarse en otro aparato); sin respuesta usa la copia guardada.
  static Future<AdminDefaultZone?> load() async {
    try {
      final fresh = await supabase.auth.getUser().timeout(const Duration(seconds: 4));
      return parse(fresh.user?.userMetadata);
    } catch (_) {
      return parse(supabase.auth.currentUser?.userMetadata);
    }
  }

  static Future<void> save(AdminDefaultZone? value) => supabase.auth.updateUser(
        UserAttributes(data: {
          _key: value == null ? null : {'country': value.country, 'zone_id': value.zoneId},
        }),
      );
}
