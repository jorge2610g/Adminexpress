import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final screen = File('lib/admin_passenger_identity.dart').readAsStringSync();
  final panel = File('lib/admin_panel.dart').readAsStringSync();
  final switches = File('lib/admin_rules.dart').readAsStringSync();

  test('el interruptor está en la lista del panel', () {
    expect(switches, contains("'passenger_identity_verification_enabled':"));
    expect(switches, contains('Nunca lo bloquea'));
  });

  test('la ficha del cliente abre Identidad con solo estos datos y acciones', () {
    final record = File('lib/admin_detail_dialogs.dart').readAsStringSync();
    expect(record, contains("if (_tab == 'Identidad') AdminPassengerIdentity(userId: widget.userId)"));
    expect(panel, contains('showAdminUserEditor('));
    for (final label in ['Nombre en el carnet', 'Vencimiento', 'Carnet, frente', 'Carnet, reverso', 'Selfie comparada', 'Foto verificada de referencia']) {
      expect(screen, contains(label));
    }
    expect(screen, contains("'admin_passenger_identity_get_v1'"));
    expect(screen, contains("'admin_passenger_identity_set_v1'"));
    expect(screen, contains("createSignedUrl(path, 300)"));
    expect(screen, contains("child: const Text('Aprobar')"));
    expect(screen, contains("child: const Text('Pedir de nuevo')"));
  });

  test('traduce estados y motivos sin mostrar códigos', () {
    expect(screen, contains("'approved' => 'Aprobado'"));
    expect(screen, contains("'retry' => 'Se le vuelve a pedir'"));
    expect(screen, contains("'face_mismatch' => 'La cara no coincide con el carnet'"));
  });

  test('las fotos del pasajero no quedan pendientes de revisión', () {
    final panel = File('lib/admin_panel.dart').readAsStringSync();
    expect(screen, isNot(contains('pending_photo_path')));
    expect(screen, isNot(contains("'action': 'review'")));
    expect(panel, isNot(contains('AdminPassengerPhotoReviews')));
  });
}
