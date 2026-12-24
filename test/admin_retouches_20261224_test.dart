import 'package:adminexpress/admin_marketplace_requirements.dart';
import 'package:adminexpress/admin_module_ui.dart';
import 'package:adminexpress/core/admin_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('requisitos es la ventana común y conserva añadir y las acciones de cada fila', (tester) async {
    final calls = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AdminRequirementsView(
          zones: const [{'id': 'z1', 'city': 'Iquique', 'country': 'Chile'}],
          requirements: const [{'id': 'r1', 'label': 'Carné del dueño', 'required': true, 'active': true}],
          zoneId: 'z1',
          loading: false,
          onSelectZone: (_) async {},
          onAdd: () => calls.add('add'),
          onEdit: (_) => calls.add('edit'),
          onDelete: (_) => calls.add('delete'),
          onToggle: (_) => calls.add('toggle'),
        ),
      ),
    ));
    expect(find.byType(AdminWindow), findsOneWidget);
    expect(find.text('Cerrar'), findsOneWidget);
    expect(find.text('Iquique · Chile'), findsOneWidget);
    await tester.tap(find.text('Añadir'));
    for (final option in const ['Editar', 'Desactivar', 'Eliminar']) {
      await tester.tap(find.byIcon(Icons.more_vert_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text(option));
      await tester.pumpAndSettle();
    }
    expect(calls, ['add', 'edit', 'toggle', 'delete']);
  });

  testWidgets('la tabla común deja sin línea solo la última fila', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AdminBoard<String>(
          rows: const ['uno', 'dos'],
          searchHint: 'Buscar',
          searchText: (r) => r,
          tabs: [AdminBoardTab('all', 'Todos', (_) => true)],
          row: (_, r) => AdminRow(title: r),
          empty: 'Nada',
        ),
      ),
    ));
    Border? line(String title) {
      final box = tester.widget<Container>(find
          .ancestor(of: find.text(title), matching: find.byWidgetPredicate((w) => w is Container && w.decoration != null))
          .first);
      return (box.decoration! as BoxDecoration).border as Border?;
    }

    expect(line('uno'), isNotNull);
    expect(find.ancestor(of: find.text('dos'), matching: find.byType(AdminLastRow)), findsOneWidget);
    expect(find.ancestor(of: find.text('uno'), matching: find.byType(AdminLastRow)), findsNothing);
  });
}
