import 'package:adminexpress/admin_benefits.dart' show PromoAction;
import 'package:adminexpress/admin_driver_championship.dart';
import 'package:adminexpress/admin_driver_levels.dart';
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

  test('cupones de regalo: una fila por campaña', () {
    final list = promosFromGifts([
      {'campaign': 'Navidad', 'discount_type': 'percent', 'value': 20, 'status': 'used'},
      {'campaign': 'Navidad', 'discount_type': 'percent', 'value': 20, 'status': 'available'},
      {'campaign': 'Invierno', 'discount_type': 'fixed', 'value': 500, 'status': 'expired'},
    ]);
    expect(list.map((p) => (p.name, p.usage, p.running)), [('Navidad', '1 de 2 usados', true), ('Invierno', '0 de 1 usados', false)]);
    expect(list.first.detail, '20 % · 2 códigos para repartir');
  });

  testWidgets('el banner se puede eliminar desde la lista', (tester) async {
    final seen = <(String, PromoAction)>[];
    await _show(tester, _list(seen: seen));
    await tester.tap(find.byIcon(Icons.more_vert_rounded).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();
    expect(seen, [('b1', PromoAction.delete)]);
  });

  testWidgets('Niveles: las reglas se cambian en una ventana y usan las mismas RPC', (tester) async {
    final calls = <String, Map<String, dynamic>>{};
    await _show(tester, AdminDriverLevelsPage(channel: 'production', zoneId: 'z', canEditSettings: true, rpc: (n, p) async {
      calls[n] = p;
      return switch (n) {
        'admin_driver_level_settings_get_v1' => {'pro_min_trips': 40, 'dispatch_priority_enabled': true},
        'admin_driver_levels_v1' => [
            {'name': 'Ana', 'level': 'pro', 'metrics': {'trips': 50}}
          ],
        _ => null,
      };
    }));
    expect(find.text('Ana'), findsOneWidget);
    expect(find.text('40 viajes'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.text('Cambiar reglas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect((calls['admin_driver_level_settings_update_v1']!['p'] as Map)['pro_min_trips'], 40);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('Campeonato: tarjeta, barras hacia la meta y Editar en ventana', (tester) async {
    Future<dynamic> rpc(String n, Map<String, dynamic> p) async => n == 'admin_driver_championship_list'
        ? [
            {'id': 'k', 'title': 'Copa', 'service_key': '*', 'state': 'active', 'goal_first': 50, 'starts_at': '2030-01-01T12:00:00Z', 'ends_at': '2030-01-31T12:00:00Z'}
          ]
        : {
            'rows': [
              {'position': 1, 'name': 'Ana', 'rides': 25}
            ]
          };
    await _show(tester, AdminDriverChampionshipPage(channel: 'production', zoneId: 'z', rpc: rpc));
    expect(find.text('Copa'), findsOneWidget);
    expect(find.text('de 50'), findsOneWidget);
    expect(tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value, 0.5);
    await tester.tap(find.text('Editar'));
    await tester.pumpAndSettle();
    expect(find.text('Guardar campeonato'), findsOneWidget);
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
