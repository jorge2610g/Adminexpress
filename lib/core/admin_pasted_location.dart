/// Ubicación pegada en un buscador de direcciones: Plus Code de Google Maps,
/// coordenadas o enlace largo de Google Maps. Sin red ni paquetes: el Plus Code
/// se calcula con las reglas de Open Location Code.
library;

import 'package:latlong2/latlong.dart';

const _alphabet = '23456789CFGHJMPQRVWX';

/// Punto escrito en [text], o null si no es una ubicación pegada (una dirección
/// normal se sigue buscando). [reference] completa los Plus Codes cortos
/// («9HRF+P9 David»); sin referencia esos devuelven null.
LatLng? parsePastedLocation(String text, {LatLng? reference}) =>
    _fromMapsLink(text) ??
    _fromCoordinates(text) ??
    _fromPlusCode(text, reference);

LatLng? _point(String lat, String lng) {
  final a = double.tryParse(lat.replaceAll(',', '.'));
  final b = double.tryParse(lng.replaceAll(',', '.'));
  if (a == null || b == null || a.abs() > 90 || b.abs() > 180) return null;
  return LatLng(a, b);
}

LatLng? _fromMapsLink(String text) {
  final url = text.replaceAll(RegExp('%2C', caseSensitive: false), ',');
  if (!RegExp(r'google\.[a-z.]+/maps|maps\.google\.', caseSensitive: false)
      .hasMatch(url)) {
    return null;
  }
  const n = r'(-?\d+(?:\.\d+)?)';
  // Primero el pin (!3d!4d); «@» es solo el centro de la vista.
  for (final pattern in [
    '!3d$n!4d$n',
    '[?&](?:q|query)=$n,(?:\\+|%20)?$n',
    '@$n,$n',
  ]) {
    final m = RegExp(pattern).firstMatch(url);
    if (m != null) return _point(m[1]!, m[2]!);
  }
  return null;
}

/// Todo el texto son las dos coordenadas, con al menos 3 decimales cada una,
/// para no confundirlas con la numeración de una calle.
LatLng? _fromCoordinates(String text) {
  final clean = text.trim().replaceAll('\u2212', '-');
  for (final pattern in [
    // Punto decimal: separadas por coma, punto y coma o espacio.
    r'^\(?\s*(-?\d{1,3}\.\d{3,})(?:\s*[,;]\s*|\s+)(-?\d{1,3}\.\d{3,})\s*\)?$',
    // Coma decimal: la separación necesita además un espacio o punto y coma.
    r'^\(?\s*(-?\d{1,3},\d{3,})(?:\s*;\s*|,?\s+)(-?\d{1,3},\d{3,})\s*\)?$',
  ]) {
    final m = RegExp(pattern).firstMatch(clean);
    if (m != null) return _point(m[1]!, m[2]!);
  }
  return null;
}

LatLng? _fromPlusCode(String text, LatLng? reference) {
  final m = RegExp(
    '(?<![0-9A-Z])((?:[$_alphabet]{2}){2,4})\\+([$_alphabet]{2,})(?![0-9A-Z])',
    caseSensitive: false,
  ).firstMatch(text);
  if (m == null) return null;
  final head = m[1]!.toUpperCase();
  final tail = m[2]!.toUpperCase();
  if (head.length == 8) return _decode(head + tail);
  if (reference == null) return null;

  // recoverNearest: se toma el prefijo de la referencia y, si el resultado
  // queda a más de media celda, se pasa a la celda vecina.
  final missing = 8 - head.length;
  final cell = missing == 4 ? 1.0 : 20.0;
  final area = _decode(_prefix(reference, missing) + head + tail);
  if (area == null) return null;
  var lat = area.latitude;
  var lng = area.longitude;
  if (reference.latitude + cell / 2 < lat && lat - cell >= -90) {
    lat -= cell;
  } else if (reference.latitude - cell / 2 > lat && lat + cell <= 90) {
    lat += cell;
  }
  // Diferencia de longitud por el camino corto (cruce del meridiano 180).
  final diff = (lng - reference.longitude + 540) % 360 - 180;
  if (diff > cell / 2) {
    lng -= cell;
  } else if (diff < -cell / 2) {
    lng += cell;
  }
  if (lng < -180) lng += 360;
  if (lng >= 180) lng -= 360;
  return LatLng(lat, lng);
}

/// Primeros [length] dígitos (2 o 4) del Plus Code de [p].
String _prefix(LatLng p, int length) {
  var lat = (p.latitude + 90).clamp(0, 179.999999);
  var lng = (p.longitude + 180) % 360;
  final out = StringBuffer();
  for (var size = 20.0; out.length < length; size /= 20) {
    final y = (lat / size).floor();
    final x = (lng / size).floor();
    out
      ..write(_alphabet[y])
      ..write(_alphabet[x]);
    lat -= y * size;
    lng -= x * size;
  }
  return out.toString();
}

/// Centro del cuadro de un código completo, sin el «+».
LatLng? _decode(String code) {
  final digits = [for (final c in code.split('')) _alphabet.indexOf(c)];
  // La primera pareja no puede salirse del globo.
  if (digits[0] > 8 || digits[1] > 17) return null;
  var lat = -90.0, lng = -180.0;
  var latSize = 400.0, lngSize = 400.0;
  var i = 0;
  // Las primeras 10 cifras van en parejas latitud/longitud, en base 20.
  for (; i + 1 < digits.length && i < 10; i += 2) {
    latSize /= 20;
    lngSize /= 20;
    lat += digits[i] * latSize;
    lng += digits[i + 1] * lngSize;
  }
  // Las siguientes (hasta 15) afinan en una rejilla de 5 filas por 4 columnas.
  for (; i >= 10 && i < digits.length && i < 15; i++) {
    latSize /= 5;
    lngSize /= 4;
    lat += (digits[i] ~/ 4) * latSize;
    lng += (digits[i] % 4) * lngSize;
  }
  return LatLng(lat + latSize / 2, lng + lngSize / 2);
}
