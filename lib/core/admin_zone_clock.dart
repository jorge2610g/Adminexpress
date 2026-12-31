/// Reloj de la ciudad que se está viendo. «Hoy», las semanas y las fechas de los cupones se
/// cuentan con la hora de esa ciudad, no con la del teléfono o la computadora del administrador.
///
/// Las fechas de ciudad llevan sus números de reloj (día y hora allá); para enviarlas al
/// servidor hay que pasarlas por [zoneInstant].
library;

/// País de la zona elegida; sin zona se usa la hora del aparato.
String? adminZoneCountry;

/// Diferencia con UTC en ese instante, o null si el país no se conoce.
Duration? zoneOffset(DateTime at, [String? country]) {
  switch (country ?? adminZoneCountry) {
    case 'BO':
      return const Duration(hours: -4);
    case 'PA':
      // Sin horario de verano.
      return const Duration(hours: -5);
    case 'CL':
      // Horario de invierno: del primer domingo de abril al primero de septiembre (desde el día 2).
      final utc = at.toUtc();
      final winter = !utc.isBefore(_sundayFrom2(utc.year, 4, 3)) && utc.isBefore(_sundayFrom2(utc.year, 9, 4));
      return Duration(hours: winter ? -4 : -3);
    default:
      return null;
  }
}

DateTime _sundayFrom2(int year, int month, int hourUtc) {
  final day2 = DateTime.utc(year, month, 2, hourUtc);
  return DateTime.utc(year, month, 2 + (7 - day2.weekday) % 7, hourUtc);
}

/// Un instante (del servidor o del aparato) con el reloj de la ciudad.
DateTime zoneLocal(DateTime at) {
  final offset = zoneOffset(at);
  if (offset == null) return at.toLocal();
  final d = at.toUtc().add(offset);
  return DateTime(d.year, d.month, d.day, d.hour, d.minute, d.second, d.millisecond, d.microsecond);
}

DateTime? zoneParse(Object? raw) {
  final at = DateTime.tryParse(raw?.toString() ?? '');
  return at == null ? null : zoneLocal(at);
}

DateTime zoneNow() => zoneLocal(DateTime.now());

/// La fecha de ciudad convertida en el instante real, en UTC.
DateTime zoneInstant(DateTime wall) {
  final asUtc = DateTime.utc(
      wall.year, wall.month, wall.day, wall.hour, wall.minute, wall.second, wall.millisecond, wall.microsecond);
  final guess = zoneOffset(asUtc);
  if (guess == null) return wall.toUtc();
  // El segundo cálculo corrige las horas pegadas al cambio de horario de Chile.
  return asUtc.subtract(zoneOffset(asUtc.subtract(guess))!);
}
