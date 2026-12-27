import 'dart:async';

import 'package:adminexpress/admin_cut_controls.dart';
import 'package:adminexpress/admin_delivery_settlements.dart';
import 'package:adminexpress/admin_stores_detail.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

const _asOf = '2026-12-27T10:11:12.345678+00:00';

Map<String, dynamic> _order(String id, num due,
        {num products = 9000,
        num extras = 0,
        num commission = 900,
        num service = 0,
        num donation = 0,
        num delivery = 0,
        num other = 0,
        num? charged}) =>
    {
      'id': id,
      'at': '2026-12-22T15:30:00Z',
      'total': 9500,
      'payment_method': 'cash',
      'products': products,
      'extras': extras,
      'commission_percent': 10,
      'commission': commission,
      'service_fee': service,
      'donation': donation,
      'delivery': delivery,
      'other': other,
      'charged': charged ?? commission + service + donation + delivery + other,
      'due': due,
    };

class _Server {
  _Server({this.express = false});

  final bool express;
  final calls = <(String, Map<String, dynamic>)>[];
  int weekday = 1;
  bool canEdit = true;

  /// Qué funciones fallan.
  final errors = <String, Object>{};
  Completer<void>? hold;

  List<Map<String, dynamic>> params(String name) => [for (final c in calls) if (c.$1 == name) c.$2];

  Map<String, dynamic> get schedule => {
        'weekday': weekday,
        'next_cut': weekday == 4 ? '2026-12-31' : '2026-12-28',
        'can_edit': canEdit,
      };

  List<Map<String, dynamic>> get merchants => [
        {
          'merchant_id': 'm1',
          'merchant_name': 'Pizza Tattu Restaurante Familiar',
          'amount': express ? 35 : 900,
          'carried_in': express ? -10 : 0,
          'orders': [
            _order('aaaaaa11', express ? 45 : 900, extras: 500, service: 0, delivery: 0),
          ],
        },
        {
          'merchant_id': 'm2',
          'merchant_name': 'Sushi Demo',
          'amount': express ? -15 : 1500.5,
          'carried_in': 0,
          'orders': [
            _order('bbbbbb22', express ? -10 : 1000, service: 200, donation: 100, delivery: 300, other: -500),
            _order('cccccc33', express ? -5 : 500.5),
          ],
        },
      ];

  Future<dynamic> call(String name, Map<String, dynamic> p) async {
    calls.add((name, p));
    final error = errors[name];
    if (error != null) throw error;
    switch (name) {
      case 'admin_marketplace_cut_schedule_v1':
        return schedule;
      case 'admin_marketplace_cut_schedule_set_v1':
        weekday = p['p_weekday'] as int;
        return schedule;
      case 'admin_marketplace_open_orders_v1':
        return {
          'mode': express ? 'express_pays' : 'merchant_pays',
          'currency': express ? 'BOB' : 'CLP',
          'as_of': _asOf,
          'schedule': schedule,
          'merchants': merchants,
        };
      case 'admin_marketplace_make_cut_v1':
        await hold?.future;
        return {'created': (p['p_expected'] as List).length};
      case 'admin_marketplace_cut_charges_v1':
        return {
          'orders': [_order('dddddd44', express ? 40 : 900, extras: 500)]
        };
    }
    throw StateError(name);
  }

  Map<String, dynamic> get page => express
      ? {
          'mode': 'express_pays',
          'currency': 'BOB',
          'can_pay': true,
          'qr': {},
          'open': [
            {'merchant_name': 'Antiguo', 'collected': 40, 'commission': 5, 'carried_in': 0, 'amount': 35, 'orders': 2}
          ],
          'payouts': [
            {
              'id': 'p1', 'merchant_id': 'm1', 'merchant_name': 'Antojos',
              'week_start': '2026-12-14', 'week_end': '2026-12-20',
              'collected': 90, 'commission': 20, 'carried_in': -15,
              'amount': 55, 'status': 'pending',
              'orders': [
                {'id': 'simple99'}
              ],
            },
          ],
        }
      : {
          'currency': 'CLP',
          'can_review': true,
          'cuts': [
            {
              'id': 'c1', 'merchant_name': 'Pizza Tattu', 'week_start': '2026-12-14', 'week_end': '2026-12-20',
              'status': 'pending', 'amount': 1500, 'currency_code': 'CLP', 'commission': 1500,
              'orders': [
                {'id': 'simple99', 'at': '2026-12-15T15:00:00Z', 'total': 9000, 'payment_method': 'cash', 'due': 1500}
              ],
            },
          ],
          'open_week': [
            {'merchant_name': 'Antiguo', 'amount': 500, 'orders': 1}
          ],
        };
}

