import 'package:adminexpress/admin_driver_tutorials.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('duración mm:ss y h:mm:ss', () {
    expect(parseTutorialDuration(''), isNull);
    expect(parseTutorialDuration('2:40'), 160);
    expect(parseTutorialDuration('1:05:10'), 3910);
    expect(parseTutorialDuration('2:75'), -1);
    expect(parseTutorialDuration('abc'), -1);
    expect(parseTutorialDuration('40'), -1);
  });

  test('duración legible', () {
    expect(formatTutorialSeconds(160), '2:40');
    expect(formatTutorialSeconds(3910), '1:05:10');
    expect(formatTutorialSeconds(null), '');
  });

  test('pasos: uno por línea, sin vacíos', () {
    expect(tutorialStepsFromText('Abrir Billetera\n\n  Tocar Retirar  \n'),
        ['Abrir Billetera', 'Tocar Retirar']);
  });
}
