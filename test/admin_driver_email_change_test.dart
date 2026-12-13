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

  group('Edge admin-driver-email', () {
    final fn = File('supabase/functions/admin-driver-email/index.ts').readAsStringSync();

    test('orden: check, finalize pre, update, finalize post', () {
      final check = fn.indexOf("rpc('admin_driver_email_change_check'");
      final pre = fn.indexOf("await finalize('pre')");
      final update = fn.indexOf('updateUserById');
      final post = fn.indexOf("await finalize('post')");
      expect(check, greaterThan(0));
      expect(pre, greaterThan(check));
      expect(update, greaterThan(pre));
      expect(post, greaterThan(update));
      expect(fn, contains('p_stage: stage'));
      expect(fn, contains('postError'));
    });

    test('rechaza correo actual vacío antes de limpiar nada', () {
      final empty = fn.indexOf('La cuenta no tiene correo actual; no se puede cambiar desde aquí.');
      expect(empty, greaterThan(0));
      expect(empty, lessThan(fn.indexOf("await finalize('pre')")));
    });

    test('googlemail cuenta como gmail', () {
      expect(fn, contains('(gmail|googlemail)'));
    });

    test('403 por entorno o zona', () {
      expect(fn, contains("caller.rpc('admin_access_context')"));
      expect(fn, contains('Este conductor no pertenece a tu entorno o zona.'));
      expect(fn, contains("access.role !== 'super_admin'"));
      expect(fn, contains('allowed_environments'));
      expect(fn.indexOf('Este conductor no pertenece'), lessThan(fn.indexOf("await finalize('pre')")));
    });
  });

  test('el diálogo evita doble pulsación y libera el controller en dispose', () {
    final ui = File('lib/admin_driver_email_change.dart').readAsStringSync();
    expect(ui, contains('if (_busy) return;'));
    expect(ui, contains('onPressed: _busy ? null : _submit'));
    expect(ui, contains('_email.dispose()'));
    expect(ui, isNot(contains('emailController.dispose()')));
    final detail = File('lib/admin_detail_dialogs.dart').readAsStringSync();
    expect(detail, contains("key: ValueKey('driver-email-"));
  });
}
