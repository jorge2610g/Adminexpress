import 'dart:io';

import 'package:adminexpress/admin_driver_email_change.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('valida el correo nuevo', () {
    expect(validateDriverNewEmail('', 'a@b.com'), isNotNull);
    expect(validateDriverNewEmail('sin-arroba', 'a@b.com'), 'Correo no válido.');
    expect(validateDriverNewEmail('x@y', 'a@b.com'), 'Correo no válido.');
    expect(validateDriverNewEmail(' A@B.com ', 'a@b.com'), 'El correo nuevo es igual al actual.');
    expect(validateDriverNewEmail('nuevo@gmail.com', 'a@b.com'), isNull);
  });

  test('la ficha del conductor tiene el botón y la función exige admin', () {
    final ui = File('lib/admin_detail_dialogs.dart').readAsStringSync();
    expect(ui, contains('Cambiar correo'));
    expect(ui, contains('showDriverEmailChangeFlow'));
    final fn = File('supabase/functions/admin-driver-email/index.ts').readAsStringSync();
    expect(fn, contains("rpc('is_admin')"));
    expect(fn, contains('admin_driver_email_change_check'));
    expect(fn, contains('admin_driver_email_change_finalize'));
    expect(fn, contains('Ese correo ya pertenece a otra cuenta de Express.'));
    expect(fn, isNot(contains('console.log')));
  });
}
