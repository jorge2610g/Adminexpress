import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException;

import 'core/supabase_client.dart';

/// Valida el correo nuevo antes de llamar a la función del servidor.
/// Devuelve el mensaje de error o null si es válido.
String? validateDriverNewEmail(String raw, String currentEmail) {
  final email = raw.trim().toLowerCase();
  if (email.isEmpty) return 'Escribe el correo nuevo.';
  if (email.length > 254 || !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@.]{2,}$').hasMatch(email)) {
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

/// Aviso cuando el correo nuevo lo ocupa una cuenta vacía.
String emptyAccountDetail(Object? name, Object? createdAt) {
  final who = (name?.toString().trim() ?? '').isEmpty ? 'Cuenta sin nombre' : name.toString().trim();
  final date = DateTime.tryParse(createdAt?.toString() ?? '')?.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  final when = date == null ? '' : ', creada el ${two(date.day)}/${two(date.month)}/${date.year}';
  return '$who$when. No tiene viajes, pedidos ni saldo.';
}

/// Resultado del diálogo: correo que quedó en la cuenta (si cambió) y contraseña temporal.
class DriverEmailChangeOutcome {
  const DriverEmailChangeOutcome({required this.email, this.password, this.closedSessions = 0, this.warning});
  final String email;
  final String? password;
  final int closedSessions;
  final String? warning;
}

/// Abre el flujo «Cambiar correo» de un conductor. Devuelve el correo nuevo si se
/// cambió, o null si se canceló o no cambió (el error ya se mostró al administrador).
Future<String?> showDriverEmailChangeFlow(
  BuildContext context, {
  required String userId,
  required String currentEmail,
}) async {
  final outcome = await showDialog<DriverEmailChangeOutcome>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _DriverEmailChangeDialog(userId: userId, currentEmail: currentEmail),
  );
  if (outcome == null) return null;
  if (context.mounted) {
    final password = outcome.password;
    await showDialog<void>(
      context: context,
      barrierDismissible: password == null,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Correo actualizado'),
        content: SelectableText('Correo nuevo: ${outcome.email}\n'
            'Sesiones cerradas: ${outcome.closedSessions}\n'
            '${outcome.warning == null ? '' : '\n${outcome.warning}\n'}'
            '${password == null ? '' : '\nContraseña temporal (solo se muestra ahora):\n$password\n\nEntrégala al conductor por un canal seguro.'}'),
        actions: [
          if (password != null)
            TextButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: password));
                if (dialogContext.mounted) {
                  ScaffoldMessenger.of(dialogContext)
                      .showSnackBar(const SnackBar(content: Text('Contraseña copiada.')));
                }
              },
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: const Text('Copiar'),
            ),
          FilledButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Listo')),
        ],
      ),
    );
  }
  return outcome.email;
}

class _DriverEmailChangeDialog extends StatefulWidget {
  const _DriverEmailChangeDialog({required this.userId, required this.currentEmail});
  final String userId;
  final String currentEmail;

  @override
  State<_DriverEmailChangeDialog> createState() => _DriverEmailChangeDialogState();
}

