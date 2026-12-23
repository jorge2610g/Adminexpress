import 'package:adminexpress/admin_default_zone.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lee solo una zona completa', () {
    expect(AdminDefaultZone.parse(null), isNull);
    expect(AdminDefaultZone.parse({'admin_default_zone': null}), isNull);
    expect(AdminDefaultZone.parse({'admin_default_zone': {'country': 'BO'}}), isNull);
    final zone = AdminDefaultZone.parse({
      'admin_default_zone': {'country': 'bo', 'zone_id': 'z1'},
    });
    expect((zone!.country, zone.zoneId), ('BO', 'z1'));
  });

  for (final width in [292.0, 420.0]) {
    testWidgets('la franja cabe y fija o quita a $width', (tester) async {
      final taps = <String>[];
      Future<void> show({required bool isDefault, String? name}) => tester.pumpWidget(MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: width,
                  child: DefaultZoneBar(
                    zoneName: 'Trinidad',
                    defaultName: name,
                    isDefault: isDefault,
                    busy: false,
                    onSet: () => taps.add('fijar'),
                    onClear: () => taps.add('quitar'),
                  ),
                ),
              ),
            ),
          ));
      await show(isDefault: false);
      expect(find.text('Sin zona predeterminada'), findsOneWidget);
      await tester.tap(find.text('Fijar Trinidad'));
      await show(isDefault: false, name: 'Iquique');
      expect(find.text('Predeterminada: Iquique'), findsOneWidget);
      await show(isDefault: true, name: 'Trinidad');
      expect(find.text('El panel abre siempre en Trinidad'), findsOneWidget);
      await tester.tap(find.text('Quitar'));
      expect(taps, ['fijar', 'quitar']);
      expect(tester.takeException(), isNull);
    });
  }
}