Future<void> _open(WidgetTester tester, _Server server, double width) async {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: AdminDeliverySettlementsPage(
        channel: 'preview',
        zoneId: 'z',
        zoneName: 'Trinidad',
        loader: () async => server.page,
        rpc: server.call,
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(finder, 200, scrollable: find.byType(Scrollable).first);
  }
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

FilledButton _button(WidgetTester tester, String label) => tester.widget<FilledButton>(
    find.ancestor(of: find.text(label), matching: find.byWidgetPredicate((w) => w is FilledButton)));

void main() {
  for (final express in [false, true]) {
    for (final width in [360.0, 1360.0]) {
      final mode = '${express ? 'Bolivia' : 'Chile'} a ${width.round()} px';

      testWidgets('$mode: configurar el día, con error dentro de la ventana', (tester) async {
        final server = _Server(express: express);
        await _open(tester, server, width);
        expect(find.text('Día del corte'), findsOneWidget);
        expect(find.text('Todos los lunes · Próximo corte: lunes 28/12'), findsOneWidget);
        await _tap(tester, find.text('Cambiar'));
        expect(find.textContaining('Cambiar el día no hace un corte ahora.'), findsOneWidget);
        expect(find.text('Se aplica a: Trinidad · Pruebas.'), findsOneWidget);
        for (final day in ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo']) {
          expect(find.widgetWithText(ChoiceChip, day), findsOneWidget);
        }
        await _tap(tester, find.text('Jueves'));
        server.errors['admin_marketplace_cut_schedule_set_v1'] =
            const PostgrestException(message: 'Solo el administrador principal.', code: 'P0001');
        await _tap(tester, find.text('Guardar'));
        expect(find.text('Solo el administrador principal.'), findsOneWidget);
        server.errors.clear();
        await _tap(tester, find.text('Guardar'));
        expect(server.params('admin_marketplace_cut_schedule_set_v1').last,
            {'p_zone_id': 'z', 'p_channel': 'preview', 'p_weekday': 4});
        expect(find.text('Todos los jueves · Próximo corte: jueves 31/12'), findsOneWidget);
        await _tap(tester, find.textContaining('Semana en curso'));
        expect(find.textContaining('Se cierra el jueves 31/12.'), findsNWidgets(2));
        expect(tester.takeException(), isNull);
      });

      testWidgets('$mode: quien solo ve no tiene botones', (tester) async {
        final server = _Server(express: express)..canEdit = false;
        await _open(tester, server, width);
        expect(find.text('Día del corte'), findsOneWidget);
        expect(find.text('Cambiar'), findsNothing);
        expect(find.text('Hacer corte ahora'), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('$mode: corte a mano de un solo local, una sola llamada', (tester) async {
        final server = _Server(express: express)..hold = Completer<void>();
        await _open(tester, server, width);
        final before = server.params('admin_marketplace_open_orders_v1').length;
        await _tap(tester, find.text('Hacer corte ahora'));
        expect(server.params('admin_marketplace_open_orders_v1').length, before + 1);
        expect(tester.widgetList<CheckboxListTile>(find.byType(CheckboxListTile)).map((c) => c.value), [true, true]);
        if (express) {
          expect(find.text('1 pedido · Le pagas Bs 35'), findsOneWidget);
          expect(find.text('2 pedidos · Queda en contra Bs 15 (se descuenta en el siguiente corte)'), findsOneWidget);
          expect(find.text('Total a pagar: Bs 35'), findsOneWidget);
          expect(find.text('Total en contra: Bs 15'), findsOneWidget);
        } else {
          expect(find.text('1 pedido · Te debe CLP 900'), findsOneWidget);
          expect(find.text('Total: te deben CLP 2.400,50'), findsOneWidget);
        }
        await _tap(tester, find.text('Quitar todos'));
        expect(_button(tester, 'Revisar').onPressed, isNull);
        await _tap(tester, find.text('Marcar todos'));
        expect(_button(tester, 'Revisar').onPressed, isNotNull);
        await _tap(tester, find.widgetWithText(CheckboxListTile, 'Pizza Tattu Restaurante Familiar'));
        await _tap(tester, find.text('Revisar'));
        expect(find.textContaining('Lo que se venda después entra en el siguiente corte.'), findsOneWidget);
        expect(find.text('Los que no elegiste quedan para el corte automático del lunes 28/12.'), findsOneWidget);
        expect(find.text('Sushi Demo'), findsWidgets);

        await tester.tap(find.text('Hacer corte'));
        await tester.tap(find.text('Hacer corte'));
        await tester.pump();
        expect(find.text('Guardando…'), findsOneWidget);
        await tester.tapAt(const Offset(3, 3));
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('Guardando…'), findsOneWidget);
        expect(server.params('admin_marketplace_make_cut_v1'), [
          {
            'p_zone_id': 'z',
            'p_channel': 'preview',
            'p_as_of': _asOf,
            'p_expected': [
              {'merchant_id': 'm2', 'orders': 2, 'amount': express ? -15 : 1500.5}
            ],
          }
        ]);
        server.hold!.complete();
        await tester.pumpAndSettle();
        expect(find.text('Corte hecho: 1 local.'), findsOneWidget);
        expect(find.byType(AlertDialog), findsNothing);
        // Quedó en lo que está por pagar.
        expect(find.text(express ? 'Antojos' : 'Pizza Tattu'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('$mode: si las cuentas cambiaron, muestra el error y deja actualizar', (tester) async {
        final server = _Server(express: express);
        await _open(tester, server, width);
        await _tap(tester, find.text('Hacer corte ahora'));
        await _tap(tester, find.text('Revisar'));
        expect(find.textContaining('Los que no elegiste'), findsNothing);
        server.errors['admin_marketplace_make_cut_v1'] =
            const PostgrestException(message: 'Las cuentas cambiaron desde el resumen.', code: 'P0001');
        await _tap(tester, find.text('Hacer corte'));
        expect(find.text('Las cuentas cambiaron desde el resumen.'), findsOneWidget);
        final before = server.params('admin_marketplace_open_orders_v1').length;
        await _tap(tester, find.text('Actualizar resumen'));
        expect(server.params('admin_marketplace_open_orders_v1').length, before + 1);
        expect(find.text('Las cuentas cambiaron desde el resumen.'), findsNothing);
        expect(find.byType(CheckboxListTile), findsNWidgets(2));
        expect(tester.takeException(), isNull);
      });

      testWidgets('$mode: semana en curso con el desglose por pedido', (tester) async {
        final server = _Server(express: express);
        await _open(tester, server, width);
        await _tap(tester, find.textContaining('Semana en curso'));
        expect(find.text('Antiguo'), findsNothing);
        await _tap(tester, find.text('Sushi Demo'));
        final money = express ? 'Bs' : 'CLP';
        expect(find.text('Resumen · 2 pedidos'), findsOneWidget);
        expect(find.textContaining('#BBBBBB'), findsOneWidget);
        expect(find.textContaining('#CCCCCC'), findsOneWidget);
        expect(find.text('Total $money 9.500 · Efectivo'), findsNWidgets(2));
        expect(find.text('Comisión (10 %)'), findsNWidgets(3));
        // Solo lo que tiene valor: el resumen y el primer pedido.
        expect(find.text('Uso de la aplicación'), findsNWidgets(2));
        expect(find.text('Donación del cliente'), findsNWidgets(2));
        expect(find.text('Diferencia del envío'), findsNWidgets(2));
        expect(find.text('Descuentos y ajustes'), findsNWidgets(2));
        expect(find.text('Otros cobros'), findsNothing);
        expect(find.text('Total cobrado'), findsNWidgets(3));
        expect(find.textContaining('incluye extras'), findsNothing);
        expect(find.text('Se le descuenta'), express ? findsNWidgets(2) : findsNothing);
        await _tap(tester, find.text('Pizza Tattu Restaurante Familiar'));
        expect(find.text('incluye extras $money 500'), findsNWidgets(2));
        expect(find.text('Se le paga'), express ? findsOneWidget : findsNothing);
        expect(find.text('Saldo en contra anterior'), express ? findsOneWidget : findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('$mode: un corte cerrado pide su desglose; si falla queda la lista simple', (tester) async {
        final server = _Server(express: express)
          ..errors['admin_marketplace_cut_charges_v1'] = StateError('sin red');
        await _open(tester, server, width);
        await _tap(tester, find.text(express ? 'Ver pedidos' : 'Pizza Tattu'));
        expect(server.params('admin_marketplace_cut_charges_v1').single, {'p_cut_id': express ? 'p1' : 'c1'});
        expect(find.text('No se pudo cargar el desglose.'), findsOneWidget);
        if (express) {
          expect(find.text('#SIMPLE'), findsOneWidget);
        } else {
          expect(find.text('1 pedido'), findsOneWidget);
        }
        server.errors.clear();
        await _tap(tester, find.text('Reintentar'));
        expect(find.textContaining('#DDDDDD'), findsOneWidget);
        expect(find.text('No se pudo cargar el desglose.'), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('$mode: con el servidor de antes se ve como hoy', (tester) async {
        const old = PostgrestException(message: 'no existe', code: 'PGRST202');
        final server = _Server(express: express)
          ..errors['admin_marketplace_cut_schedule_v1'] = old
          ..errors['admin_marketplace_open_orders_v1'] = old;
        await _open(tester, server, width);
        expect(find.text('Día del corte'), findsNothing);
        expect(find.text('Hacer corte ahora'), findsNothing);
        expect(find.text('Ver pedidos'), findsNothing);
        expect(find.textContaining('No se pudo'), findsNothing);
        await _tap(tester, find.textContaining('Semana en curso'));
        expect(find.text('Antiguo'), findsOneWidget);
        if (!express) expect(find.text('1 pedido · Se cierra el lunes.'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('$mode: otro fallo no tumba la pantalla y se reintenta', (tester) async {
        final server = _Server(express: express)
          ..errors['admin_marketplace_open_orders_v1'] = StateError('sin red');
        await _open(tester, server, width);
        expect(find.text('Día del corte'), findsOneWidget);
        expect(find.text('Hacer corte ahora'), findsNothing);
        expect(find.text('No se pudo cargar lo pendiente de cortar.'), findsOneWidget);
        server.errors.clear();
        await _tap(tester, find.text('Reintentar'));
        expect(find.text('Hacer corte ahora'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  test('nombres de los días y ficha del local con el día elegido', () async {
    expect(cutDayEvery(1), 'Todos los lunes');
    expect(cutDayEvery(6), 'Todos los sábados');
    expect(cutDayEvery(7), 'Todos los domingos');
    final schedule = CutSchedule.parse({'weekday': 4, 'next_cut': '2026-12-31', 'can_edit': false});
    expect(nextCutDay(DateTime(2026, 12, 27), schedule), 'Jueves 31/12');
    expect(nextCutDay(DateTime(2026, 12, 27)), 'Lunes 28/12');
    final cut = await loadStoreCut(
        (rpc) async => rpc == 'admin_express_payouts_v1' ? {'mode': 'merchant_pays'} : {'currency': 'CLP'},
        'm1',
        weekday: 4);
    expect(cut!.first.$1, 'El local le debe a Express (corte del jueves)');
  });
}
