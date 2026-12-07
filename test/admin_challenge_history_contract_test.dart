import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final source = File('lib/admin_benefits.dart').readAsStringSync();

  test('los retos se separan en Actuales y Anteriores y se pueden filtrar por fecha', () {
    expect(source, contains("ButtonSegment(value: 'current', label: Text('Actuales'))"));
    expect(source, contains("ButtonSegment(value: 'past', label: Text('Anteriores'))"));
    expect(source, contains("'Filtrar por fecha'"));
    expect(source, contains('showDateRangePicker'));
    expect(source, contains('_challengeEnded(row) != (_challengeView == \'past\')'));
  });

  test('el detalle del reto usa una sola pantalla y la función de solo lectura del servidor', () {
    expect(source, contains("'admin_driver_challenge_history_v1'"));
    expect(source, contains("params: {'p_program_id': id, 'p_channel': widget.channel}"));
    expect(source, contains('await _showChallengeDetail(program);'));
    expect(source, isNot(contains('_showChallengeProgress')));
  });

  test('el detalle muestra la semana, los totales y filtra conductores', () {
    expect(source, contains("labelText: 'Semana'"));
    expect(source, contains("'Inscritos'"));
    expect(source, contains("'Con viajes'"));
    expect(source, contains("'Completaron'"));
    expect(source, contains("'Premio pagado'"));
    expect(source, contains("'En progreso ("));
    expect(source, contains("'No llegaron ("));
    expect(source, contains('le faltaron'));
    expect(source, contains('meta cumplida'));
    expect(source, contains('llegó a la meta, premio pendiente'));
  });

  test('un reto cuya fecha de fin ya pasó se muestra como terminado con su fecha', () {
    expect(source, contains("'Terminó"));
    expect(source, contains('end.isBefore(DateTime.now())'));
  });
}
