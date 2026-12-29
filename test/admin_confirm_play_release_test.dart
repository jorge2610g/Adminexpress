import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final source = File('lib/admin_single_app_release.dart').readAsStringSync();

  test('La crítica con confirmación exige marcar la casilla y usa su RPC', () {
    expect(source, contains('Ya está en Play Store: lanzar crítica'));
    expect(source, contains('Confirmo que esta versión ya está en producción de Play Store'));
    expect(source, contains("'admin_confirm_play_release_v1'"));
    expect(source, contains('onPressed: confirmed'));
    expect(source, contains('_buildOf(internalBuild) > _buildOf(publishedRelease)'));
  });
}
