import 'dart:io';

import 'package:adminexpress/core/admin_controls.dart';
import 'package:adminexpress/admin_config_pages.dart';
import 'package:adminexpress/admin_rules.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _rule(String key, String env, bool on, {String? zone, String? country}) =>
    {'switch_key': key, 'environment': env, 'enabled': on, 'zone_id': zone, 'country_code': country};

AdminRulesController _rules(List<Map<String, dynamic>> rules, [List<String>? saved]) => AdminRulesController(
      loader: () async => {
        'rules': rules,
        'zones': [
          {'id': 'iq', 'name': 'Iquique', 'country_code': 'CL'},
          {'id': 'tr', 'name': 'Trinidad', 'country_code': 'BO'},
        ],
        'log': [
          {'switch_key': 'driver_withdrawals_enabled', 'enabled': true, 'scope_environment': 'production',
           'scope_zone_name': 'Trinidad', 'who': 'Admin', 'created_at': '2026-12-12T12:00:00Z'},
        ],
      },
      saver: (k, e, z, v) async => saved?.add('$k|$e|$z|$v'),
    );

Future<void> _show(WidgetTester tester, Widget page, {double width = 390}) async {
  tester.view.physicalSize = Size(width, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: page)));
  await tester.pumpAndSettle();
}

class _Server {
  _Server(this.row);
  final Map<String, dynamic> row;
  final calls = <String, Map<String, dynamic>?>{};
  Future<dynamic> call(String name, Map<String, dynamic>? params) async {
    if (name == 'admin_settings_get') return row;
    calls[name] = params;
    return null;
  }
}

