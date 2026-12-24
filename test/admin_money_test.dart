import 'dart:async';

import 'package:adminexpress/admin_money_approvals.dart';
import 'package:adminexpress/admin_money_balances.dart';
import 'package:adminexpress/admin_money_movements.dart';
import 'package:adminexpress/admin_person_money.dart' show MoneyKeys;
import 'package:adminexpress/core/admin_money.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Rpc {
  final calls = <String, Map<String, dynamic>>{};

  Future<dynamic> call(String name, Map<String, dynamic> params) async {
    calls[name] = params;
    return switch (name) {
      'admin_wallet_withdrawals_v1' => {
          'rows': [
            {'id': 'w1', 'full_name': 'Julio Araya', 'amount': 15000, 'currency': 'CLP', 'balance': 18400, 'method': 'cuenta_rut'}
          ]
        },
      'admin_topup_requests' => [
          {'id': 't1', 'full_name': 'Ana Rojas', 'amount': 50, 'currency': 'BOB', 'status': 'pending'}
        ],
      'admin_marketplace_settlements_v1' => {'can_review': true, 'cuts': []},
      'admin_wallets_list_v1' => {
          'currency_code': 'CLP',
          'total': 1,
          'rows': [
            {'user_id': 'u1', 'full_name': 'Pedro Soto', 'role': 'driver', 'balance': -2500, 'currency_code': 'CLP'}
          ]
        },
      'admin_wallets_overview_v1' => {'currency_code': 'CLP', 'total_balance': 1000, 'debt_total': 2500, 'processed_today': 2},
      'admin_finance_debts_v1' => {
          'debts': [
            {'user_id': 'u1'}
          ]
        },
      'admin_finance_adjustment_debts_v1' => {'debts': []},
      _ => {'ok': true},
    };
  }
}

Future<void> _show(WidgetTester tester, Widget child, {bool settle = true}) async {
  tester.view.physicalSize = const Size(1200, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  // La letra de las pruebas es más ancha que la real.
  await tester.pumpWidget(MaterialApp(
      builder: (context, app) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(0.8)), child: app!),
      home: Scaffold(body: child)));
  if (settle) await tester.pumpAndSettle();
}

