import 'dart:async';

import 'package:adminexpress/admin_alerts_emergencies.dart';
import 'package:adminexpress/admin_alerts_module.dart';
import 'package:adminexpress/admin_stores_detail.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Sombrillas: oculta hasta saber, con entorno y ciudad, y un fallo no se guarda', (tester) async {
    final asked = <String>[];
    var fail = true;
    Widget app(String channel, String zone, int revision) => MaterialApp(
          home: AdminZoneRides(
            channel: channel,
            zoneId: zone,
            revision: revision,
            load: (c, z) async {
              asked.add('$c/$z');
              if (fail) throw StateError('sin red');
              return z == 'z1' ? {'viaje'} : {'envio'};
            },
            builder: (_, rides) => Text(rides ? 'con viajes' : 'sin viajes'),
          ),
        );
    await tester.pumpWidget(app('preview', 'z1', 0));
    await tester.pump();
    expect(find.text('sin viajes'), findsOneWidget);
    fail = false;
    await tester.pumpWidget(app('preview', 'z1', 1));
    await tester.pump();
    expect(find.text('con viajes'), findsOneWidget);
    await tester.pumpWidget(app('production', 'z2', 1));
    expect(find.text('sin viajes'), findsOneWidget);
    await tester.pump();
    expect(asked, ['preview/z1', 'preview/z1', 'production/z2']);
  });

  test('corte: quién paga a quién según la ciudad, por id, y sin datos no es cero', () async {
    final chile = await loadStoreCut(
        (rpc) async => rpc == 'admin_express_payouts_v1'
            ? {'mode': 'merchant_pays'}
            : {
                'currency': 'CLP',
                'open_week': [
                  {'merchant_id': 'otro', 'merchant_name': 'Demo', 'amount': 999},
                  {'merchant_id': 'm1', 'merchant_name': 'Demo', 'amount': 1500},
                ],
                'payable': [
                  {'merchant_id': 'm1', 'amount': 700}
                ],
              },
        'm1');
    expect(chile, [
      ('El local le debe a Express (corte del lunes)', 'CLP 1.500'),
      ('Express le debe al local', 'CLP 700'),
    ]);
    final calls = <String>[];
    final bolivia = await loadStoreCut((rpc) async {
      calls.add(rpc);
      return {
        'mode': 'express_pays',
        'currency': 'BOB',
        'open': [
          {'merchant_id': 'm1', 'amount': 35}
        ],
        'payouts': [
          {'merchant_id': 'm1', 'amount': 55, 'status': 'pending'},
          {'merchant_id': 'm1', 'amount': 80, 'status': 'paid'},
        ],
      };
    }, 'm1');
    expect(calls, ['admin_express_payouts_v1']);
    expect(bolivia!.map((e) => e.$1), ['Express le paga al local (va sumando)', 'Express le debe al local (por pagar)']);
    expect(bolivia.first.$2, contains('35'));
    expect(bolivia.last.$2, contains('55'));
    expect(await loadStoreCut((_) async => null, 'm1'), isNull);
  });

  testWidgets('sin datos del corte la ficha muestra «—»; en solo lectura no se entra ni se destaca', (tester) async {
    var entered = false;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AdminStoreDetail(
          merchant: const {'id': 'm1', 'name': 'Demo'},
          channel: 'preview',
          readOnly: true,
          loader: () async => StoreDetailData({'id': 'm1', 'name': 'Demo'}, products: [
            {'id': 'p', 'name': 'Pizza', 'price': 1}
          ], today: []),
          onEnter: () => entered = true,
          onEdit: () {},
          onServices: () {},
          onAccess: () {},
          onBanner: () {},
          onPreview: () {},
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Entrar a su panel'));
    expect(entered, isFalse);
    expect(find.text('Acceso temporal de 30 min · queda registrado'), findsOneWidget);
    expect(tester.widget<FilterChip>(find.byType(FilterChip)).onSelected, isNull);
    final banner = find.ancestor(of: find.text('Crear banner'), matching: find.byWidgetPredicate((w) => w is OutlinedButton));
    expect(tester.widget<OutlinedButton>(banner).onPressed, isNull);
    await tester.tap(find.text('Menú'));
    await tester.pumpAndSettle();
    expect(tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.star_border_rounded)).onPressed, isNull);
    await tester.tap(find.text('Dinero'));
    await tester.pumpAndSettle();
    expect(find.text('Corte del lunes'), findsOneWidget);
    expect(find.text('—'), findsWidgets);
    await tester.tap(find.byTooltip('Acciones'));
    await tester.pumpAndSettle();
    expect(find.text('Vista del local (como la ve el cliente)'), findsOneWidget);
  });

  testWidgets('el detalle de la emergencia se renueva con la lista y descarta respuestas viejas', (tester) async {
    final answers = <Completer<Map<String, dynamic>>>[];
    var calls = 0;
    Widget app(int revision, {bool watch = true}) => MaterialApp(
          home: Scaffold(
            body: AdminAlertsFrame(
              revision: revision,
              watch: watch,
              loadAlerts: () async {
                calls++;
                return [
                  {'id': 'a1', 'user_name': 'Carla'}
                ];
              },
              onOpenAlert: (_) {},
              child: AdminEmergenciesTab(
                loadDetail: (_) => (answers..add(Completer())).last.future,
                onResolve: (_) async => true,
                onOpen: (_) {},
                canResolve: false,
              ),
            ),
          ),
        );
    Map<String, dynamic> detail(String plate) => {
          'driver': {'name': 'Julio', 'plate': plate},
          'trip': {'origin': 'A', 'destination': 'B'},
        };
    await tester.pumpWidget(app(0));
    await tester.pump();
    expect(answers, hasLength(1));
    await tester.pumpWidget(app(1));
    await tester.pump();
    await tester.pump();
    expect(answers, hasLength(2));
    answers[1].complete(detail('NUEVA'));
    await tester.pump();
    answers[0].complete(detail('VIEJA'));
    await tester.pump();
    expect(find.text('NUEVA'), findsOneWidget);
    expect(find.text('VIEJA'), findsNothing);
    // Mientras llega lo nuevo se sigue viendo lo anterior.
    await tester.pumpWidget(app(2));
    await tester.pump();
    await tester.pump();
    expect(answers, hasLength(3));
    expect(find.text('NUEVA'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);

    await tester.pumpWidget(const SizedBox());
    calls = 0;
    await tester.pumpWidget(app(0, watch: false));
    await tester.pump(const Duration(seconds: 25));
    expect(calls, 0);
  });
}
