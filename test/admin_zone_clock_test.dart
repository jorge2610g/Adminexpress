import 'package:adminexpress/admin_driver_championship.dart';
import 'package:adminexpress/core/admin_zone_clock.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => adminZoneCountry = null);

  // El caso real: 03:17 UTC son las 23:17 en Trinidad y las 00:17 en Iquique.
  final at = DateTime.utc(2026, 12, 24, 3, 17);

  test('Trinidad sigue en el 23 cuando Iquique ya está en el 24', () {
    adminZoneCountry = 'BO';
    expect(zoneLocal(at), DateTime(2026, 12, 23, 23, 17));
    adminZoneCountry = 'CL';
    expect(zoneLocal(at), DateTime(2026, 12, 24, 0, 17));
  });

  test('El día empieza a la medianoche de la ciudad', () {
    adminZoneCountry = 'BO';
    expect(zoneInstant(DateTime(2026, 12, 23)), DateTime.utc(2026, 12, 23, 4));
    adminZoneCountry = 'CL';
    expect(zoneInstant(DateTime(2026, 12, 23)), DateTime.utc(2026, 12, 23, 3));
  });

  test('Panamá va en UTC-5 todo el año', () {
    adminZoneCountry = 'PA';
    expect(zoneLocal(at), DateTime(2026, 12, 23, 22, 17));
    for (final m in [1, 7]) {
      expect(zoneOffset(DateTime.utc(2026, m, 15)), const Duration(hours: -5));
      expect(zoneInstant(DateTime(2026, m, 15)), DateTime.utc(2026, m, 15, 5));
    }
  });

  test('Chile cambia de hora el primer domingo de abril y de septiembre', () {
    Duration? h(DateTime d) => zoneOffset(d, 'CL');
    expect(h(DateTime.utc(2026, 4, 5, 2, 59)), const Duration(hours: -3));
    expect(h(DateTime.utc(2026, 4, 5, 3)), const Duration(hours: -4));
    expect(h(DateTime.utc(2026, 9, 6, 3, 59)), const Duration(hours: -4));
    expect(h(DateTime.utc(2026, 9, 6, 4)), const Duration(hours: -3));
  });

  test('Ida y vuelta conserva la hora, en verano y en invierno', () {
    for (final c in ['BO', 'CL', 'PA']) {
      adminZoneCountry = c;
      for (final m in [1, 4, 7, 9, 12]) {
        final wall = DateTime(2026, m, 15, 23, 59, 59);
        expect(zoneLocal(zoneInstant(wall)), wall, reason: '$c $m');
      }
    }
  });

  test('Sin ciudad elegida se usa la hora del aparato', () {
    expect(zoneLocal(at), at.toLocal());
    expect(zoneInstant(DateTime(2026, 12, 23)), DateTime(2026, 12, 23).toUtc());
  });

  test('Campeonato: el fin de mes no se corre al volver a guardar', () {
    adminZoneCountry = 'BO';
    // Guardado antes (00:00 UTC) y ahora (medianoche de Trinidad): el mismo último día.
    for (final raw in ['2027-01-01T00:00:00+00:00', '2027-01-01T04:00:00+00:00']) {
      final last = championshipDay(raw, end: true)!;
      expect(last, DateTime(2026, 12, 31));
      expect(zoneInstant(DateTime(last.year, last.month, last.day + 1)), DateTime.utc(2027, 1, 1, 4));
      expect(championshipDay(raw), DateTime(2027));
    }
    expect(championshipDay('2026-12-01T00:00:00+00:00'), DateTime(2026, 12));
  });
}