void main() {
  testWidgets('identidad en Chile: Socure o fotos a mano, solo en ciudades de Chile', (tester) async {
    final saved = <String>[];
    final rules = _rules([
      _rule('socure_docv_enabled', 'preview', true),
      _rule('auto_approval_shadow_enabled', 'preview', true),
      _rule('doc_review_shadow_enabled', 'preview', true),
    ], saved);
    await rules.load();
    Widget card(String env, String? zone) => ListenableBuilder(
        listenable: rules,
        builder: (_, __) => AdminSocureModeCard(rules: rules, environment: env, zoneId: zone, canEdit: true));

    await _show(tester, card('production', 'tr'));
    expect(find.text('Verificar identidad en Chile'), findsNothing);

    await _show(tester, card('preview', 'iq'));
    expect(find.text('Socure'), findsOneWidget);
    expect(find.textContaining('Socure todavía no funciona aquí'), findsNothing);

    await _show(tester, card('production', 'iq'));
    await tester.tap(find.text('Fotos a mano'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Socure').last);
    await tester.pumpAndSettle();
    expect(saved, ['socure_docv_enabled|production|iq|true']);
  });

  test('gana la ciudad, luego el país, luego todas; sin regla está apagado', () async {
    final r = _rules([
      _rule('a', 'production', true),
      _rule('a', 'production', false, country: 'BO'),
      _rule('b', 'production', false),
      _rule('b', 'production', true, zone: 'tr'),
    ]);
    await r.load();
    expect(r.enabled('a', 'production', 'iq'), isTrue);
    expect(r.enabled('a', 'production', 'tr'), isFalse);
    expect(r.enabled('b', 'production', 'tr'), isTrue);
    expect(r.enabled('b', 'production', 'iq'), isFalse);
    expect(r.enabled('a', 'preview', 'iq'), isFalse);
  });

  test('Producción cambia solo la ciudad; Prueba cambia todas salvo regla propia', () async {
    final saved = <String>[];
    final r = _rules([_rule('b', 'preview', true, country: 'CL')], saved);
    await r.load();
    await r.set('production', 'tr', {'a': true});
    await r.set('preview', 'tr', {'a': true});
    await r.set('preview', 'iq', {'b': false});
    await r.set('preview', 'iq', {'b': true}); // ya está así: no escribe
    expect(saved, ['a|production|tr|true', 'a|preview|null|true', 'b|preview|iq|false']);
    await expectLater(r.set('production', null, {'a': true}), throwsA(anything));
  });

  testWidgets('el interruptor escribe en la ciudad elegida y «Otras ciudades» en la suya', (tester) async {
    final saved = <String>[];
    await _show(
        tester,
        AdminRulesPage(
          title: 'T', subtitle: '', channel: 'production', zoneId: 'iq', canEdit: true,
          controller: _rules([], saved),
          groups: const [AdminRuleGroup('G', ['driver_withdrawals_enabled'])],
        ));
    expect(find.textContaining('Iquique · Producción'), findsOneWidget);
    await tester.tap(find.byType(AdminSwitch));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Otras ciudades'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.byType(AdminSwitch)).at(1));
    await tester.pumpAndSettle();
    expect(saved, ['driver_withdrawals_enabled|production|iq|true', 'driver_withdrawals_enabled|production|tr|true']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sin permiso no se puede cambiar', (tester) async {
    await _show(
        tester,
        AdminRulesPage(
          title: 'T', subtitle: '', channel: 'production', zoneId: 'iq', canEdit: false,
          controller: _rules([]),
          groups: const [AdminRuleGroup('G', ['driver_withdrawals_enabled'])],
        ));
    expect(tester.widget<AdminSwitch>(find.byType(AdminSwitch)).onChanged, isNull);
  });

  test('guardar manda solo lo tocado y conserva el resto', () async {
    final s = _Server({'currency': 'BOB', 'dispatch_mode': 'broadcast', 'offer_timeout_seconds': 20,
      'commission_percent': 7, 'search_timeout_seconds': 180, 'sos_enabled': false});
    await AdminGlobalSettings(s.call).save({'offer_timeout_seconds': 25});
    expect(s.calls.keys, ['admin_settings_update']);
    expect(s.calls.values.single!['p_offer_timeout_seconds'], 25);
    expect(s.calls.values.single!['p_commission_percent'], 7);
    expect(s.calls.values.single!.length, 18);
    s.calls.clear();
    await AdminGlobalSettings(s.call).save({'search_timeout_seconds': 200});
    expect(s.calls.keys, ['admin_advanced_settings_update']);
    expect(s.calls.values.single!['p_sos_enabled'], isFalse);
    expect(s.calls.values.single!.length, 26);
  });

  testWidgets('Búsqueda: valida límites y guarda', (tester) async {
    final s = _Server({'fixed_dispatch_seconds': 30, 'search_timeout_seconds': 180, 'dispatch_mode': 'broadcast'});
    await _show(tester, AdminSearchRulesPage(canEdit: true, settings: AdminGlobalSettings(s.call)));
    expect(find.text('Empieza a · km'), findsNothing);
    await tester.enterText(find.byKey(const ValueKey('setting-fixed_dispatch_seconds')), '5');
    await tester.tap(find.byKey(const ValueKey('settings-save')));
    await tester.pump();
    expect(find.textContaining('entre 10 y 120'), findsWidgets);
    expect(s.calls, isEmpty);
    await tester.enterText(find.byKey(const ValueKey('setting-fixed_dispatch_seconds')), '40');
    await tester.tap(find.byKey(const ValueKey('settings-save')));
    await tester.pumpAndSettle();
    expect(s.calls, {'admin_fixed_dispatch_seconds_set_v1': {'p_seconds': 40}});
    expect(tester.takeException(), isNull);
  });

  testWidgets('mantenimiento pide confirmación antes de bloquear la app', (tester) async {
    final s = _Server({'maintenance_mode': false, 'maintenance_message': 'x'});
    await _show(tester,
        AdminConfigurationPage(canEdit: true, showLog: true, settings: AdminGlobalSettings(s.call), rules: _rules([])));
    expect(find.text('¿Dónde está cada ajuste?'), findsNothing);
    expect(find.text('Retiro de saldo del conductor'), findsOneWidget);
    await tester.tap(find.byType(AdminSwitch));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('settings-save')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(s.calls, isEmpty);
    await tester.tap(find.byKey(const ValueKey('settings-save')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('maintenance-confirm')));
    await tester.pumpAndSettle();
    expect(s.calls['admin_advanced_settings_update']!['p_maintenance_mode'], isTrue);
  });

  testWidgets('las pestañas de un módulo caben en el teléfono y cambian de página', (tester) async {
    var selected = 0;
    await _show(
        tester,
        StatefulBuilder(
          builder: (_, set) => AdminModuleTabs(
            selected: selected,
            onSelected: (i) => set(() => selected = i),
            tabs: [
              for (final t in ['Solicitudes', 'Por revisar', 'Aprobación automática'])
                AdminModuleTab(t, Icons.tune, (_) => Text('Página $t')),
            ],
          ),
        ),
        width: 360);
    await tester.tap(find.text('Por revisar'));
    await tester.pumpAndSettle();
    expect(find.text('Página Por revisar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('cada interruptor está en un módulo y tiene su texto', () {
    final source = [
      'lib/admin_panel.dart',
      'lib/admin_config_pages.dart',
      'lib/admin_pricing_extras.dart',
      'lib/admin_pricing_modes.dart',
      'lib/admin_pricing_places.dart',
      'lib/admin_pricing_rules.dart',
    ].map((f) => File(f).readAsStringSync()).join();
    for (final key in adminRuleTexts.keys.where((k) => k != 'passenger_service_bar_enabled')) {
      expect(source, contains("'$key'"), reason: key);
    }
  });
}
