import 'package:adminexpress/banner_form_validation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String? check(String link) => validateBannerDraft(
      title: 'Promo', link: link, hasImage: true, seconds: 5);

  test('la URL del banner es opcional', () {
    expect(check(''), isNull);
    expect(check('   '), isNull);
  });

  test('si se escribe, debe ser HTTPS válida', () {
    expect(check('https://ejemplo.com/promo'), isNull);
    expect(check('http://ejemplo.com'), isNotNull);
    expect(check('no es url'), isNotNull);
  });
}
