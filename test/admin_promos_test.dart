import 'package:adminexpress/admin_benefits.dart' show PromoAction;
import 'package:adminexpress/admin_promos_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<dynamic> _rpc(String name, Map<String, dynamic> params) async => switch (name) {
      'admin_benefit_program_list' => params['p_type'] == 'coupon'
          ? [
              {'id': 'c1', 'name': 'Bienvenida', 'state': 'active', 'config': {'uses': 4}}
            ]
          : params['p_type'] == 'driver_challenge'
              ? [
                  {'id': 'r1', 'name': 'Reto semanal', 'state': 'closed', 'config': {}}
                ]
              : [],
      'admin_landing_banners_list_v2' => [
          {'id': 'b1', 'title': 'Pizza', 'active': true}
        ],
      _ => [],
    };

Future<void> _show(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1200, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
  await tester.pumpAndSettle();
}

AdminPromosList _list({bool canEdit = true, List<(String, PromoAction)>? seen}) => AdminPromosList(
      zoneId: 'z',
      programsChannel: 'production',
      bannersChannel: 'production',
      championshipChannel: 'production',
      canEditPrograms: canEdit,
      canEditBanners: canEdit,
      rpc: _rpc,
      onAction: (p, a) async => seen?.add((p.id, a)),
    );

void main() {
  testWidgets('una sola lista con sus pestañas y el menú de cada promoción', (tester) async {
    final seen = <(String, PromoAction)>[];
    await _show(tester, _list(seen: seen));
    expect(find.text('Bienvenida'), findsOneWidget);
    expect(find.text('Pizza'), findsOneWidget);
    expect(find.text('Reto semanal'), findsNothing);
    for (final tab in ['Activas', 'Pasajeros', 'Conductores', 'Terminadas']) {
      expect(find.text(tab), findsOneWidget);
    }
    await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
    await tester.pumpAndSettle();
    expect(find.text('Quién lo usó'), findsOneWidget);
    await tester.tap(find.text('Apagar'));
    await tester.pumpAndSettle();
    expect(seen, [('c1', PromoAction.turnOff)]);
    await tester.tap(find.text('Terminadas'));
    await tester.pumpAndSettle();
    expect(find.text('Reto semanal'), findsOneWidget);
  });

  testWidgets('en solo lectura no se ofrece editar ni apagar', (tester) async {
    await _show(tester, _list(canEdit: false));
    await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
    await tester.pumpAndSettle();
    expect(find.text('Ver'), findsOneWidget);
    expect(find.text('Editar'), findsNothing);
    expect(find.text('Apagar'), findsNothing);
  });
}
