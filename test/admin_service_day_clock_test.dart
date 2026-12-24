import 'package:adminexpress/admin_services_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fecha corta de Solicitudes: Hoy, Ayer o día y mes', () {
    final now = DateTime(2026, 12, 24, 10);
    expect(serviceDayClock(DateTime(2026, 12, 24, 9, 40), now), 'Hoy 09:40');
    expect(serviceDayClock(DateTime(2026, 12, 23, 19, 20), now), 'Ayer 19:20');
    expect(serviceDayClock(DateTime(2026, 12, 22, 18, 2), now), '22/12 18:02');
  });
}
