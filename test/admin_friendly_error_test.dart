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
}
