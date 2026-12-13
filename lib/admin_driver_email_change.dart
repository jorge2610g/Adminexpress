import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException;

import 'core/supabase_client.dart';

/// Valida el correo nuevo antes de llamar a la función del servidor.
/// Devuelve el mensaje de error o null si es válido.
String? validateDriverNewEmail(String raw, String currentEmail) {
  final email = raw.trim().toLowerCase();
  if (email.isEmpty) return 'Escribe el correo nuevo.';
  if (email.length > 254 || !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
    return 'Correo no válido.';
  }
  if (email == currentEmail.trim().toLowerCase()) {
    return 'El correo nuevo es igual al actual.';
  }
  return null;
}

const driverEmailChangeExplanation =
    'El conductor conserva su billetera, viajes y suscripción y entrará con el correo nuevo. '
    'El correo anterior queda libre: si se vuelve a usar, será una cuenta nueva solo de pasajero. '
    'Se cerrarán sus sesiones abiertas.';

/// Abre el flujo «Cambiar correo» de un conductor. Devuelve el correo nuevo si se
/// cambió, o null si se canceló o falló (el error ya se mostró al administrador).
Future<String?> showDriverEmailChangeFlow(
  BuildContext context, {
  required String userId,
  required String currentEmail,
}) async {
  final emailController = TextEditingController();
  var generate = false;
  String? fieldError;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setLocal) => AlertDialog(
        title: const Text('Cambiar correo del conductor'),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Correo actual: ${currentEmail.isEmpty ? '—' : currentEmail}'),
              const SizedBox(height: 8),
              TextField(
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
                autofocus: true,
                decoration: InputDecoration(labelText: 'Correo nuevo', errorText: fieldError),
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: generate,
                onChanged: (v) => setLocal(() => generate = v == true),
                title: const Text('Generar contraseña temporal'),
                subtitle: const Text('Se muestra una sola vez al terminar.'),
              ),
              const SizedBox(height: 8),
              const Text(driverEmailChangeExplanation, style: TextStyle(fontSize: 12.5)),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () async {
              final error = validateDriverNewEmail(emailController.text, currentEmail);
              if (error != null) {
                setLocal(() => fieldError = error);
                return;
              }
              final sure = await showDialog<bool>(
                context: dialogContext,
                builder: (c) => AlertDialog(
                  title: const Text('Confirmar cambio de correo'),
                  content: Text('¿Cambiar el correo de este conductor a ${emailController.text.trim().toLowerCase()}? '
                      'Se cerrarán sus sesiones abiertas.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Volver')),
                    FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Sí, cambiar correo')),
                  ],
                ),
              );
              if (sure == true && dialogContext.mounted) Navigator.pop(dialogContext, true);
            },
            child: const Text('Cambiar correo'),
          ),
        ],
      ),
    ),
  );
  final newEmail = emailController.text.trim().toLowerCase();
  emailController.dispose();
  if (confirmed != true || !context.mounted) return null;

  Map<String, dynamic> data;
  try {
    final result = await supabase.functions.invoke('admin-driver-email', body: {
      'user_id': userId,
      'new_email': newEmail,
      'generate_password': generate,
    });
    data = result.data is Map ? Map<String, dynamic>.from(result.data as Map) : {};
    if (result.status < 200 || result.status >= 300) {
      throw StateError(data['error']?.toString() ?? 'No se pudo cambiar el correo.');
    }
  } catch (e) {
    var message = e.toString().replaceFirst('Bad state: ', '');
    Map? details;
    if (e is FunctionException && e.details is Map) {
      details = e.details as Map;
      if (details['error'] != null) message = details['error'].toString();
    }
    final lostPassword = details?['temporary_password']?.toString();
    if (!context.mounted) return null;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('No se pudo completar'),
        content: SelectableText(lostPassword == null
            ? message
            : '$message\n\nContraseña temporal (solo se muestra ahora):\n$lostPassword'),
        actions: [FilledButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Entendido'))],
      ),
    );
    return null;
  }

  final password = data['temporary_password']?.toString();
  if (!context.mounted) return newEmail;
  await showDialog<void>(
    context: context,
    barrierDismissible: password == null,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Correo actualizado'),
      content: SelectableText('Correo nuevo: ${data['email'] ?? newEmail}\n'
          'Sesiones cerradas: ${data['closed_sessions'] ?? 0}\n'
          '${password == null ? '' : '\nContraseña temporal (solo se muestra ahora):\n$password\n\nEntrégala al conductor por un canal seguro.'}'),
      actions: [
        if (password != null)
          TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: password));
              if (dialogContext.mounted) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(const SnackBar(content: Text('Contraseña copiada.')));
              }
            },
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: const Text('Copiar'),
          ),
        FilledButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Listo')),
      ],
    ),
  );
  return (data['email']?.toString().isNotEmpty ?? false) ? data['email'].toString() : newEmail;
}
