import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('la versión de la pantalla de entrada es la de pubspec', () {
    final version = RegExp(r'^version: (\S+)\+(\d+)', multiLine: true)
        .firstMatch(File('pubspec.yaml').readAsStringSync())!;
    expect(File('lib/main.dart').readAsStringSync(),
        contains("'Adminexpress v${version[1]} · build ${version[2]}'"));
  });
}
