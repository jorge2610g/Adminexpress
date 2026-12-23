import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show UserAttributes;

import 'admin_panel.dart' show adminBlue, adminDark, adminMuted;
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

/// Franja bajo País y Zona para dejar fija la zona que se está viendo.
class DefaultZoneBar extends StatelessWidget {
  final String zoneName;

  /// Nombre de la zona fijada, o null si no hay ninguna.
  final String? defaultName;
  final bool isDefault;
  final bool busy;
  final VoidCallback onSet;
  final VoidCallback onClear;

  const DefaultZoneBar({
    super.key,
    required this.zoneName,
    required this.defaultName,
    required this.isDefault,
    required this.busy,
    required this.onSet,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final text = isDefault
        ? 'El panel abre siempre en $zoneName'
        : defaultName == null
            ? 'Sin zona predeterminada'
            : 'Predeterminada: $defaultName';
    return Row(children: [
      Icon(isDefault ? Icons.push_pin_rounded : Icons.push_pin_outlined,
          size: 18, color: isDefault ? adminBlue : adminMuted),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          text,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: isDefault ? adminDark : adminMuted,
          ),
        ),
      ),
      const SizedBox(width: 8),
      if (isDefault)
        TextButton(onPressed: busy ? null : onClear, child: const Text('Quitar'))
      else
        FilledButton(onPressed: busy ? null : onSet, child: Text('Fijar $zoneName')),
    ]);
  }
}
