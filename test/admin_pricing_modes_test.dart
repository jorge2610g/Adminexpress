import 'dart:convert';

import 'package:adminexpress/admin_detail_dialogs.dart';
import 'package:adminexpress/admin_drivers_board.dart';
import 'package:adminexpress/admin_pricing_model.dart';
import 'package:adminexpress/admin_pricing_modes.dart';
import 'package:adminexpress/admin_pricing_page.dart';
import 'package:adminexpress/admin_rules.dart';
import 'package:adminexpress/admin_services_model.dart' show svRed;
import 'package:adminexpress/core/admin_controls.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Api extends AdminModesApi {
  _Api({this.currency = 'BOB'});

  final String currency;
  bool enabled = false;
  Object? saveError;
  int version = 3;
  Json settings = {};
  final saved = <(int, Json)>[];
  final switched = <(String, String, bool)>[];
  final asked = <String>[];
  List<Json> list = [
    {'driver_id': 'd9', 'name': 'Hugo Salas', 'offered': true, 'fixed': true, 'balance': -10, 'paused': true, 'has_plan': false, 'plan': null},
  ];

  Json _data() => {
        'enabled': enabled,
        'currency': currency,
        'version': version,
        'settings': settings.isNotEmpty
            ? settings
            : {
                'percent': 10.00,
                'debt_limit': currency == 'CLP' ? 1400 : 10,
                // El servidor los sigue mandando por compatibilidad; el panel no los usa.
                'min_balance': 0,
                'low_balance': 0,
                'parcels_commission': false,
              },
        'counts': {'no_plan': 5, 'offered': 2, 'fixed': 4, 'both': 6, 'paused': 1, 'debt_total': currency == 'CLP' ? 5600 : 23.5},
      };

  @override
  Future<Json> get(String zoneId, String channel) async => _data();

  @override
  Future<Json> save(String zoneId, String channel, int version, Json sent) async {
    if (saveError != null) throw saveError!;
    saved.add((version, sent));
    settings = sent;
    this.version++;
    return _data();
  }

  @override
  Future<List<Json>> people(String zoneId, String channel, String group) async {
    asked.add(group);
    return list;
  }

  @override
  Future<void> setEnabled(String zoneId, String channel, bool value) async {
    switched.add((zoneId, channel, value));
    enabled = value;
  }
}

