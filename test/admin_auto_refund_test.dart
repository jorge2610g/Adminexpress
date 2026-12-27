import 'dart:io';

import 'package:adminexpress/admin_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('interruptor de la devolución automática en las reglas de pedidos', () {
    final (title, text) = adminRuleTexts['marketplace_auto_refund_enabled']!;
    expect(title, 'Devolución automática del local');
    expect(text, contains('el dinero vuelve solo al cliente'));
    expect(File('lib/admin_panel.dart').readAsStringSync(),
        contains("'marketplace_auto_refund_enabled',"));
  });

  test('un reembolso sin confirmar no se anuncia como hecho', () {
    final dialogs = File('lib/admin_services_dialogs.dart').readAsStringSync();
    final pending = dialogs.indexOf("data['pending'] == true");
    expect(pending, greaterThan(0));
    expect(pending, lessThan(dialogs.indexOf("data['ok'] == true) return 'Reembolso hecho")));
    expect(dialogs, contains('Mercado Pago está procesando la devolución. Te avisamos si falla.'));
  });
}
