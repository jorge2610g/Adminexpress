import 'package:adminexpress/admin_money_approvals.dart';
import 'package:adminexpress/admin_money_balances.dart';
import 'package:adminexpress/admin_money_movements.dart';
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

Future<void> _show(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1200, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  // La letra de las pruebas es más ancha que la real.
  await tester.pumpWidget(MaterialApp(
      builder: (context, app) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(0.8)), child: app!),
      home: Scaffold(body: child)));
  await tester.pumpAndSettle();
}

void main() {
  Future<MoneyApprovals> approvals(_Rpc rpc) async {
    final data = MoneyApprovals(zoneId: 'z', channel: 'production', cutsChannel: 'production', rpc: rpc.call);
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
    await _show(tester, MoneyBalancesTab(zoneId: 'z', zoneName: 'Iquique', canEdit: true, rpc: rpc.call, onOpenPerson: (_, __) async {}));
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

  test('el CSV de movimientos neutraliza fórmulas y separa la moneda', () {
    final csv = moneyMovementsCsv(const [MoneyMovement('p', '=1+1', 'Efectivo', 10, 'BOB', null)]);
    expect(csv, contains("'=1+1"));
    expect(csv, contains('10;BOB'));
  });
}
