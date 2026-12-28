import 'dart:io';

import 'package:adminexpress/admin_driver_face_photo.dart';
import 'package:flutter_test/flutter_test.dart';

/// Una sola foto en el panel: la de perfil, que es también la del reconocimiento facial.
void main() {
  Map<String, dynamic> parts(String profile, String selfie) => {
        'profile': {'path': 'p', 'status': profile, 'version': 3},
        'selfie': {'path': 's', 'status': selfie, 'version': 1},
      };

  test('la foto de perfil manda y la copia aprobada no cambia nada', () {
    expect(driverFacePhotoPart(parts('approved', 'approved'), 'p')['status'], 'approved');
    expect(driverFacePhotoPart(parts('rejected', 'approved'), 'p')['status'], 'rejected');
  });

  test('si falta aprobar la copia del carné se puede aprobar desde la foto de perfil', () {
    for (final selfie in ['pending', 'rejected']) {
      final part = driverFacePhotoPart(parts('approved', selfie), 'p');
      expect(part['status'], 'pending');
      expect(part['version'], 3);
    }
  });

  test('siempre se ve la foto actual', () {
    final part = driverFacePhotoPart(parts('approved', 'approved'), 'nueva');
    expect(part['path'], 'nueva');
    expect(part['status'], 'pending');
    expect(part['version'], 3);
    expect(driverFacePhotoPart(const {}, 'nueva')['version'], 0);
    expect(driverFacePhotoPart(const {}, null), isEmpty);
  });

  test('ni la ficha ni la revisión de documentos muestran la selfie del carné', () {
    final dialogs = File('lib/admin_detail_dialogs.dart').readAsStringSync();
    expect(dialogs, contains("for (final slot in const ['profile', 'front', 'back'])"));
    final review = File('lib/admin_bolivia_kyc.dart').readAsStringSync();
    expect(review, isNot(contains('selfie_object_path')));
    expect(review, contains("'profile':'profile_photo_path'"));
  });
}
