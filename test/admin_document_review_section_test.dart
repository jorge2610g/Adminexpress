import 'dart:io';

import 'package:adminexpress/admin_document_review_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _case(String id, {String status = 'pending', bool blocks = false, bool isBlocking = false}) => {
      'id': id,
      'created_at': '2026-12-06T10:00:00Z',
      'status': status,
      'kind': 'identity_card',
      'reasons': blocks ? ['number_duplicate', 'expired'] : ['expired'],
      'blocks_online': blocks,
      'is_blocking': isBlocking,
      'country': 'BO',
      'min_confidence': 0.8,
      'linked_count': blocks ? 2 : 0,
      'account_code': 'A1B2C3',
      'number_tail': '789',
      'linked': blocks ? {'code': 'D4E5F6', 'environment': 'preview'} : null,
    };

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child)));

Future<void> _more(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const ValueKey('document-review-more')));
  await tester.tap(find.byKey(const ValueKey('document-review-more')));
  await tester.pumpAndSettle();
}

void main() {
  test('textos de motivos, estado y cuenta vinculada', () {
    expect(documentReviewReasonsText(['number_duplicate', 'expired']),
        'Número repetido en otra cuenta · Documento vencido (solo aviso)');
    expect(documentReviewReasonsText([]), 'Sin motivo');
    expect(documentReviewStatusText('same_person'), 'Misma persona');
    expect(documentReviewKindText('driver_license'), 'Licencia de conducir');
    expect(documentReviewLinkedText(null, 0), 'sin cuenta vinculada');
    expect(documentReviewLinkedText({'code': 'D4E5F6', 'environment': 'production'}, 3),
        'cuenta D4E5F6 de Producción (+2 más)');
    expect(documentReviewLinkedText({'code': null, 'environment': 'production'}, 1),
        contains('sin acceso para verla'));
  });

  test('en modo sombra dice qué habría pasado', () {
    expect(documentReviewEffectText(_case('1', blocks: true, isBlocking: true)), contains('no puede ponerse en línea'));
    expect(documentReviewEffectText(_case('1', blocks: true)), contains('habría impedido'));
    expect(documentReviewEffectText(_case('1')), 'No bloquea al conductor.');
    expect(documentReviewEffectText(_case('1', status: 'approved')), '');
  });

  testWidgets('lista casos sin nombres ni números completos y muestra el gasto', (tester) async {
    await tester.pumpWidget(_host(AdminDocumentReviewSection(
      loader: (status) async => {
        'shadow_enabled': true,
        'enforce_enabled': false,
        'monthly_cap': 300,
        'reads_this_month': 4,
        'cost_this_month_usd': 0.0036,
        'pending_reads': 2,
        'counts': {'pending': 2},
        'cases': [_case('c1', blocks: true), _case('c2')],
      },
    )));
    await tester.pumpAndSettle();
    await _more(tester);
    expect(find.textContaining('Lecturas este mes: 4 de 300'), findsOneWidget);
    expect(find.textContaining('US\$ 0.0036'), findsOneWidget);
    expect(find.textContaining('termina en …789'), findsNWidgets(2));
    expect(find.textContaining('cuenta D4E5F6 de Prueba'), findsOneWidget);
    expect(find.textContaining('habría impedido'), findsOneWidget);
  });

  testWidgets('resolver pide confirmación y manda el estado elegido', (tester) async {
    final resolved = <String>[];
    await tester.pumpWidget(_host(AdminDocumentReviewSection(
      loader: (status) async => {
        'shadow_enabled': true,
        'enforce_enabled': true,
        'cases': [_case('c1', blocks: true, isBlocking: true)],
      },
      resolver: (id, status) async => resolved.add('$id:$status'),
    )));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('document-review-same-c1')));
    await tester.tap(find.byKey(const ValueKey('document-review-same-c1')));
    await tester.pumpAndSettle();
    expect(find.textContaining('misma persona con dos cuentas'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(resolved, isEmpty);
    await tester.ensureVisible(find.byKey(const ValueKey('document-review-approve-c1')));
    await tester.tap(find.byKey(const ValueKey('document-review-approve-c1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('document-review-confirm')));
    await tester.pumpAndSettle();
    expect(resolved, ['c1:approved']);
  });

  testWidgets('filtros por estado recargan la lista', (tester) async {
    final asked = <String>[];
    await tester.pumpWidget(_host(AdminDocumentReviewSection(
      loader: (status) async {
        asked.add(status);
        return {'shadow_enabled': true, 'cases': <dynamic>[]};
      },
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('document-review-filter-approved')));
    await tester.pumpAndSettle();
    expect(asked, ['pending', 'approved']);
  });

  testWidgets('con el nombre se puede abrir la ficha; en solo lectura no se resuelve', (tester) async {
    final opened = <String>[];
    await tester.pumpWidget(_host(AdminDocumentReviewSection(
      canEdit: false,
      loader: (status) async => {'cases': [_case('c1')]},
      people: (cases, decisions) async => {
        for (final c in cases) c: {'driver_id': 'd1', 'name': 'Conductor Uno'},
      },
      onOpenDriver: opened.add,
    )));
    await tester.pumpAndSettle();
    expect(find.text('Conductor Uno'), findsOneWidget);
    expect(find.byKey(const ValueKey('document-review-approve-c1')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('document-review-open-c1')));
    expect(opened, ['d1']);
  });

  testWidgets('el operador de ciudad resuelve, sin las herramientas de todas las ciudades', (tester) async {
    await tester.pumpWidget(_host(AdminDocumentReviewSection(
      showTools: false,
      loader: (status) async => {'cases': [_case('c1')]},
    )));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('document-review-approve-c1')), findsOneWidget);
    expect(find.byKey(const ValueKey('document-review-more')), findsNothing);
  });

  testWidgets('relleno y búsqueda muestran el resultado', (tester) async {
    await tester.pumpWidget(_host(AdminDocumentReviewSection(
      loader: (status) async => {'shadow_enabled': true, 'cases': <dynamic>[]},
      backfill: () async => {'ok': true, 'queued': 4},
      scanTyped: () async => {'ok': true, 'created': 1},
      drain: () async => {'ok': true, 'processed': 0},
    )));
    await tester.pumpAndSettle();
    await _more(tester);
    await tester.tap(find.byKey(const ValueKey('document-review-backfill')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Quedaron 4'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('document-review-scan')));
    await tester.tap(find.byKey(const ValueKey('document-review-scan')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Se crearon 1'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('document-review-drain')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Se leyeron 0 de 0'), findsOneWidget);
  });

  test('no pide el número completo del documento', () {
    final section = File('lib/admin_document_review_section.dart').readAsStringSync();
    expect(section, isNot(contains('number_hmac')));
  });
}
