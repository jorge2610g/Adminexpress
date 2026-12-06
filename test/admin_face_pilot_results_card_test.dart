import 'dart:io';

import 'package:adminexpress/admin_face_pilot_results_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('muestra el gasto mensual y los resultados sin imágenes', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AdminFacePilotResultsCard(
          loader: () async => {
            'calls_this_month': 4,
            'monthly_cap': 90,
            'results': [
              {
                'created_at': '2026-12-06T10:00:00Z',
                'who': 'Cuenta de Prueba',
                'liveness_live': true,
                'similarity_score': 0.912,
                'decision': 'pass',
              },
            ],
          },
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Llamadas usadas este mes: 4 de 90'), findsOneWidget);
    expect(find.textContaining('91.2 %'), findsOneWidget);
    expect(find.textContaining('Aprobaría'), findsOneWidget);
  });

  testWidgets('compara las fotos guardadas y muestra el aviso de sin cara', (tester) async {
    String? asked;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: AdminFacePilotResultsCard(
            loader: () async => {
              'calls_this_month': 1,
              'monthly_cap': 90,
              'results': [
                {
                  'created_at': '2026-12-06T10:00:00Z',
                  'who': 'Cuenta de Prueba',
                  'test_kind': 'stored_document_vs_profile',
                  'error': 'no_face_detected',
                },
              ],
            },
            candidatesLoader: () async => [
              {'driver_id': 'abc', 'who': 'Cuenta de Prueba'},
            ],
            storedRunner: (id) async {
              asked = id;
              return {'ok': true, 'no_face_detected': true};
            },
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('carnet guardado vs foto de perfil'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('face-pilot-stored-run')));
    await tester.pumpAndSettle();
    expect(asked, 'abc');
    expect(find.byKey(const ValueKey('face-pilot-stored-message')), findsOneWidget);
    expect(find.textContaining('No se detectó cara'), findsWidgets);
  });

  test('la comparación de fotos guardadas no crea interruptor nuevo', () {
    final src = File('lib/admin_feature_switches_card.dart').readAsStringSync();
    expect(src, isNot(contains('luxand_stored')));
  });

  test('el interruptor aparece con nombre claro en el panel', () {
    final src = File('lib/admin_feature_switches_card.dart').readAsStringSync();
    expect(src, contains("'luxand_face_pilot_enabled'"));
    expect(src, contains('Piloto de verificación facial (Luxand)'));
  });

  test('avisa si el carnet se recortó o si no se encontró cara', () {
    expect(facePilotCropText({'document_auto_cropped': true}), contains('recortado automáticamente'));
    expect(facePilotCropText({'document_face_found': false}), contains('no se encontró cara en el carnet'));
    expect(facePilotCropText({'document_auto_cropped': false}), '');
    expect(facePilotCropText({}), '');
  });
}
