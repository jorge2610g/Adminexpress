import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:adminexpress/admin_driver_document_viewer.dart';

void main() {
  test('solo las imágenes se previsualizan', () {
    expect(isAdminDocumentImagePath('u/documents/a/front-1.jpg'), isTrue);
    expect(isAdminDocumentImagePath('u/x/y.WEBP'), isTrue);
    expect(isAdminDocumentImagePath('u/x/licencia.pdf'), isFalse);
    expect(isAdminDocumentImagePath(''), isFalse);
  });

  testWidgets('contadores por estado', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: AdminDocumentCounters(
          labels: ['Aprobado', 'Pendiente', 'Pendiente', 'Rechazado'],
        ),
      ),
    ));
    expect(find.text('1 aprobado'), findsOneWidget);
    expect(find.text('2 pendientes'), findsOneWidget);
    expect(find.text('1 rechazado'), findsOneWidget);
    expect(find.text('0 vencidos'), findsOneWidget);
  });

  testWidgets('visor vacío, imagen con zoom y PDF', (tester) async {
    final path = ValueNotifier<String?>(null);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 400,
          height: 500,
          child: ValueListenableBuilder<String?>(
            valueListenable: path,
            builder: (_, value, __) => AdminDocumentViewer(
              path: value,
              title: 'Frente',
              resolver: (p) async => 'https://example.invalid/$p',
            ),
          ),
        ),
      ),
    ));
    expect(find.text('Elige un documento para verlo.'), findsOneWidget);
    path.value = 'u/a/front-1.jpg';
    await tester.pump();
    await tester.pump();
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await tester.tap(find.byTooltip('Acercar'));
    await tester.pump();
    expect(find.text('150%'), findsOneWidget);
    path.value = 'u/a/licencia.pdf';
    await tester.pump();
    expect(find.text('Abrir archivo'), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsNothing);
  });
}
