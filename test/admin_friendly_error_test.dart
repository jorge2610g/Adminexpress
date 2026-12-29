import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:adminexpress/core/admin_friendly_error.dart';

void main() {
  const generic = 'No se pudo completar la acción. Intenta de nuevo.';

  test('P0001 devuelve el mensaje del servidor recortado', () {
    const e = PostgrestException(
        message: '  No existe una cuenta Express con ese correo  ',
        code: 'P0001');
    expect(friendlyError(e), 'No existe una cuenta Express con ese correo');
  });

  test('otros códigos no filtran detalles técnicos', () {
    const e = PostgrestException(message: 'column x does not exist', code: '42703');
    expect(friendlyError(e), generic);
  });

  test('P0001 vacío cae al genérico', () {
    const e = PostgrestException(message: '  ', code: 'P0001');
    expect(friendlyError(e), generic);
  });

  test('autorización mantiene prioridad', () {
    const e = PostgrestException(message: 'No autorizado', code: 'P0001');
    expect(friendlyError(e), 'Tu cuenta no tiene acceso a esta información.');
  });

  test('servidor ocupado no se confunde con falta de internet', () {
    for (final (code, message) in [
      ('40P01', 'deadlock detected'),
      ('55P03', 'canceling statement due to lock timeout'),
      ('57014', 'canceling statement due to statement timeout'),
    ]) {
      final e = PostgrestException(message: message, code: code);
      expect(friendlyError(e), 'El servidor estaba ocupado. Inténtalo de nuevo.');
      expect(actionError(e, 'viaje'), 'El servidor estaba ocupado. Inténtalo de nuevo.');
    }
  });

  test('los errores de conexión conservan el aviso de red', () {
    const offline = 'No hay conexión con el servidor. Revisa tu internet e inténtalo de nuevo.';
    expect(friendlyError(Exception('SocketException: failed host lookup')), offline);
    expect(friendlyError(Exception('Connection closed')), offline);
    expect(friendlyError(TimeoutException('sin respuesta')), offline);
  });

  test('una acción sin respuesta avisa que puede estar hecha', () {
    const unknown =
        'No llegó la respuesta. Puede que el cambio ya esté hecho: cierra y revisa el envío antes de repetir.';
    for (final e in <Object>[
      Exception('SocketException: failed host lookup'),
      Exception('ClientException: Failed to fetch'),
      TimeoutException('sin respuesta'),
    ]) {
      expect(actionError(e, 'envío'), unknown);
    }
  });

  test('una acción rechazada por el servidor muestra su motivo', () {
    const e = PostgrestException(message: 'El conductor ya tiene un viaje', code: 'P0001');
    expect(actionError(e, 'viaje'), 'El conductor ya tiene un viaje');
    expect(actionError(Exception('otro'), 'viaje'), generic);
  });
}
