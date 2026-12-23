import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'admin_push_target.dart';
import 'core/supabase_client.dart';

// El servidor manda solo datos (función merchant-push, app=admin) y aquí se arma el aviso.
// El SOS suena como alarma y se repite hasta abrirlo o hasta que alguien lo cierre.

final _notifications = FlutterLocalNotificationsPlugin();
String? _token;
StreamSubscription<String>? _refresh;
bool _ready = false;
Future<void>? _starting;

/// Un aviso por caso. El mismo número con la app abierta o cerrada (hashCode cambia).
@visibleForTesting
int adminPushId(String kind, String ref) {
  var hash = 17;
  for (final unit in '$kind/$ref'.codeUnits) {
    hash = (hash * 31 + unit) & 0x7fffffff;
  }
  return hash;
}

@pragma('vm:entry-point')
Future<void> adminPushBackground(RemoteMessage message) async {
  await _initNotifications();
  await _show(message.data);
}

Future<void> _initNotifications({void Function(NotificationResponse)? onTap}) => _notifications.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('ic_aviso')),
      onDidReceiveNotificationResponse: onTap,
    );

/// Canal de Android de cada aviso: se pueden silenciar por separado desde el teléfono.
(String, String) _channel(String kind) => switch (kind) {
      'support' => ('soporte', 'Mensajes a soporte'),
      'topup' || 'withdrawal' => ('billetera', 'Billetera: recargas y retiros'),
      'driver' || 'change' || 'document' => ('conductores', 'Conductores: altas, cambios y documentos'),
      _ => ('servicios', 'Pedidos, envíos y viajes con problemas'),
    };

Future<void> _show(Map<String, dynamic> data) async {
  final kind = data['kind']?.toString() ?? '', ref = data['ref']?.toString() ?? '';
  if (kind.isEmpty || ref.isEmpty) return;
  if (kind == 'close_sos') return _notifications.cancel(id: adminPushId('sos', ref));
  final AndroidNotificationDetails details;
  if (kind == 'sos') {
    details = AndroidNotificationDetails(
      'sos',
      'Alertas SOS',
      channelDescription: 'Suena fuerte hasta que abras la alerta.',
      importance: Importance.max,
      priority: Priority.max,
      sound: const RawResourceAndroidNotificationSound('alerta_sos'),
      audioAttributesUsage: AudioAttributesUsage.alarm,
      category: AndroidNotificationCategory.alarm,
      visibility: NotificationVisibility.public,
      color: const Color(0xFFDC2626),
      additionalFlags: Int32List.fromList(const [4]), // Se repite hasta atenderlo.
    );
  } else {
    final (id, name) = _channel(kind);
    details = AndroidNotificationDetails(
      id,
      name,
      importance: Importance.max,
      priority: Priority.high,
      visibility: NotificationVisibility.private,
      styleInformation: BigTextStyleInformation(data['body']?.toString() ?? ''),
    );
  }
  await _notifications.show(
    id: adminPushId(kind, ref),
    title: data['title']?.toString(),
    body: data['body']?.toString(),
    notificationDetails: NotificationDetails(android: details),
    payload: jsonEncode(data),
  );
}

void _tapped(String? payload) {
  try {
    adminPushTarget.value = AdminPushTarget.fromData(Map<String, dynamic>.from(jsonDecode(payload ?? '') as Map));
  } catch (_) {}
}

/// Se llama con el acceso de administrador ya validado. Nunca impide usar el panel.
Future<void> adminPushStart() => _starting ??= _start().whenComplete(() => _starting = null);

Future<void> _start() async {
  if (defaultTargetPlatform != TargetPlatform.android) return;
  try {
    if (!_ready) {
      await Firebase.initializeApp();
      await _initNotifications(onTap: (r) => _tapped(r.payload));
      final launch = await _notifications.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) _tapped(launch!.notificationResponse?.payload);
      FirebaseMessaging.onBackgroundMessage(adminPushBackground);
      FirebaseMessaging.onMessage.listen((m) => unawaited(_show(m.data)));
      _ready = true;
    }
    await _notifications
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    final token = await FirebaseMessaging.instance.getToken();
    if (token == null) return;
    await _register(token);
    _refresh ??= FirebaseMessaging.instance.onTokenRefresh.listen((t) => unawaited(_register(t).catchError((_) {})));
  } catch (e) {
    debugPrint('Avisos no disponibles: $e');
  }
}

Future<void> _register(String token) async {
  await supabase.rpc('admin_push_register_v1', params: {'p_token': token});
  _token = token;
}

/// Antes de cerrar sesión: este teléfono deja de recibir avisos.
Future<void> adminPushStop() async {
  await _refresh?.cancel();
  _refresh = null;
  final token = _token;
  _token = null;
  if (token == null) return;
  try {
    await _notifications.cancelAll();
    await supabase.rpc('admin_push_unregister_v1', params: {'p_token': token}).timeout(const Duration(seconds: 5));
  } catch (_) {}
}
