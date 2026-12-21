/// Orden de los botones de servicio de la barra inferior del pasajero.
const serviceBarDefaultOrder = <String>[
  'ride', 'restaurants', 'delivery', 'markets',
];

const serviceBarLabels = <String, String>{
  'ride': 'Viajes',
  'restaurants': 'Restaurante',
  'delivery': 'Envíos',
  'markets': 'Supermercado',
};

/// Normaliza lo leído de la base: solo claves conocidas, sin repetir, y las que
/// falten se agregan al final en el orden normal. Si no es una lista, orden normal.
List<String> normalizeServiceBarOrder(Object? raw) {
  final out = <String>[];
  if (raw is List) {
    for (final item in raw) {
      final key = item.toString();
      if (serviceBarDefaultOrder.contains(key) && !out.contains(key)) {
        out.add(key);
      }
    }
  }
  for (final key in serviceBarDefaultOrder) {
    if (!out.contains(key)) out.add(key);
  }
  return out;
}

/// Mueve la fila [index] una posición ([delta] -1 sube, +1 baja). Devuelve una
/// copia; si el movimiento sale de la lista, devuelve la lista sin cambios.
List<String> moveServiceBarItem(List<String> order, int index, int delta) {
  final target = index + delta;
  final next = [...order];
  if (index < 0 || index >= next.length || target < 0 || target >= next.length) {
    return next;
  }
  final item = next.removeAt(index);
  next.insert(target, item);
  return next;
}

/// Servicios activos en el orden dado (lo que la app mostrará en la barra).
List<String> serviceBarVisibleKeys(
  List<String> order,
  Set<String> activeKeys,
) => [for (final key in order) if (activeKeys.contains(key)) key];

/// Texto de la vista previa: un solo servicio activo = barra de cuenta.
String serviceBarPreviewText(List<String> visibleLabels) {
  if (visibleLabels.length <= 1) return 'Inicio · Historial · Billetera · Perfil';
  return visibleLabels.join(' · ');
}
