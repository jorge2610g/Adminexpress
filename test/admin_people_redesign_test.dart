import 'package:adminexpress/admin_driver_requests.dart';
import 'package:adminexpress/admin_drivers_board.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('el historial del conductor se lee en palabras', () {
    expect(driverLogText({'action': 'set_driver_approval', 'details': {'status': 'suspended'}}), 'Lo pasó a suspendido');
    expect(driverLogText({'action': 'driver_kyc_photo_review', 'details': {'to_status': 'approved', 'slot': 'front'}}), 'Aprobó el frente del carné');
    expect(driverLogText({'action': 'upsert_driver_document', 'details': {'status': 'verified'}}), 'Dejó un documento aprobado');
    expect(driverLogText({'action': 'driver_profile_change_reject', 'details': {'kind': 'phone'}}), 'Rechazó un cambio de teléfono');
    expect(driverLogText({'action': 'otra_cosa'}), 'Cambio en la ficha');
  });

  Future<List<String>> pump(WidgetTester tester, AdminRequest r, bool Function(String) can) async {
    final sent = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: RequestDetail(request: r, busy: false, can: can, onAction: (a) async => sent.add(a)),
        ),
      ),
    ));
    return sent;
  }

  testWidgets('un cambio de teléfono muestra antes y ahora, y se puede responder', (tester) async {
    final r = AdminRequest.change({
      'id': 'q', 'request_kind': 'phone', 'driver_id': 'd', 'driver_name': 'Ana Demo', 'status': 'pending',
      'old_value': '111', 'new_value': '222', 'created_at': '2026-12-20T10:00:00Z',
    });
    final sent = await pump(tester, r, (_) => true);
    expect(find.text('111'), findsOneWidget);
    expect(find.text('222'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('request-approve')));
    await tester.tap(find.byKey(const ValueKey('request-reject')));
    expect(sent, ['approve', 'reject']);
  });

  testWidgets('sin permiso no hay botones para responder', (tester) async {
    final r = AdminRequest.driver({'user_id': 'd', 'full_name': 'Ana Demo', 'vehicle_type': 'motorcycle', 'issues': ['por_revisar']});
    await pump(tester, r, (_) => false);
    expect(find.byKey(const ValueKey('request-approve')), findsNothing);
    expect(find.byKey(const ValueKey('request-reject')), findsNothing);
  });

  testWidgets('una respondida cuenta el motivo y no se vuelve a responder', (tester) async {
    final r = AdminRequest.change({
      'id': 'q', 'request_kind': 'service', 'service_key': 'parcel', 'driver_id': 'd', 'driver_name': 'Ana Demo',
      'status': 'rejected', 'reject_reason': 'Falta la foto',
    });
    await pump(tester, r, (_) => true);
    expect(find.textContaining('Falta la foto'), findsOneWidget);
    expect(find.byKey(const ValueKey('request-approve')), findsNothing);
  });
}
