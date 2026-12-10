import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final panel = File('lib/admin_gift_coupons.dart').readAsStringSync();
  final benefits = File('lib/admin_benefits.dart').readAsStringSync();
  final switches = File('lib/admin_feature_switches_card.dart').readAsStringSync();

  test('el panel genera, lista e imprime cupones de regalo con el logo de Express', () {
    expect(panel, contains("'admin_gift_coupons_generate_v1'"));
    expect(panel, contains("'admin_gift_coupons_list_v1'"));
    expect(panel, contains('assets/branding/express_logo.png'));
    expect(panel, contains('Printing.layoutPdf'));
    expect(panel, contains('Se guarda en una sola cuenta'));
    expect(panel, contains("'claimed' => 'En una cuenta'"));
  });

  test('la pestaña vive dentro de Cupones y promociones', () {
    expect(benefits, contains("'gifts': 'Cupones de regalo'"));
    expect(benefits, contains('AdminGiftCouponsPanel('));
  });

  test('el interruptor por alcance existe en el panel', () {
    expect(switches, contains("'gift_coupons_bulk_enabled'"));
  });

  test('el logo está declarado como asset', () {
    expect(File('pubspec.yaml').readAsStringSync(),
        contains('assets/branding/express_logo.png'));
    expect(File('assets/branding/express_logo.png').existsSync(), isTrue);
  });

  test('el PDF da alto acotado al contenido de la tarjeta (si no, sale vacía)', () {
    final src = File('lib/admin_gift_coupons.dart').readAsStringSync();
    expect(src, contains('pw.Expanded(\n                  child: pw.Padding('));
  });
}
