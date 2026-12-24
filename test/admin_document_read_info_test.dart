import 'package:adminexpress/admin_document_read_info.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 7, 15);

  group('aviso de vencimiento', () {
    test('vencido, hoy, mañana y en N días', () {
      expect(documentExpiryNotice(DateTime.utc(2026, 12, 6), now)!.text, 'Vencido');
      expect(documentExpiryNotice(DateTime.utc(2026, 12, 6), now)!.expired, isTrue);
      expect(documentExpiryNotice(DateTime.utc(2026, 12, 7), now)!.text, 'Vence hoy');
      expect(documentExpiryNotice(DateTime.utc(2026, 12, 8), now)!.text, 'Vence en 1 día');
      final far = documentExpiryNotice(DateTime.utc(2027, 9, 14), now)!;
      expect(far.text, 'Vence en 281 días');
      expect(far.soon, isFalse);
      expect(documentExpiryNotice(DateTime.utc(2027, 2, 15), now)!.soon, isFalse);
      expect(documentExpiryNotice(DateTime.utc(2026, 12, 30), now)!.soon, isTrue);
      expect(documentExpiryNotice(null, now), isNull);
    });

    test('fechas sin hora; el vencimiento guardado (medianoche que termina el último día) muestra ese último día', () {
      expect(formatDay(parseDateOnly('1990-05-04')), '04/05/1990');
      expect(formatDay(parseStoredExpiry('2027-09-14T03:00:00+00:00')), '13/09/2027');
      expect(formatDay(parseStoredExpiry('2032-02-19T03:00:00+00:00')), '18/02/2032');
      expect(formatDay(parseStoredExpiry('2027-01-01T00:00:00+00:00')), '31/12/2026');
      expect(parseDateOnly(null), isNull);
      expect(parseDateOnly('x'), isNull);
    });
  });

  group('datos leídos', () {
    final reads = [
      {'document_id': 'a', 'kind': 'identity_card', 'read_number': '7654321-1A'},
      {'document_id': 'b', 'kind': 'driver_license', 'read_number': '5432109'},
    ];

    test('número de licencia leído y documento por id', () {
      expect(readLicenseNumber(reads), '5432109');
      expect(readLicenseNumber([reads.first]), isNull);
      expect(readLicenseNumber(const []), isNull);
      expect(readForDocument(reads, 'a')!['kind'], 'identity_card');
      expect(readForDocument(reads, 'zzz'), isNull);
      expect(readForDocument(reads, null), isNull);
    });

    testWidgets('muestra número, nacimiento, emisión, vencimiento y aviso', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: AdminDocumentReadInfo(
            now: now,
            document: const {'document_number': '111'},
            read: const {
              'read_number': '5432109',
              'birth_date': '1990-05-04',
              'issue_date': '2023-01-10',
              'expiry_date': '2026-11-01',
            },
          ),
        ),
      ));
      expect(find.text('Número de carné'), findsOneWidget);
      expect(find.text('5432109'), findsOneWidget);
      expect(find.text('Nacimiento'), findsOneWidget);
      expect(find.text('04/05/1990'), findsOneWidget);
      expect(find.text('Emisión'), findsOneWidget);
      expect(find.text('10/01/2023'), findsOneWidget);
      expect(find.text('Vence'), findsOneWidget);
      expect(find.text('01/11/2026'), findsOneWidget);
      expect(find.text('Vencido'), findsOneWidget);
    });

    testWidgets('sin lo leído usa lo tecleado y el vencimiento guardado', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: AdminDocumentReadInfo(
            now: now,
            document: const {'document_number': '111222', 'expires_at': '2027-09-14T03:00:00+00:00'},
          ),
        ),
      ));
      expect(find.text('111222'), findsOneWidget);
      // Guardado como la medianoche que termina el último día: el último día vigente es el 13.
      expect(find.text('13/09/2027'), findsOneWidget);
      expect(find.text('Vence en 280 días'), findsOneWidget);
      expect(find.textContaining('Nacimiento'), findsNothing);
    });
  });
}