class _DriverEmailChangeDialogState extends State<_DriverEmailChangeDialog> {
  final _email = TextEditingController();
  bool _generate = false;
  bool _busy = false;
  String? _fieldError;
  String? _serverError;
  /// Datos de la cuenta vacía que ocupa el correo escrito; null en el estado normal.
  Map<String, dynamic>? _emptyHolder;
  final _noticeKey = GlobalKey();

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final error = validateDriverNewEmail(_email.text, widget.currentEmail);
    if (error != null) {
      setState(() => _fieldError = error);
      return;
    }
    final newEmail = _email.text.trim().toLowerCase();
    // Con el aviso de cuenta vacía a la vista, el botón ya es la confirmación.
    final release = _emptyHolder != null;
    if (!release) {
      final sure = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Confirmar cambio de correo'),
          content: Text('¿Cambiar el correo de este conductor a $newEmail? Se cerrarán sus sesiones abiertas.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Volver')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Sí, cambiar correo')),
          ],
        ),
      );
      if (sure != true || !mounted || _busy) return;
    }
    setState(() {
      _busy = true;
      _fieldError = null;
      _serverError = null;
    });
    try {
      final result = await supabase.functions.invoke('admin-driver-email', body: {
        'user_id': widget.userId,
        'new_email': newEmail,
        'generate_password': _generate,
        if (release) 'release_empty': true,
      });
      final data = result.data is Map ? Map<String, dynamic>.from(result.data as Map) : <String, dynamic>{};
      if (result.status < 200 || result.status >= 300) {
        throw StateError(data['error']?.toString() ?? 'No se pudo cambiar el correo.');
      }
      if (!mounted) return;
      Navigator.pop(
        context,
        DriverEmailChangeOutcome(
          email: (data['email']?.toString().isNotEmpty ?? false) ? data['email'].toString() : newEmail,
          password: data['temporary_password']?.toString(),
          closedSessions: (data['closed_sessions'] as num?)?.toInt() ?? 0,
          warning: data['warning']?.toString(),
        ),
      );
    } catch (e) {
      var message = e.toString().replaceFirst('Bad state: ', '');
      Map<String, dynamic>? emptyHolder;
      if (e is FunctionException && e.details is Map) {
        final details = e.details as Map;
        if (details['error'] != null) message = details['error'].toString();
        if (details['code'] == 'empty_account') {
          final holder = details['holder'];
          emptyHolder = holder is Map ? Map<String, dynamic>.from(holder) : <String, dynamic>{};
        }
        // Si el servidor ya cambió el correo, se refleja igual en la ficha.
        final changed = details['email']?.toString();
        if (changed != null && changed.isNotEmpty && mounted) {
          Navigator.pop(context, DriverEmailChangeOutcome(email: changed, password: details['temporary_password']?.toString(), warning: message));
          return;
        }
      }
      if (mounted) {
        setState(() {
          _busy = false;
          _emptyHolder = emptyHolder;
          _serverError = emptyHolder == null ? message : null;
        });
        if (emptyHolder != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            final notice = _noticeKey.currentContext;
            if (notice != null) Scrollable.ensureVisible(notice);
          });
        }
      }
    }
  }

  Widget _emptyNotice(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      key: _noticeKey,
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: colors.tertiaryContainer, borderRadius: BorderRadius.circular(10)),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: colors.onTertiaryContainer),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Ese correo tiene una cuenta vacía', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(emptyAccountDetail(_emptyHolder?['name'], _emptyHolder?['created_at'])),
          const SizedBox(height: 4),
          const Text('Pide al conductor que cierre sesión en la app antes de seguir.'),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: const Text('Cambiar correo del conductor'),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Correo actual: ${widget.currentEmail.isEmpty ? '—' : widget.currentEmail}'),
              const SizedBox(height: 8),
              TextField(
                controller: _email,
                enabled: !_busy,
                keyboardType: TextInputType.emailAddress,
                autofocus: true,
                onChanged: (_) {
                  if (_emptyHolder != null) setState(() => _emptyHolder = null);
                },
                decoration: InputDecoration(labelText: 'Correo nuevo', errorText: _fieldError),
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                checkboxScaleFactor: 20 / 18,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _generate,
                onChanged: _busy ? null : (v) => setState(() => _generate = v == true),
                title: const Text('Generar contraseña temporal'),
                subtitle: const Text('Se muestra una sola vez al terminar.'),
              ),
              const SizedBox(height: 8),
              const Text(driverEmailChangeExplanation, style: TextStyle(fontSize: 12.5)),
              if (_serverError != null) ...[
                const SizedBox(height: 10),
                Text(_serverError!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
              if (_emptyHolder != null) _emptyNotice(context),
              if (_busy) const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator()),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: Text(_emptyHolder == null ? 'Cambiar correo' : 'Borrar cuenta vacía y cambiar correo',
                textAlign: TextAlign.center),
          ),
        ],
      ),
    );
  }
}
