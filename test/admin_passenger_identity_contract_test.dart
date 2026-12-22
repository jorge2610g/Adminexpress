import 'dart:io';

import 'package:adminexpress/admin_passenger_identity.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final screen = File('lib/admin_passenger_identity.dart').readAsStringSync();
  final panel = File('lib/admin_panel.dart').readAsStringSync();
  final switches = File('lib/admin_feature_switches_card.dart').readAsStringSync();

  test('el interruptor está en la lista del panel', () {
    expect(switches, contains("'passenger_identity_verification_enabled',"));
    expect(switches, contains('Nunca bloquea'));
  });

  test('la ficha del cliente abre Documentos con solo estos datos y acciones', () {
    expect(panel, contains("value: 'documents', child: Text('Documentos')"));
    expect(panel, contains('showAdminPassengerIdentity('));
    for (final label in ['Nombre en el carnet', 'Vencimiento', 'Carnet, frente', 'Carnet, reverso', 'Selfie comparada', 'Foto verificada de referencia']) {
      expect(screen, contains(label));
    }
    expect(screen, contains("'admin_passenger_identity_get_v1'"));
    expect(screen, contains("'admin_passenger_identity_set_v1'"));
    expect(screen, contains("createSignedUrl(path, 300)"));
    expect(screen, contains("child: const Text('Aprobar')"));
    expect(screen, contains("child: const Text('Pedir de nuevo')"));
  });

  test('traduce estados y motivos sin mostrar códigos', () {
    expect(screen, contains("'approved' => 'Aprobado'"));
    expect(screen, contains("'retry' => 'Se le vuelve a pedir'"));
    expect(screen, contains("'face_mismatch' => 'La cara no coincide con el carnet'"));
  });

  testWidgets('Clientes avisa de las fotos nuevas por revisar y se oculta si no hay', (tester) async {
    Future<void> show(Object? rows) => tester.pumpWidget(MaterialApp(
          home: Scaffold(body: AdminPassengerPhotoReviews(key: UniqueKey(), channel: 'production', fetch: (_) async => rows)),
        ));
    await show([
      {'user_id': 'u1', 'name': 'Ana Pérez'},
    ]);
    await tester.pump();
    expect(find.text('Fotos de clientes por revisar: 1'), findsOneWidget);
    expect(find.text('Ana Pérez'), findsOneWidget);
    await show(const []);
    await tester.pump();
    expect(find.textContaining('por revisar'), findsNothing);
  });

  test('la foto nueva se aprueba o rechaza en el servidor', () {
    expect(screen, contains("'action': 'review'"));
    expect(screen, contains("child: const Text('Aprobar foto nueva')"));
    expect(screen, contains("child: const Text('Rechazar foto nueva')"));
  });
}
