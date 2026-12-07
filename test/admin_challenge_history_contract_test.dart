import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final source = File('lib/admin_benefits.dart').readAsStringSync();

  test('el progreso del reto ofrece el historial de semanas anteriores', () {
    expect(source, contains("child: const Text('Semanas anteriores')"));
    expect(source, contains('_showChallengeHistory(program)'));
  });

  test('el historial llama a la función de solo lectura del servidor con el entorno del panel', () {
    expect(source, contains("'admin_driver_challenge_history_v1'"));
    expect(source, contains("params: {'p_program_id': id, 'p_channel': widget.channel}"));
  });

  test('cada semana muestra inscritos, con viajes, quién completó y quién no llegó', () {
    expect(source, contains("'Historial · \${program['name'] ?? 'Reto'}'"));
    expect(source, contains("nadie completó"));
    expect(source, contains("'Ganó'"));
    expect(source, contains("'No llegó'"));
    expect(source, contains('viajes contados'));
    expect(source, contains('le faltaron'));
    expect(source, contains('meta cumplida'));
  });

  test('un reto cuya fecha de fin ya pasó se muestra como terminado y abre el historial', () {
    expect(source, contains("'Terminó'"));
    expect(source, contains('_showChallengeHistory(program);'));
    expect(source, contains('ended.isBefore(DateTime.now())'));
  });
}
