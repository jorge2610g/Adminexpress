import 'package:adminexpress/banner_placement_dimensions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('todas las posiciones de pantalla completa usan formato vertical', () {
    for (final key in [
      'popup',
      'popup_ride',
      'popup_parcel',
      'popup_market',
      'popup_driver',
    ]) {
      expect(bannerRecommendedDimensions(key), '1080 × 1920 px', reason: key);
      expect(bannerFrameAspectRatio(key), 9 / 16, reason: key);
    }
    expect(bannerRecommendedDimensions('home_landing'), '1280 × 400 px');
  });
}
