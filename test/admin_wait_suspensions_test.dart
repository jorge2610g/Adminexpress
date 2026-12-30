import 'package:adminexpress/admin_rules.dart';
import 'package:adminexpress/admin_wait_suspensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

Map<String, dynamic> _row(String id, {bool review = false, bool active = true, String zone = 'Iquique'}) => {
      'id': id,
      'passenger_name': 'Pasajero $id',
      'passenger_phone': '+56 9 0000 0001',
      'driver_name': 'Luis Demo',
      'zone_name': zone,
      'distance_km': 3.4,
      'eta_minutes': 11,
      'elapsed_minutes': 5,
      'cancel_reason': 'Demora',
      'occurrence': review ? 3 : 1,
      'requires_admin': review,
      'active': active,
      'suspended_until': '2030-01-02T15:00:00Z',
    };

Future<void> _show(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(390, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
  await tester.pumpAndSettle();
}

void main() {
  test('hasta cuándo, en palabras', () {
    final now = DateTime(2026, 12, 30, 10);
    final at = DateTime(2026, 12, 31, 15, 40).toUtc().toIso8601String();
    expect(waitSuspensionUntil({'active': true, 'suspended_until': at}, now), 'Hasta mañana 15:40');
    expect(waitSuspensionUntil({'active': true, 'requires_admin': true}, now), 'Espera tu revisión');
    expect(waitSuspensionUntil({'active': false}, now), 'Suspensión terminada');
  });

  testWidgets('lista de la ciudad y reactivar con nota', (tester) async {
    final sent = <String>[];
    await _show(
        tester,
        AdminWaitSuspensions(
          channel: 'preview',
          canLift: true,
          zoneName: 'Iquique',
          loader: (_) async => [_row('a', review: true), _row('b', active: false), _row('c', zone: 'Trinidad')],
          lifter: (id, note, channel) async => sent.add('$id|$note|$channel'),
        ));
    expect(find.text('Pasajero a'), findsOneWidget);
    expect(find.text('Vez 3'), findsOneWidget);
    expect(find.text('Espera tu revisión'), findsOneWidget);
    expect(find.text('Pasajero c'), findsNothing);
    expect(find.text('Reactivar'), findsOneWidget);
    await tester.tap(find.text('Reactivar'));
    await tester.pumpAndSettle();
    expect(sent, isEmpty);
    await tester.enterText(find.byType(TextField), ' Explicó el motivo ');
    await tester.tap(find.widgetWithText(FilledButton, 'Reactivar').last);
    await tester.pumpAndSettle();
    expect(sent, ['a|Explicó el motivo|preview']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sin permiso no hay botón', (tester) async {
    await _show(tester, AdminWaitSuspensions(channel: 'preview', canLift: false, loader: (_) async => [_row('a')]));
    expect(find.text('Pasajero a'), findsOneWidget);
    expect(find.text('Reactivar'), findsNothing);
  });

  testWidgets('vacío, error y base sin la función', (tester) async {
    await _show(tester, AdminWaitSuspensions(key: const ValueKey(1), channel: 'preview', canLift: true, loader: (_) async => []));
    expect(find.text('No hay suspendidos por cancelar.'), findsOneWidget);
    await _show(
        tester,
        AdminWaitSuspensions(
            key: const ValueKey(2), channel: 'preview', canLift: true, loader: (_) async => throw Exception('x')));
    expect(find.text('Reintentar'), findsOneWidget);
    await _show(
        tester,
        AdminWaitSuspensions(
            key: const ValueKey(3),
            channel: 'preview',
            canLift: true,
            loader: (_) async => throw const PostgrestException(message: 'no existe', code: 'PGRST202')));
    expect(find.textContaining('cuando se actualice la base de datos'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('conductor suspendido: sus datos, filtro por papel y reactivar', (tester) async {
    final row = {
      ..._row('d'),
      'suspended_role': 'driver',
      'passenger_cancelled': true,
      'driver_phone': '+56 9 0000 0002',
    };
    Future<void> open(String? role) => _show(
        tester,
        AdminWaitSuspensions(
          key: ValueKey('role-$role'),
          channel: 'preview',
          canLift: true,
          role: role,
          loader: (_) async => [row, _row('p')],
          lifter: (id, note, channel) async {},
        ));

    await open('passenger');
    expect(find.text('Pasajero p'), findsOneWidget);
    expect(find.text('Luis Demo'), findsNothing);

    await open('driver');
    expect(find.text('Luis Demo'), findsOneWidget);
    expect(find.text('Conductor'), findsOneWidget);
    expect(find.textContaining('+56 9 0000 0002'), findsOneWidget);
    expect(find.textContaining('Pasajero: Pasajero d'), findsOneWidget);
    expect(find.textContaining('Canceló el pasajero'), findsOneWidget);
    expect(find.text('Pasajero p'), findsNothing);
    await tester.tap(find.text('Reactivar'));
    await tester.pumpAndSettle();
    expect(find.text('Podrá volver a conectarse desde ahora.'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Reactivar').last);
    await tester.pumpAndSettle();
    expect(find.text('Luis Demo puede volver a conectarse.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('el interruptor tiene su nombre', () {
    expect(adminRuleTitle('far_driver_warning_enabled'), 'Aviso de conductor lejos');
  });
}
