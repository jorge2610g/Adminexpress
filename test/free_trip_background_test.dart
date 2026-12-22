import 'package:adminexpress/admin_free_trip_background.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('mi imagen exige una imagen; azul y Navidad no', () {
    expect(validateFreeTripBackground(style: 'image', hasImage: false),
        isNotNull);
    expect(validateFreeTripBackground(style: 'image', hasImage: true), isNull);
    expect(validateFreeTripBackground(style: 'christmas', hasImage: false),
        isNull);
  });

  test('el último día cuenta completo y puede ser el mismo del inicio', () {
    final day = DateTime(2027, 1, 6);
    final end = freeTripBackgroundEnd(day);
    expect(end, DateTime(2027, 1, 7));
    expect(
        validateFreeTripBackground(
            style: 'christmas', hasImage: false, start: day, end: end),
        isNull);
    expect(
        validateFreeTripBackground(
            style: 'christmas',
            hasImage: false,
            start: DateTime(2027, 1, 8),
            end: end),
        isNotNull);
  });
}
