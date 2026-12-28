/// Foto de perfil del conductor: una sola foto para el perfil y el reconocimiento
/// facial. El carné guarda además una copia llamada «selfie» (a veces de un registro
/// anterior): no se muestra aparte y el servidor la aprueba junto con la de perfil.
Map<String, dynamic> driverFacePhotoPart(Map<String, dynamic> parts, Object? currentProfilePath) {
  Map<String, dynamic> part(String slot) =>
      parts[slot] is Map ? Map<String, dynamic>.from(parts[slot] as Map) : <String, dynamic>{};
  String text(Object? v) => v?.toString().trim() ?? '';
  final profile = part('profile');
  final selfie = part('selfie');
  final current = text(currentProfilePath);
  if (current.isNotEmpty && text(profile['path']) != current) {
    // La foto cambió y el carné todavía no lo registra.
    return {'path': current, 'status': 'pending', 'version': profile['version'] ?? 0};
  }
  if (text(profile['status']) == 'approved' && text(selfie['path']).isNotEmpty && text(selfie['status']) != 'approved') {
    // Falta la copia del carné: al aprobar la foto de perfil quedan las dos.
    return {...profile, 'status': 'pending', 'reason': null};
  }
  return profile;
}