Future<void> _show(WidgetTester tester, _Api api,
    {String channel = 'production',
    double width = 1100,
    double height = 1800,
    VoidCallback? onOpenPlans,
    Future<void> Function(String)? onOpenDriver}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: AdminPricingModesTab(
        zoneId: 'tr',
        zoneName: 'Trinidad',
        channel: channel,
        api: api,
        onOpenPlans: onOpenPlans,
        onOpenDriver: onOpenDriver,
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

Finder _fieldNamed(String label) => find.widgetWithText(TextField, label);

Future<void> _press(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

bool _canSave(WidgetTester tester) =>
    tester
        .widget<ButtonStyleButton>(
            find.ancestor(of: find.text('Guardar'), matching: find.bySubtype<ButtonStyleButton>()))
        .onPressed !=
    null;

void main() {
  var card = <String, dynamic>{};
  final calls = <(String, Map<String, dynamic>)>[];

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
        url: 'https://modos.example',
        anonKey: 'test',
        httpClient: MockClient((request) async {
          final name = request.url.pathSegments.last;
          Object? body = [];
          if (request.url.path.contains('/rpc/')) {
            final sent = request.body.isEmpty ? null : jsonDecode(request.body);
            calls.add((name, Map<String, dynamic>.from(sent is Map ? sent : const {})));
            body = switch (name) {
              'admin_driver_detail_v2' => {
                  'user': {'full_name': 'Julio Araya', 'account_status': 'active'},
                  'driver': {'approval_status': 'approved'},
                  'vehicles': [],
                  'documents': [],
                },
              'admin_driver_summary_v1' => {
                  'row': {
                    'approval_status': 'approved',
                    'account_status': 'active',
                    'issues': ['saldo']
                  },
                },
              'admin_driver_work_card_v1' => card,
              'admin_driver_work_save_v1' => {},
              _ => [],
            };
          }
          return http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json'}, request: request);
        }));
  });
  tearDownAll(() async => Supabase.instance.dispose());
  setUp(calls.clear);

  test('la cuenta del ejemplo es la del servidor', () {
    final bob = modesExample(fare: 7, coupon: 2, percent: 10, currency: 'BOB');
    expect((bob.commission, bob.driver, bob.express), (0.7, 6.3, -1.3));
    final clp = modesExample(fare: 3500, coupon: 1000, percent: 12.35, currency: 'CLP');
    expect((clp.commission, clp.driver, clp.express), (432, 3068, -568));
    final zero = modesExample(fare: 7, coupon: 2, percent: 0, currency: 'BOB');
    expect((zero.commission, zero.driver, zero.express), (0, 7, -2));
    expect(modesExampleAmounts('BOB'), (7, 2));
    expect(modesExampleAmounts('CLP'), (3500, 1000));
  });

  test('la comisión va de 0 a 30', () {
    expect(modesPercent('0'), 0);
    expect(modesPercent('30'), 30);
    expect(modesPercent('12,5'), 12.5);
    for (final bad in ['', '-1', '30.01', '31', 'diez', 'NaN']) {
      expect(modesPercent(bad), isNull, reason: bad);
    }
  });

  testWidgets('apagado se dice que todo sigue como hoy y se puede preparar y guardar', (tester) async {
    final api = _Api();
    await _show(tester, api, onOpenPlans: () {});
    expect(find.text('Apagado en Trinidad · Producción: todo sigue como hoy. Puedes dejar todo preparado.'),
        findsOneWidget);
    expect(find.text('Apagado: los envíos siguen como hoy, sin comisión.'), findsOneWidget);
    expect(find.text('Paga su plan. Sin cupones ni adicionales.'), findsOneWidget);
    expect(find.text('Con plan: elige ofertado, precio fijo o los dos, sin comisión.\n'
        'Sin plan: recibe todos los viajes, con comisión por viaje.'), findsOneWidget);
    expect(find.text('Al llegar a este monto deja de recibir viajes hasta recargar.'), findsOneWidget);
    expect(find.text('Con plan: se queda con todo, sin comisión.'), findsOneWidget);
    expect(find.textContaining('Saldo mínimo'), findsNothing);
    expect(find.textContaining('Recarga antes'), findsNothing);
    expect(find.text('Ver los planes'), findsOneWidget);
    expect(find.text('Viaje de Bs 7 con cupón de Bs 2, sin adicionales.'), findsOneWidget);
    expect(find.text('− Bs 0,70'), findsOneWidget);
    expect(find.text('Bs 6,30'), findsOneWidget);
    expect(
        find.text(
            'A Express le queda: comisión Bs 0,70 − cupón Bs 2 = − Bs 1,30.\nExpress pone Bs 1,30 en este viaje.'),
        findsOneWidget);
    await _press(tester, 'Guardar');
    final (version, sent) = api.saved.single;
    expect(version, 3);
    expect(sent, {'percent': 10, 'debt_limit': 10, 'parcels_commission': false});
    expect([sent['percent'], sent['debt_limit']], everyElement(isA<num>()));
    expect(find.text('Precio fijo guardado.'), findsOneWidget);
    // El siguiente guardado manda la versión nueva.
    await _press(tester, 'Guardar');
    expect(api.saved.last.$1, 4);
    expect(api.switched, isEmpty);
  });

  testWidgets('el ejemplo se recalcula al escribir y los límites bloquean Guardar', (tester) async {
    final api = _Api();
    await _show(tester, api);
    await tester.enterText(_fieldNamed('Comisión de Express · %'), '30');
    await tester.pump();
    expect(find.text('Comisión Express 30 %'), findsOneWidget);
    expect(find.text('Bs 4,90'), findsOneWidget);
    expect(find.textContaining('Express gana Bs 0,10 en este viaje.'), findsOneWidget);
    expect(_canSave(tester), isTrue);

    await tester.enterText(_fieldNamed('Comisión de Express · %'), '31');
    await tester.pump();
    expect(find.text('La comisión debe estar entre 0 y 30 %.'), findsOneWidget);
    expect(find.text('Corrige la comisión para ver la cuenta.'), findsOneWidget);
    expect(_canSave(tester), isFalse);

    await tester.enterText(_fieldNamed('Comisión de Express · %'), '10');
    await tester.enterText(_fieldNamed('Cuánto puede deber · Bs'), '1001');
    await tester.pump();
    expect(find.text('Lo que puede deber debe estar entre 0 y Bs 1.000.'), findsOneWidget);
    expect(_canSave(tester), isFalse);

    await tester.enterText(_fieldNamed('Cuánto puede deber · Bs'), '');
    await tester.pump();
    expect(_canSave(tester), isFalse);

    await tester.enterText(_fieldNamed('Cuánto puede deber · Bs'), '0');
    await tester.pump();
    expect(_canSave(tester), isTrue);
    expect(api.saved, isEmpty);
  });

  testWidgets('en CLP no hay decimales y los miles se leen bien', (tester) async {
    final api = _Api(currency: 'CLP');
    await _show(tester, api);
    expect(find.text('CLP 350'), findsNothing);
    expect(find.text('− CLP 350'), findsOneWidget);
    expect(find.text('CLP 3.150'), findsOneWidget);
    expect(find.text('CLP 5.600'), findsOneWidget);
    await tester.enterText(_fieldNamed('Cuánto puede deber · CLP'), '100.001');
    await tester.pump();
    expect(find.text('Lo que puede deber debe estar entre 0 y CLP 100.000.'), findsOneWidget);
    await tester.enterText(_fieldNamed('Cuánto puede deber · CLP'), '1.500');
    await tester.pump();
    await _press(tester, 'Guardar');
    expect(api.saved.single.$2, {'percent': 10, 'debt_limit': 1500, 'parcels_commission': false});
  });

  testWidgets('el error del servidor se muestra tal cual', (tester) async {
    final api = _Api()
      ..saveError =
          const PostgrestException(message: 'Alguien más cambió estos ajustes. Vuelve a cargar.', code: 'P0001');
    await _show(tester, api);
    await _press(tester, 'Guardar');
    expect(find.text('Alguien más cambió estos ajustes. Vuelve a cargar.'), findsOneWidget);
    expect(find.text('Recargar (se pierde lo no guardado)'), findsOneWidget);
  });

  testWidgets('en Producción se confirma antes de encender', (tester) async {
    final api = _Api();
    await _show(tester, api);
    await tester.tap(find.byType(AdminSwitch).first);
    await tester.pumpAndSettle();
    expect(find.text('Encender en Trinidad · Producción'), findsOneWidget);
    await _press(tester, 'Cancelar');
    expect(api.switched, isEmpty);
    await tester.tap(find.byType(AdminSwitch).first);
    await tester.pumpAndSettle();
    await _press(tester, 'Encender');
    expect(api.switched.single, ('tr', 'production', true));
    expect(find.textContaining('Con plan el conductor elige. Sin plan: recibe todos los viajes, con comisión por viaje.'), findsOneWidget);
  });

  testWidgets('en Prueba se enciende sin preguntar', (tester) async {
    final api = _Api();
    await _show(tester, api, channel: 'preview');
    await tester.tap(find.byType(AdminSwitch).first);
    await tester.pumpAndSettle();
    expect(api.switched.single, ('tr', 'preview', true));
  });

  testWidgets('al tocar un recuento se ve la lista y se abre la ficha', (tester) async {
    final api = _Api();
    final opened = <String>[];
    await _show(tester, api, onOpenDriver: (id) async => opened.add(id));
    for (final label in ['Sin plan', 'Con plan', 'Solo ofertado', 'Solo precio fijo', 'Los dos', 'Deuda total']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.text('Bs 23,50'), findsOneWidget);
    await _press(tester, 'En pausa por deuda');
    expect(api.asked, ['paused']);
    expect(find.text('Trinidad · Producción'), findsOneWidget);
    final debt = find.text('Debe Bs 10');
    expect(tester.widget<Text>(debt).style?.color, svRed);
    expect(find.text('En pausa'), findsOneWidget);
    await _press(tester, 'Hugo Salas');
    expect(opened, ['d9']);
    await _press(tester, 'Cerrar');
    api.list = [
      {
        'driver_id': 'd1',
        'name': 'Marta Rojas',
        'offered': true,
        'fixed': false,
        'balance': 4,
        'has_plan': true,
        'plan': {'name': 'Plan Regalo', 'expires_at': DateTime.now().add(const Duration(days: 2, hours: 1)).toIso8601String()},
      },
      {'driver_id': 'd2', 'name': 'Iván Lagos', 'offered': true, 'fixed': false, 'has_plan': true, 'plan': null},
    ];
    await _press(tester, 'Solo ofertado');
    expect(find.text('Con plan: Solo ofertado'), findsOneWidget);
    expect(find.text('Plan Regalo · 2 días · Saldo Bs 4'), findsOneWidget);
    await _press(tester, 'Cerrar');
    api.list = [];
    await _press(tester, 'Sin plan');
    expect(api.asked.last, 'no_plan');
    expect(find.text('Nadie en esta lista.'), findsOneWidget);
  });

  testWidgets('teléfono de 360 px y letra grande sin desbordes', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final api = _Api(currency: 'CLP');
    await _show(tester, api, width: 360, height: 740, onOpenPlans: () {});
    final position = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    for (var y = 0.0; y <= position.maxScrollExtent; y += 300) {
      position.jumpTo(y);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    await _press(tester, 'En pausa por deuda');
    expect(find.text('Debe CLP 10'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('teléfono de 320 px sin desbordes, también la lista', (tester) async {
    final api = _Api(currency: 'CLP')
      ..list = [
        {
          'driver_id': 'd1',
          'name': 'Un conductor con un nombre muy largo para probar el ancho',
          'fixed': true,
          'balance': -1234567,
          'paused': true,
          'has_plan': false,
        },
      ];
    await _show(tester, api, width: 320, height: 700, onOpenPlans: () {});
    final position = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    for (var y = 0.0; y <= position.maxScrollExtent; y += 400) {
      position.jumpTo(y);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    await _press(tester, 'En pausa por deuda');
    expect(find.text('Debe CLP 1.234.567'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  Future<void> pumpCard(WidgetTester tester, Json data, {double width = 320}) async {
    tester.view.physicalSize = Size(width, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(child: AdminDriverWorkCard(data, now: DateTime.utc(2026, 12, 26, 12))))));
  }

  testWidgets('la ficha muestra cómo trabaja con plan', (tester) async {
    await pumpCard(tester, {
      'enabled': true,
      'offered': true,
      'fixed': false,
      'has_plan': true,
      'plan': {'name': 'Plan Semanal', 'expires_at': '2026-12-30T13:00:00Z'},
      'currency': 'BOB',
      'balance': 184,
      'debt_limit': 10,
      'month_commissions': 0,
    });
    for (final text in ['Cómo trabaja', 'Recibe', 'Solo ofertado', 'Semanal · 4 días', 'Bs 184', '—']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('En pausa por deuda'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sin plan la ficha muestra comisión, deuda y pausa, también con letra grande', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpCard(tester, {
      'enabled': true,
      'offered': true,
      'fixed': true,
      'has_plan': false,
      'plan': null,
      'percent': 10,
      'paused': true,
      'currency': 'BOB',
      'balance': -9.5,
      'debt_limit': 10,
    }, width: 360);
    for (final text in ['Ofertado y precio fijo', 'Sin plan · 10 %', 'Debe Bs 9,50 de Bs 10', 'En pausa por deuda']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('a un operador no le salen saldo ni comisiones; sin plan exigido se dice', (tester) async {
    await pumpCard(tester, {'enabled': true, 'offered': false, 'fixed': true, 'has_plan': true, 'plan': null, 'currency': 'BOB'});
    expect(find.text('No se exige en la ciudad'), findsOneWidget);
    expect(find.text('Saldo'), findsNothing);
    expect(find.text('Comisiones este mes'), findsNothing);
  });

  for (final enabled in [true, false]) {
    testWidgets('ficha real con el interruptor ${enabled ? 'encendido' : 'apagado'}', (tester) async {
      card = enabled
          ? {'enabled': true, 'offered': true, 'fixed': true, 'currency': 'BOB', 'month_commissions': 126}
          : {'enabled': false};
      tester.view.physicalSize = const Size(1100, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showAdminDriverEditor(context, 'd1', channel: 'preview', initialTab: 'Resumen'),
            child: const Text('abrir'),
          ),
        ),
      ));
      await tester.tap(find.text('abrir'));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(calls.where((c) => c.$1 == 'admin_driver_work_card_v1').single.$2,
          {'p_driver_id': 'd1', 'p_channel': 'preview'});
      expect(find.text('¿Puede recibir pedidos?'), findsOneWidget);
      expect(find.text('Cómo trabaja'), enabled ? findsOneWidget : findsNothing);
      expect(find.text('Bs 126'), enabled ? findsOneWidget : findsNothing);
      expect(find.text('En pausa por deuda'), findsOneWidget);
    });
  }

  test('el guardado llama al servidor con la versión y los ajustes', () async {
    await const AdminModesApi().save('tr', 'preview', 7, {'percent': 10});
    expect(calls.single.$1, 'admin_driver_work_save_v1');
    expect(calls.single.$2, {
      'p_zone_id': 'tr',
      'p_channel': 'preview',
      'p_version': 7,
      'p_settings': {'percent': 10}
    });
  });

  test('la pestaña va entre Adicionales y Cobros; el operador la ve solo con «Precios»', () {
    List<String> tabs(String role) => pricingTabs(role: role, allowed: (_) => true).keys.toList();
    final all = tabs('super_admin');
    expect(all.indexOf('modes'), all.indexOf('extras') + 1);
    expect(all.indexOf('charges'), all.indexOf('modes') + 1);
    expect(tabs('operator'), ['services', 'fares', 'places', 'demand', 'extras', 'modes', 'charges', 'rules']);
    expect(tabs('zone_monitor'), isNot(contains('modes')));
    expect(AdminPricingPage.labels['modes'], 'Ofertado y precio fijo');
    expect(adminRuleTitle('driver_work_modes_enabled'), 'El conductor elige cómo trabaja');
    expect(driverIssueName('saldo'), 'En pausa por deuda');
  });
}
