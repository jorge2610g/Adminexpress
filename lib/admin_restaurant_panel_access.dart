import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'core/open_window.dart';
import 'core/supabase_client.dart';
import 'restaurant_panel_screen_app.dart'
    if (dart.library.js_interop) 'restaurant_panel_screen_web.dart';

const _restaurantPortalUrl = 'https://expressviajes.online/restaurantes/';

/// Cuentas de Express del acceso temporal: no son del local y no se muestran entre las suyas.
bool isTemporaryPanelAccess(Object? email) =>
    email.toString().toLowerCase().endsWith('@panel.expressviajes.online');

/// «Ir al panel del restaurante»: abre el portal real de restaurantes con un acceso
/// temporal (30 minutos) de Express. Desde ahí se editan productos, horarios,
/// perfil y todo lo demás, igual que lo ve el restaurante. Cada acceso queda registrado.
/// [channel] es el entorno elegido en el panel y el que se ve dentro, aunque el local no tenga
/// cuenta en ese entorno.
/// En la app del teléfono se abre en una pantalla propia, sin salir al navegador.
Future<void> goToRestaurantPanel(
    BuildContext context, Map<String, dynamic> merchant,
    {required String channel}) async {
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  // Se abre ya, durante el clic, para que el navegador no bloquee la ventana.
  final window = openBlankWindow();
  try {
    final result = await supabase.functions.invoke(
      'admin-restaurant-access',
      body: {
        'action': 'enter_panel',
        'merchant_id': merchant['id'],
        'channel': channel,
      },
    );
    final data = result.data is Map
        ? Map<String, dynamic>.from(result.data as Map)
        : <String, dynamic>{};
    final token = data['token_hash']?.toString();
    if (result.status < 200 || result.status >= 300 || token == null) {
      throw StateError(
          data['error']?.toString() ?? 'No se pudo crear el acceso temporal.');
    }
    final url = Uri.parse(_restaurantPortalUrl)
        .replace(queryParameters: {'admin_access': token}).toString();
    if (restaurantPanelInsideApp) {
      await navigator.push(MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => restaurantPanelScreen(
          url: url,
          name: merchant['name']?.toString() ?? 'Restaurante',
        ),
      ));
      return;
    }
    if (!navigateWindow(window, url)) {
      await launchUrl(Uri.parse(url), webOnlyWindowName: '_blank');
    }
    messenger.showSnackBar(SnackBar(
        content: Text(
            'Entrando al panel de ${merchant['name'] ?? 'el restaurante'} en ${channel == 'preview' ? 'Prueba' : 'Producción'} (acceso temporal de 30 minutos).')));
  } catch (error) {
    closeWindow(window);
    var message = error.toString().replaceFirst('Bad state: ', '');
    if (error is FunctionException) {
      final details = error.details;
      if (details is Map && details['error'] != null) {
        message = details['error'].toString();
      }
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }
}
