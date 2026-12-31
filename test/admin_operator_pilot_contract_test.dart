import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('operadores solo visibles a superadmin y zona fija para operadores', () {
    final panel = File('lib/admin_panel.dart').readAsStringSync();
    expect(panel, contains("adminAccess['role'] != 'super_admin'"));
    expect(panel, contains("32: 'operators'"));
    expect(panel, contains('return AdminOperatorsPage(zoneId: adminZoneId);'));
    expect(panel, contains('onTap: _zoneScoped ? null : _openScope'));
    expect(panel, contains('section = available.first;'));
    // Restaurantes y Súper (23) abre al operador con sus permisos; las pantallas sueltas no.
    expect(panel, isNot(contains("index == 23 && adminAccess['role'] == 'operator'")));
    expect(panel, contains("(index == 30 || index == 34) && adminAccess['role'] == 'operator'"));
    expect(panel, contains('AdminStoreAccess.forOperator(_can)'));
    expect(panel, contains("canResolve: canResolve,"));
  });

  test('alta protegida y limpieza de cuentas ante error', () {
    final source = File('supabase/functions/admin-create-operator/index.ts').readAsStringSync();
    expect(source, contains('getUser(token)'));
    expect(source, contains('const supported = new Set(['));
    expect(source, contains('"subscriptions"'));
    expect(source, contains('"notifications"'));
    expect(source, contains("requested.includes('live_operations')"));
    expect(source, contains('deleteUser(userId)'));
    expect(source, contains("zone?.active !== true"));
  });
}
