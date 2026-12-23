import 'dart:io';

import 'package:adminexpress/admin_push_app.dart';
import 'package:adminexpress/admin_push_target.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('cada aviso abre su sección con su entorno, país y zona', () {
    AdminPushTarget? read(String kind) =>
        AdminPushTarget.fromData({'kind': kind, 'ref': 'r', 'channel': 'production', 'country': 'CL', 'zone_id': 'z'});
    expect(read('sos')!.sections, [6]);
    expect(read('support')!.sections, [41]);
    expect(read('topup')!.sections.first, 38);
    expect(read('withdrawal')!.sections.first, 38);
    expect(read('change')!.sections.first, 40);
    expect(read('driver')!.sections, [4]);
    expect(read('document')!.sections, [4]);
    for (final kind in ['courier', 'merchant', 'dropped']) {
      expect(read(kind)!.sections, [23, 3], reason: 'el operador no tiene la 23');
    }
    expect(read('trip_dropped')!.sections, [2]);
    expect(read('sos')!.zoneId, 'z');
    expect(read('sos')!.country, 'CL');
  });

  test('un aviso sin entorno válido no abre nada', () {
    expect(AdminPushTarget.fromData({'kind': 'sos', 'channel': 'otro'}), isNull);
    expect(AdminPushTarget.fromData({}), isNull);
  });

  test('el SOS se cierra con el mismo número con que se mostró', () {
    expect(adminPushId('sos', 'a'), adminPushId('sos', 'a'));
    expect(adminPushId('sos', 'a'), isNot(adminPushId('sos', 'b')));
    expect(adminPushId('sos', 'a'), isNot(adminPushId('support', 'a')));
  });

  test('la app es una sola, con su propio nombre y sin secretos en el repositorio', () {
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    expect(gradle, contains('applicationId = "com.expressdelivery.admin"'));
    expect(gradle, contains('System.getenv("ADMIN_KEYSTORE")'));
    expect(File('.gitignore').readAsStringSync(), contains('values/firebase.xml'));
    expect(File('android/app/src/main/res/raw/alerta_sos.wav').existsSync(), isTrue);
  });

  test('al cerrar sesión el teléfono deja de recibir avisos', () {
    final main = File('lib/main.dart').readAsStringSync();
    expect(main.indexOf('await adminPushStop();'), lessThan(main.indexOf('supabase.auth.signOut')));
  });
}
