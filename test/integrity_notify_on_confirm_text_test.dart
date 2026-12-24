import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final src = File('lib/admin_alerts_integrity.dart').readAsStringSync();

  test('confirmar explica que recién ahora se notifica al conductor', () {
    expect(src, contains('Recién ahora se le envía al conductor el aviso o la sanción'));
    expect(src, contains('Si el viaje nunca generó aviso, ahora se le envía al conductor.'));
    expect(src, contains("'Irregularidad confirmada. Se notificó al conductor.'"));
  });

  test('descartar aclara que no se notifica al conductor', () {
    expect(src, contains('Al conductor no se le notifica nada ('));
  });

  test('encabezado indica que el conductor solo se entera al confirmar', () {
    expect(src, contains('El conductor solo se entera si confirmas la irregularidad.'));
  });
}
