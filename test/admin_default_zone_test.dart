import 'package:adminexpress/admin_default_zone.dart';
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
}
