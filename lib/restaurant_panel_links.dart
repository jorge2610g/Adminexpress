/// Qué hacer con cada enlace del panel del restaurante abierto dentro de la app.
enum RestaurantPanelLink { inside, backToAdmin, outside }

RestaurantPanelLink restaurantPanelLink(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null) return RestaurantPanelLink.outside;
  if (uri.scheme == 'about' || uri.scheme == 'blob' || uri.scheme == 'data') {
    return RestaurantPanelLink.inside;
  }
  if (uri.scheme != 'https') return RestaurantPanelLink.outside;
  final host = uri.host.toLowerCase();
  if (host == 'admin.expressviajes.online') {
    return RestaurantPanelLink.backToAdmin;
  }
  if (host == 'expressviajes.online') return RestaurantPanelLink.inside;
  // Conectar Mercado Pago vuelve al portal: tiene que quedar en la misma pantalla.
  final mercado = RegExp(
      r'(^|\.)(mercadopago|mercadolibre|mercadolivre)\.(com|cl)(\.[a-z]{2})?$');
  return mercado.hasMatch(host)
      ? RestaurantPanelLink.inside
      : RestaurantPanelLink.outside;
}
