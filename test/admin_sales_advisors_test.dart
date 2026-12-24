import 'package:adminexpress/admin_sales_advisors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<dynamic> _rpc(String name, Map<String, dynamic> params) async => {
      'advisors': [
        {'id': 'a1', 'name': 'Laura Demo', 'code': 'LAURA-7K3', 'active': true, 'has_account': true,
          'today': 1, 'attributed': 31, 'registered': 24, 'to_pay': 9, 'paid': 20}
      ],
      'payouts_to_pay': [
        {'payout_id': 'p1', 'advisor': 'Laura Demo', 'amount': 2, 'role': 'driver'}
      ],
    };

Future<void> _show(WidgetTester tester, bool canEdit) async {
  tester.view.physicalSize = const Size(1200, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: AdminSalesAdvisorsPage(canEdit: canEdit, rpc: _rpc))));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('cifras, por atender y menú del asesor; el pago pide confirmación con el monto', (tester) async {
    await _show(tester, true);
    expect(find.text('31'), findsOneWidget);
    expect(find.text('Bs 9'), findsOneWidget);
    expect(find.text('Nuevo asesor'), findsOneWidget);
    await tester.tap(find.text('Marcar pagado'));
    await tester.pumpAndSettle();
    expect(find.text('Pagar Bs 2 a Laura Demo'), findsNWidgets(2));
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pumpAndSettle();
    for (final label in ['Editar', 'Subir foto', 'Copiar su enlace', 'Credencial con QR', 'Abrir su página']) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('en solo lectura no se crea, edita ni paga', (tester) async {
    await _show(tester, false);
    expect(find.text('Nuevo asesor'), findsNothing);
    expect(find.text('Marcar pagado'), findsNothing);
  });
}
