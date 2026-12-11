import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:adminexpress/admin_withdrawal_settings.dart';

void main() {
  test('nombres de método de cobro', () {
    expect(withdrawalMethodLabel('bank'), 'Cuenta bancaria');
    expect(withdrawalMethodLabel('qr'), 'QR');
    expect(withdrawalMethodLabel('cash'), 'Efectivo');
  });

  test('la pestaña Retiros muestra las reglas y el interruptor está listado', () {
    final wallets = File('lib/admin_wallets.dart').readAsStringSync();
    expect(wallets, contains('AdminWithdrawalSettingsCard('));
    final card = File('lib/admin_withdrawal_settings.dart').readAsStringSync();
    expect(card, contains('admin_set_wallet_withdrawal_settings_v1'));
    final sw = File('lib/admin_feature_switches_card.dart').readAsStringSync();
    expect(sw, contains("'driver_withdrawals_enabled'"));
  });

  test('el QR del retiro se lee de los datos estructurados', () {
    expect(withdrawalQrPath({'qr_path': 'u/1.png'}), 'u/1.png');
    expect(withdrawalQrPath({'bank': 'Banco Unión'}), isNull);
    expect(withdrawalQrPath(null), isNull);
  });
}
