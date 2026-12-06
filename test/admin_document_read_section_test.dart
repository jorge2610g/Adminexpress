import 'dart:io';

import 'package:adminexpress/admin_document_read_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('el resumen no trae datos personales y explica las banderas', () {
    final text = documentReadSummary({
      'ok': true,
      'is_identity_document': true,
      'country': 'BO',
      'document_type': 'cedula_identidad',
      'confidence': {'number': 0.95, 'surnames': 0.4, 'birth_date': 0},
      'matches_typed': 'revisar',
      'number_exists_elsewhere': true,
      'other_accounts_count': 2,
      'latency_ms': 2400,
    });
    expect(text, contains('Bolivia'));
    expect(text, contains('Número 95 %'));
    expect(text, contains('Apellidos 40 %'));
    expect(text, isNot(contains('Nacimiento')));
    expect(text, contains('coincide con lo tecleado: revisar'));
    expect(text, contains('número en otra cuenta: sí, en 2 cuentas'));
    expect(text, contains('2.4 s'));
    expect(documentReadSummary({'ok': false, 'message': 'Listo no.'}), 'Listo no.');
    expect(
      documentReadSummary({'ok': true, 'is_identity_document': false}),
      contains('no parece'),
    );
    expect(documentReadExistsText(false, 0), 'no');
    expect(documentReadExistsText(null, null), 'sin dato');
  });

  testWidgets('lee el carnet guardado del conductor elegido y muestra el gasto', (tester) async {
    String? asked;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: AdminDocumentReadSection(
            loader: () async => {
              'reads_this_month': 2,
              'monthly_cap': 150,
              'cost_this_month_usd': 0.0012,
              'results': [
                {
                  'created_at': '2026-12-06T10:00:00Z',
                  'who': 'Cuenta de Prueba',
                  'status': 'done',
                  'country': 'CL',
                  'document_type': 'cedula_extranjero',
                  'field_confidence': {'number': 0.9},
                  'matches_typed': 'coincide',
                  'number_exists_elsewhere': false,
                },
              ],
            },
            candidatesLoader: () async => [
              {'driver_id': 'abc', 'who': 'Cuenta de Prueba'},
            ],
            runner: (id) async {
              asked = id;
              return {'ok': true, 'country': 'BO', 'is_identity_document': true};
            },
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('Lecturas este mes: 2 de 150'), findsOneWidget);
    expect(find.textContaining('0.0012'), findsOneWidget);
    expect(find.textContaining('Chile'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('document-read-run')));
    await tester.pumpAndSettle();
    expect(asked, 'abc');
    expect(find.byKey(const ValueKey('document-read-message')), findsOneWidget);
  });

  test('el panel muestra la sección junto a los resultados del piloto facial', () {
    final src = File('lib/admin_control_sections.dart').readAsStringSync();
    expect(src, contains('const AdminDocumentReadSection()'));
    expect(src.indexOf('const AdminFacePilotResultsCard()'),
        lessThan(src.indexOf('const AdminDocumentReadSection()')));
  });
}
