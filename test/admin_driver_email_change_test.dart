import 'dart:convert';
import 'dart:io';

import 'package:adminexpress/admin_driver_email_change.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _calls = <Map<String, dynamic>>[];
Map<String, dynamic> _reply = {};

const _emptyReply = {
  'code': 'empty_account',
  'error': 'Ese correo tiene una cuenta vacía.',
  'holder': {'name': 'Luisa Paredes', 'created_at': '2026-03-05T15:00:00Z'},
};

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    // Sin escucha de enlaces del teléfono: en pruebas no existe y su error caía en el primer caso.
    await Supabase.initialize(url: 'https://correo.example', anonKey: 'test',
        authOptions: const FlutterAuthClientOptions(detectSessionInUri: false), httpClient: MockClient((request) async {
      final body = Map<String, dynamic>.from(jsonDecode(request.body) as Map);
      _calls.add(body);
      final ok = body['release_empty'] == true;
      return http.Response(jsonEncode(ok ? {'email': body['new_email'], 'closed_sessions': 1} : _reply), ok ? 200 : 409,
          headers: {'content-type': 'application/json; charset=utf-8'}, request: request);
    }));
  });
  tearDownAll(() async => Supabase.instance.dispose());

  const release = 'Borrar cuenta vacía y cambiar correo';

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> openAndSubmit(WidgetTester tester, Map<String, dynamic> reply) async {
    _calls.clear();
    _reply = reply;
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDriverEmailChangeFlow(context, userId: 'd1', currentEmail: 'antes@example.test'),
            child: const Text('abrir'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'nuevo@example.test');
    await tester.tap(find.widgetWithText(FilledButton, 'Cambiar correo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sí, cambiar correo'));
    await settle(tester);
  }

  testWidgets('cuenta vacía: avisa en el mismo diálogo y reenvía con release_empty sin otra confirmación (360 px)', (tester) async {
    await openAndSubmit(tester, _emptyReply);
    expect(tester.takeException(), isNull);
    expect(find.text('Ese correo tiene una cuenta vacía'), findsOneWidget);
    expect(find.text('Luisa Paredes, creada el 05/03/2026. No tiene viajes, pedidos ni saldo.'), findsOneWidget);
    expect(find.text('Pide al conductor que cierre sesión en la app antes de seguir.'), findsOneWidget);
    expect(find.text(_emptyReply['error']! as String), findsNothing);
    expect(_calls.single.containsKey('release_empty'), isFalse);
    await tester.tap(find.widgetWithText(FilledButton, release));
    await settle(tester);
    expect(find.text('Confirmar cambio de correo'), findsNothing);
    expect(_calls.last['release_empty'], true);
    expect(_calls.last['new_email'], 'nuevo@example.test');
    expect(find.text('Correo actualizado'), findsOneWidget);
  });

  testWidgets('editar el correo quita el aviso y vuelve a pedir confirmación', (tester) async {
    await openAndSubmit(tester, _emptyReply);
    await tester.enterText(find.byType(TextField), 'otro@example.test');
    await tester.pumpAndSettle();
    expect(find.text('Ese correo tiene una cuenta vacía'), findsNothing);
    expect(find.text(release), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, 'Cambiar correo'));
    await tester.pumpAndSettle();
    expect(find.text('Confirmar cambio de correo'), findsOneWidget);
    expect(_calls.length, 1);
  });

  testWidgets('cuenta con actividad: muestra el error y no ofrece borrar', (tester) async {
    const error = 'Ese correo ya pertenece a otra cuenta de Express que tiene actividad o un teléfono distinto. No se puede usar.';
    await openAndSubmit(tester, {'code': 'account_in_use', 'error': error});
    expect(find.text(error), findsOneWidget);
    expect(find.text(release), findsNothing);
    expect(find.text('Ese correo tiene una cuenta vacía'), findsNothing);
  });

  test('valida el correo nuevo', () {
    expect(validateDriverNewEmail('', 'a@b.com'), isNotNull);
    expect(validateDriverNewEmail('sin-arroba', 'a@b.com'), 'Correo no válido.');
    expect(validateDriverNewEmail('x@y', 'a@b.com'), 'Correo no válido.');
    expect(validateDriverNewEmail('nuevo@gmail.c', 'a@b.com'), 'Correo no válido.');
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

    test('la cuenta vacía solo se borra con confirmación y después de los permisos', () {
      final scope = fn.indexOf('Este conductor no pertenece');
      final status = fn.indexOf("rpc('admin_email_holder_status'");
      final confirm = fn.indexOf('body.release_empty !== true');
      final release = fn.indexOf("rpc('admin_release_empty_account'");
      expect(status, greaterThan(scope));
      expect(confirm, greaterThan(status));
      expect(release, greaterThan(confirm));
      expect(fn.indexOf("await finalize('pre')"), greaterThan(release));
      expect(fn, contains("code: 'empty_account'"));
      expect(fn, contains("code: 'account_in_use'"));
      expect(fn, contains('holder: { name: holder.name ?? null, created_at: holder.created_at ?? null }'));
      expect(fn, contains('La cuenta vacía ya se borró'));
    });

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