void main() {
  test('el signo de un monto negativo va delante de la moneda', () {
    expect(adminMoney(-3200, 'CLP'), '−CLP 3.200');
    expect(adminMoney(-15.5, 'BOB'), '−Bs 15,50');
    expect(adminMoney(-7, ''), '−7');
    expect(adminMoney(3200, 'CLP'), 'CLP 3.200');
  });

  Future<MoneyApprovals> approvals(_Rpc rpc) async {
    final data = MoneyApprovals(zoneId: 'z', channel: 'production', cutsChannel: 'production', withTopups: true, rpc: rpc.call);
    await data.load();
    return data;
  }

  testWidgets('por aprobar: rechazar un retiro pide motivo y usa la misma RPC', (tester) async {
    final rpc = _Rpc();
    final data = await approvals(rpc);
    await _show(tester, MoneyApprovalsTab(data: data, canEdit: true, canWithdraw: true));
    expect(find.text('Retiro · Julio Araya'), findsOneWidget);
    expect(find.text('Recarga · Ana Rojas'), findsOneWidget);
    expect(data.total, contains(' · '));

    await tester.tap(find.text('Rechazar').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmar').last);
    await tester.pumpAndSettle();
    expect(find.text('Escribe al menos 3 caracteres'), findsOneWidget);
    expect(rpc.calls.containsKey('admin_resolve_wallet_withdrawal_v1'), isFalse);
    await tester.enterText(find.byType(TextFormField), 'cuenta errada');
    await tester.tap(find.text('Confirmar').last);
    await tester.pumpAndSettle();
    expect(rpc.calls['admin_resolve_wallet_withdrawal_v1'],
        {'p_zone_id': 'z', 'p_request_id': 'w1', 'p_action': 'reject', 'p_note': 'cuenta errada'});
  });

  testWidgets('por aprobar: sin el permiso de retiros solo quedan las recargas', (tester) async {
    final rpc = _Rpc();
    await _show(tester, MoneyApprovalsTab(data: await approvals(rpc), canEdit: true, canWithdraw: false));
    expect(find.text('Ya lo pagué'), findsNothing);
    expect(find.text('Rechazar'), findsOneWidget);
    await tester.tap(find.text('Confirmar'));
    await tester.pumpAndSettle();
    expect(find.text('Aprobar recarga'), findsOneWidget);
    await tester.tap(find.text('Aprobar'));
    await tester.pumpAndSettle();
    expect(rpc.calls['admin_resolve_wallet_topup'], {'p_request_id': 't1', 'p_status': 'approved'});
  });

  testWidgets('saldos: pestañas con su cuenta y menú de la persona', (tester) async {
    final rpc = _Rpc();
    await _show(tester, MoneyBalancesTab(zoneId: 'z', zoneName: 'Iquique', canAdjust: true, canSettle: true, rpc: rpc.call, onOpenPerson: (_, __) async {}));
    expect(find.text('Pedro Soto'), findsOneWidget);
    for (final (_, label) in moneyBalanceTabs) {
      expect(find.text(label), findsWidgets);
    }
    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pumpAndSettle();
    for (final label in ['Abrir ficha', 'Ver billetera', 'Ajustar saldo', 'Dar deuda por pagada']) {
      expect(find.text(label), findsOneWidget);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('si una lista no carga no se cuenta ni se inventa: hay Reintentar', (tester) async {
    var fail = true;
    final rpc = _Rpc();
    final data = MoneyApprovals(
        zoneId: 'z',
        channel: 'production',
        cutsChannel: 'production',
        withTopups: true,
        rpc: (name, params) async {
          if (fail && name == 'admin_wallet_withdrawals_v1') throw Exception('sin red');
          return rpc.call(name, params);
        });
    await data.load();
    await _show(tester, MoneyApprovalsTab(data: data, canEdit: false, canWithdraw: false));
    expect(data.complete, isFalse);
    expect(find.text('Nada por aprobar.'), findsNothing);
    expect(find.text('Confirmar'), findsNothing);
    fail = false;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(data.complete, isTrue);
  });

  test('montos escritos: CLP sin decimales, BOB con decimales y miles', () {
    expect(parseAdminMoney('15.000', 'CLP'), 15000);
    expect(parseAdminMoney('15000', 'CLP'), 15000);
    expect(parseAdminMoney('1.250.000', 'CLP'), 1250000);
    for (final bad in ['15,5', '1.5', '15,000', '', '-3', 'abc', '1.00.000']) {
      expect(parseAdminMoney(bad, 'CLP'), isNull, reason: bad);
    }
    expect(parseAdminMoney('15,50', 'BOB'), 15.5);
    expect(parseAdminMoney('15.50', 'BOB'), 15.5);
    expect(parseAdminMoney('1.500', 'BOB'), 1500);
    expect(parseAdminMoney('1.500,50', 'BOB'), 1500.5);
    expect(parseAdminMoney('1,500.50', 'BOB'), 1500.5);
    expect(parseAdminMoney('0,5', 'BOB'), 0.5);
    for (final bad in ['1.500.50', '15,5000', '1,50,0']) {
      expect(parseAdminMoney(bad, 'BOB'), isNull, reason: bad);
    }
  });

  test('la clave se conserva al reintentar lo mismo y cambia si cambia algo', () {
    final first = MoneyKeys.of('adjust:z:u', 'credit|10|x');
    expect(MoneyKeys.of('adjust:z:u', 'credit|10|x'), first);
    expect(MoneyKeys.of('adjust:z:u', 'credit|11|x'), isNot(first));
    MoneyKeys.done('adjust:z:u');
  });

  testWidgets('sin ser super administrador no se piden ni muestran recargas', (tester) async {
    final rpc = _Rpc();
    final data = MoneyApprovals(zoneId: 'z', channel: 'production', cutsChannel: 'production', rpc: rpc.call);
    await data.load();
    await _show(tester, MoneyApprovalsTab(data: data, canEdit: true, canWithdraw: true));
    expect(rpc.calls.containsKey('admin_topup_requests'), isFalse);
    expect(find.text('Recarga · Ana Rojas'), findsNothing);
    await tester.tap(find.text('Ya lo pagué'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Neto a pagar: CLP 15.000'), findsOneWidget);
  });

  testWidgets('sin permisos, Saldos no ofrece ajustar ni liquidar', (tester) async {
    await _show(tester, MoneyBalancesTab(zoneId: 'z', zoneName: 'Iquique', rpc: _Rpc().call));
    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Ver billetera'), findsOneWidget);
    expect(find.text('Ajustar saldo'), findsNothing);
    expect(find.text('Dar deuda por pagada'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('una respuesta atrasada de Saldos no pisa la que se ve', (tester) async {
    final late = Completer<void>();
    var debtCalls = 0;
    Future<dynamic> rpc(String name, Map<String, dynamic> params) async {
      if (name == 'admin_wallets_list_v1') {
        return {'rows': [{'user_id': 'u1', 'name': 'Ana', 'balance': 100}], 'total': 1, 'currency_code': 'CLP'};
      }
      if (name == 'admin_finance_debts_v1' && ++debtCalls == 1) {
        await late.future;
        return {'debts': [{'user_id': 'u1'}]};
      }
      return <String, dynamic>{};
    }

    await _show(tester, MoneyBalancesTab(zoneId: 'z', zoneName: 'Iquique', canSettle: true, rpc: rpc), settle: false);
    await tester.pump();
    await tester.tap(find.textContaining('Conductores').first);
    await tester.pumpAndSettle();
    late.complete();
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Dar deuda por pagada'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  test('el CSV de movimientos neutraliza fórmulas y separa la moneda', () {
    final csv = moneyMovementsCsv(const [MoneyMovement('p', '=1+1', 'Efectivo', 10, 'BOB', null)]);
    expect(csv, contains("'=1+1"));
    expect(csv, contains('10;BOB'));
  });
}
