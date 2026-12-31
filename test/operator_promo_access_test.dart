import 'package:adminexpress/admin_benefits.dart' show PromoAction;
import 'package:adminexpress/admin_driver_championship.dart';
import 'package:adminexpress/admin_operator_permissions.dart';
import 'package:adminexpress/admin_promo_access.dart';
import 'package:adminexpress/admin_promos_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

AdminPromoAccess _operator(Set<String> keys) => AdminPromoAccess.forOperator(keys.contains);

Future<void> _show(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1200, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
  await tester.pumpAndSettle();
}

void main() {
  test('«Ver» no abre ningún cambio', () {
    final a = _operator({'benefits.view', 'passenger_ads.view'});
    expect([a.operator, a.programs, a.championship, a.money, a.banners, a.background, a.editHome],
        [true, false, false, false, false, false, false]);
    expect(a.home, isTrue);
  });

  test('cupones y premios piden el permiso de dinero', () {
    final edit = _operator({'benefits.view', 'benefits.edit'});
    expect([edit.programs, edit.championship, edit.money], [false, true, false]);
    final money = _operator({'benefits.view', 'benefits.money'});
    expect([money.programs, money.championship, money.money], [true, false, true]);
  });

  test('banners: vale «marketplace.edit», pero el fondo y el inicio no', () {
    final a = _operator({'marketplace.view', 'marketplace.edit'});
    expect([a.banners, a.background, a.editHome, a.home], [true, false, false, false]);
    expect(_operator({'passenger_ads.view', 'marketplace.view'}).home, isFalse);
  });

  test('el cobro de los anuncios pide su permiso, también con «marketplace.edit»', () {
    expect(_operator({'passenger_ads.view', 'passenger_ads.edit'}).adMoney, isFalse);
    expect(_operator({'marketplace.view', 'marketplace.edit'}).adMoney, isFalse);
    expect(_operator({'passenger_ads.view', 'passenger_ads.money'}).adMoney, isTrue);
    expect(const AdminPromoAccess.central(canEdit: true, banners: true).adMoney, isTrue);
  });

  test('el principal no cambia', () {
    const a = AdminPromoAccess.central(canEdit: true, banners: true);
    expect([a.operator, a.programs, a.championship, a.money, a.banners, a.background, a.home],
        [false, true, true, true, true, true, false]);
  });

  test('Niveles y Campeonato: el operador por «benefits»; los demás, como antes', () {
    expect(promoSectionModule(25, 'operator', 'benefits'), 'benefits');
    expect(promoSectionModule(29, 'operator', 'benefits'), 'benefits');
    expect(promoSectionModule(25, 'super_admin', 'benefits'), 'driver_priority');
    expect(promoSectionModule(29, 'super_admin', 'benefits'), 'fares');
    expect(promoSectionModule(29, 'zone_monitor', 'benefits'), 'fares');
    expect(promoSectionModule(35, 'super_admin', 'benefits'), 'benefits');
  });

  test('filas «Cupones y premios» y «Banners e inicio de la app»', () {
    const catalog = [
      OperatorPermission(key: 'benefits.view', moduleKey: 'benefits', group: 'g', label: 'l'),
      OperatorPermission(key: 'passenger_ads.view', moduleKey: 'passenger_ads', group: 'g', label: 'l'),
    ];
    expect(operatorRows(catalog).map((r) => r.name), ['Cupones y premios', 'Banners e inicio de la app']);
  });

  testWidgets('el operador no cambia el reto de todas las ciudades ni, sin dinero, un campeonato con premio', (tester) async {
    Future<dynamic> rpc(String name, Map<String, dynamic> params) async => switch (name) {
          'admin_benefit_program_list' => params['p_type'] == 'driver_challenge'
              ? [
                  {'id': 'r1', 'name': 'Reto global', 'state': 'active', 'config': {'zone_scope': 'all'}}
                ]
              : [],
          'admin_driver_championship_list' => [
              {'id': 'k1', 'title': 'Copa', 'state': 'active', 'first_prize': 'Moto'}
            ],
          _ => [],
        };
    await _show(
        tester,
        AdminPromosList(
          zoneId: 'z',
          programsChannel: 'production',
          bannersChannel: 'production',
          championshipChannel: 'production',
          canEditPrograms: true,
          canEditChampionship: true,
          canMoney: false,
          ownZoneOnly: true,
          rpc: rpc,
          onAction: (Promo p, PromoAction a) async {},
        ));
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byIcon(Icons.more_vert_rounded).at(i));
      await tester.pumpAndSettle();
      expect(find.text('Ver'), findsOneWidget);
      expect(find.text('Editar'), findsNothing);
      expect(find.text('Apagar'), findsNothing);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('sin dinero no se edita ni finaliza un campeonato con premio', (tester) async {
    Future<dynamic> rpc(String name, Map<String, dynamic> params) async => name == 'admin_driver_championship_list'
        ? [
            {'id': 'k', 'title': 'Copa', 'service_key': '*', 'state': 'active', 'first_prize': 'Moto',
              'starts_at': '2030-01-01T12:00:00Z', 'ends_at': '2030-01-31T12:00:00Z'}
          ]
        : {'rows': []};
    await _show(tester, AdminDriverChampionshipPage(channel: 'production', zoneId: 'z', canMoney: false, rpc: rpc));
    expect(find.text('Editar'), findsNothing);
    await tester.tap(find.byTooltip('Más'));
    await tester.pumpAndSettle();
    expect(find.text('Finalizar'), findsNothing);
  });
}
