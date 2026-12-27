import 'package:adminexpress/admin_auto_approval_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child)));

Map<String, dynamic> _row(String id, String decision, List<String> reasons, {String? outcome}) => {
      'id': id,
      'created_at': '2026-12-07T10:00:00Z',
      'mode': 'shadow',
      'decision': decision,
      'reasons': reasons,
      'human_outcome': outcome,
      'account_code': 'A1B2C3',
      'face_similarity': 0.91,
      'face_liveness': 0.97,
      'name_ratio': 1.0,
      'identity_confidence': 0.9,
      'license_confidence': 0.85,
    };

void main() {
  test('motivos legibles con carné o licencia', () {
    expect(autoApprovalReasonText('identity_expired'), 'Carné: vencido');
    expect(autoApprovalReasonText('license_number_mismatch'), 'Licencia: el número leído no coincide con el tecleado');
    expect(autoApprovalReasonText('identity_odd_look'), 'Carné: no se ve como uno oficial');
    expect(autoApprovalReasonText('face_unavailable'), 'Verificación facial no disponible');
    expect(autoApprovalReasonText('names_differ'), contains('nombre'));
    for (final code in ['rejected', 'review', 'number_mismatch', 'expired', 'data_missing']) {
      expect(autoApprovalReasonText('socure_$code'), isNot(contains('_')));
    }
    expect(autoApprovalReasonsText([]), 'Todo coincide');
    expect(autoApprovalDecisionText('would_approve', 'shadow'), 'Habría aprobado (sombra)');
    expect(autoApprovalDecisionText('manual_review', 'real'), 'Revisión manual');
    expect(autoApprovalDecisionText('photo_retry', 'real'), 'Se le pidió otra foto de perfil');
    expect(autoApprovalOutcomeText(null), 'Sin resultado todavía');
  });

  testWidgets('muestra el modo, el uso y las decisiones sin nombres ni números', (tester) async {
    await tester.pumpWidget(_host(AdminAutoApprovalSection(
      loader: (mode) async => {
        'shadow_enabled': true,
        'real_enabled': false,
        'luxand_calls_this_month': 4,
        'luxand_monthly_cap': 120,
        'waiting_for_data': 2,
        'metrics': {'would_approve': 1, 'manual_review': 1},
        'decisions': [
          _row('d1', 'would_approve', const []),
          _row('d2', 'manual_review', const ['identity_expired', 'face_unavailable'], outcome: 'approved'),
        ],
      },
    )));
    await tester.pumpAndSettle();
    expect(find.textContaining('4 de 120'), findsOneWidget);
    expect(find.text('Habría aprobado: 1 (una persona coincidió 0, no coincidió 0, pendientes 0)'), findsOneWidget);
    expect(find.textContaining('Carné: vencido'), findsOneWidget);
    expect(find.textContaining('Una persona aprobó'), findsOneWidget);
    expect(find.textContaining('91 %'), findsWidgets);
  });

  testWidgets('sin decisiones lo dice', (tester) async {
    await tester.pumpWidget(_host(AdminAutoApprovalSection(
      loader: (mode) async => {'shadow_enabled': false, 'decisions': []},
    )));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('auto-approval-empty')), findsOneWidget);
  });

  testWidgets('evaluar pendientes llama al servidor y avisa cuántos', (tester) async {
    var called = 0;
    await tester.pumpWidget(_host(AdminAutoApprovalSection(
      loader: (mode) async => {'shadow_enabled': true, 'decisions': []},
      evaluate: () async {
        called++;
        return {'ok': true, 'results': [{}, {}]};
      },
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('auto-approval-evaluate')));
    await tester.pumpAndSettle();
    expect(called, 1);
    expect(find.textContaining('Se revisaron 2'), findsOneWidget);
  });

  testWidgets('la insignia de la ficha solo aparece si hay decisión', (tester) async {
    await tester.pumpWidget(_host(AdminAutoApprovalBadge(driverId: 'x', loader: (_) async => null)));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('auto-approval-badge')), findsNothing);
    await tester.pumpWidget(_host(AdminAutoApprovalBadge(
      key: const ValueKey('con-decision'),
      driverId: 'x',
      loader: (_) async => {'decision': 'manual_review', 'mode': 'shadow', 'reasons': ['license_expired']},
    )));
    await tester.pumpAndSettle();
    expect(find.textContaining('Licencia: vencido'), findsOneWidget);
  });
}
