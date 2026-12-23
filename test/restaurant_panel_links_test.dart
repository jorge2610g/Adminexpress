import 'package:adminexpress/restaurant_panel_links.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('el portal y Mercado Pago quedan dentro; el resto sale de la app', () {
    for (final url in [
      'https://expressviajes.online/restaurantes/?admin_access=x',
      'https://auth.mercadopago.com/authorization?x=1',
      'https://www.mercadopago.cl/',
      'https://auth.mercadopago.com.bo/',
      'about:blank',
    ]) {
      expect(restaurantPanelLink(url), RestaurantPanelLink.inside, reason: url);
    }
    for (final url in [
      'https://wa.me/56900000000',
      'tel:+56900000000',
      'http://expressviajes.online/',
      'https://expressviajes.online.otro.com/',
      'https://mercadopago.com.otro.com/',
      'https://falsomercadopago.com/',
    ]) {
      expect(restaurantPanelLink(url), RestaurantPanelLink.outside, reason: url);
    }
    expect(restaurantPanelLink('https://admin.expressviajes.online/'),
        RestaurantPanelLink.backToAdmin);
  });
}
