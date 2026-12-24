import 'package:flutter_test/flutter_test.dart';
import 'package:adminexpress/admin_restaurant_panel_access.dart';

void main() {
  test('las cuentas del acceso temporal no se confunden con las del local', () {
    expect(isTemporaryPanelAccess('acceso-production@panel.expressviajes.online'), isTrue);
    expect(isTemporaryPanelAccess('local@expressviajes.online'), isFalse);
    expect(isTemporaryPanelAccess(null), isFalse);
  });
}
