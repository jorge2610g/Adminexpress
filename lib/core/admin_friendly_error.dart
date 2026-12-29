import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

/// Postgres deshizo toda la operación: deadlock, bloqueo no disponible o consulta cortada.
const _serverBusyCodes = {'40P01', '55P03', '57014'};

bool _looksOffline(String raw) =>
    raw.contains('socketexception') ||
    raw.contains('failed host lookup') ||
    raw.contains('network') ||
    raw.contains('connection') ||
    raw.contains('timeout');

/// El servidor no respondió, así que un cambio pudo haberse hecho o no.
/// En la web, el fallo de red llega como `ClientException`.
bool _noResponse(Object? error) {
  if (error is PostgrestException &&
      (error.code == 'P0001' || _serverBusyCodes.contains(error.code))) {
    return false;
  }
  final raw = (error ?? '').toString().toLowerCase();
  return _looksOffline(raw) || raw.contains('clientexception');
}

/// Mensaje para una acción que cambia un servicio ([noun]: viaje, envío o pedido).
/// Sin respuesta del servidor no se sabe si se hizo: hay que revisar antes de repetir.
String actionError(Object? error, String noun) => _noResponse(error)
    ? 'No llegó la respuesta. Puede que el cambio ya esté hecho: cierra y revisa el $noun antes de repetir.'
    : friendlyError(error);

/// Convierte un error técnico en un mensaje claro para el administrador.
///
/// El detalle técnico no se muestra en pantalla: quien administra necesita saber qué
/// pasó y qué puede hacer, no el nombre de una función ni un código de la base de datos.
String friendlyError(Object? error) {
  final raw = (error ?? '').toString().toLowerCase();
  if (raw.contains('invalid login') || raw.contains('invalid_credentials')) {
    return 'Correo o contraseña incorrectos.';
  }
  if (raw.contains('no autorizado') ||
      raw.contains('permission denied') ||
      raw.contains('not authorized') ||
      raw.contains('forbidden')) {
    return 'Tu cuenta no tiene acceso a esta información.';
  }
  if (raw.contains('jwt') ||
      raw.contains('session expired') ||
      raw.contains('sesión')) {
    return 'Tu sesión venció. Vuelve a entrar al panel.';
  }
  // Antes que la red: «statement timeout» es una respuesta del servidor, no falta de internet.
  if (error is PostgrestException && _serverBusyCodes.contains(error.code)) {
    return 'El servidor estaba ocupado. Inténtalo de nuevo.';
  }
  if (_looksOffline(raw)) {
    return 'No hay conexión con el servidor. Revisa tu internet e inténtalo de nuevo.';
  }
  // Mensajes en español de nuestras funciones (`raise exception`, P0001).
  // Otros códigos son errores SQL internos y no se muestran.
  if (error is PostgrestException && error.code == 'P0001') {
    final msg = error.message.trim();
    if (msg.isNotEmpty) return msg;
  }
  return 'No se pudo completar la acción. Intenta de nuevo.';
}
