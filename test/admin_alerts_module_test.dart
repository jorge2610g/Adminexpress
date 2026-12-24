import 'package:adminexpress/admin_alerts_emergencies.dart';
import 'package:adminexpress/admin_alerts_module.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(List<Map<String, dynamic>> rows, {bool canResolve = true, List<String>? resolved}) => MaterialApp(
      home: Scaffold(
        body: AdminAlertsFrame(
          revision: 0,
          loadAlerts: () async => rows,
          onOpenAlert: (_) {},
          child: AdminEmergenciesTab(
            loadDetail: (_) async => {
              'passenger': {'id': 'p1', 'name': 'Carla Núñez', 'phone': '+56 9 5550 0220'},
              'driver': {'name': 'Julio Araya', 'phone': '+56 9 5550 0101', 'vehicle': 'Honda CB125', 'plate': 'PXKT-41'},
              'trip': {'category': 'motorcycle', 'origin': 'Ramírez 940', 'destination': 'Zofri'},
            },
            onResolve: (id) async {
              resolved?.add(id);
              return true;
            },
            onOpen: (_) {},
            canResolve: canResolve,
          ),
        ),
      ),
    );

void main() {
  const alert = {'id': 'a1', 'user_name': 'Carla Núñez', 'status': 'open'};

  testWidgets('cada emergencia muestra gente, viaje y «Resolver emergencia»', (tester) async {
    final resolved = <String>[];
    await tester.pumpWidget(_app([alert], resolved: resolved));
    await tester.pumpAndSettle();
    expect(find.text('1 emergencia abierta'), findsOneWidget);
    expect(find.text('Activar sonido'), findsOneWidget);
    expect(find.textContaining('Viaje en moto con Julio Araya'), findsOneWidget);
    expect(find.text('Honda CB125 · PXKT-41'), findsOneWidget);
    expect(find.text('Llamar al conductor'), findsOneWidget);
    await tester.ensureVisible(find.text('Resolver emergencia'));
    await tester.tap(find.text('Resolver emergencia'));
    await tester.pumpAndSettle();
    expect(resolved, ['a1']);
  });

  testWidgets('sin permiso no se puede resolver y sin alertas lo dice', (tester) async {
    await tester.pumpWidget(_app([alert], canResolve: false));
    await tester.pumpAndSettle();
    expect(find.text('Resolver emergencia'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_app(const []));
    await tester.pumpAndSettle();
    expect(find.text('Sin emergencias'), findsOneWidget);
    expect(find.text('No hay emergencias.'), findsOneWidget);
  });
}
