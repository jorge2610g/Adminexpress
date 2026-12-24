import 'dart:math';

import 'package:flutter/material.dart';

import 'admin_wallets_helpers.dart';
import 'admin_module_ui.dart' show adminConfirm, AdminDialogHeader, AdminMoreOptions, AdminWide, adminTitlePadding;
import 'core/admin_friendly_error.dart';
import 'core/admin_money.dart';
import 'core/supabase_client.dart';

// Dinero de una persona: ajustar su saldo y su suscripción. Lo usan Dinero, Suscripciones y las fichas.
// Cada acción devuelve true si algo cambió; los permisos los decide el servidor.

void _say(ScaffoldMessengerState messenger, String text) => messenger.showSnackBar(SnackBar(content: Text(text)));

int _int(Object? raw) => raw is num ? raw.toInt() : int.tryParse(raw?.toString() ?? '') ?? 0;

String _idempotencyKey() {
  final random = Random.secure();
  String part(int length) => List.generate(
        length,
        (_) => random.nextInt(16).toRadixString(16),
      ).join();
  return '${part(8)}-${part(4)}-4${part(3)}-'
      '${(8 + random.nextInt(4)).toRadixString(16)}${part(3)}-${part(12)}';
}

/// Claves para no aplicar dos veces la misma operación: se repite la clave al reintentar
/// lo mismo y se genera otra si cambia el monto, el motivo o el sentido.
class MoneyKeys {
  static final _pending = <String, (String, String)>{};

  static String of(String operation, String signature) {
    final found = _pending[operation];
    if (found != null && found.$1 == signature) return found.$2;
    final key = _idempotencyKey();
    _pending[operation] = (signature, key);
    return key;
  }

  static void done(String operation) => _pending.remove(operation);
}

/// Última pregunta antes de mover dinero.
Future<bool> confirmAdjustment(BuildContext context,
        {required String name, required String direction, required num amount, required String currency}) =>
    adminConfirm(
      context,
      title: 'Confirmar ajuste',
      text: direction == 'credit'
          ? 'Vas a SUMAR ${adminMoney(amount, currency)} al saldo de $name.'
          : 'Vas a RESTAR ${adminMoney(amount, currency)} del saldo de $name.',
      action: direction == 'credit' ? 'Sumar' : 'Restar',
      danger: direction != 'credit',
    );

Future<bool> adjustPersonWallet(BuildContext context,
    {required String zoneId, required String userId, required String name, required Object? balance, required String currency}) async {
  final messenger = ScaffoldMessenger.of(context);
  final amountController = TextEditingController();
  final reasonController = TextEditingController();
  final formKey = GlobalKey<FormState>();
  var direction = 'credit';
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, update) => AlertDialog(
        title: const Text('Ajustar saldo manualmente'),
        content: SizedBox(
          width: 420,
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$name · saldo actual ${adminWalletMoney(balance, currency)}'),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                        value: 'credit',
                        icon: Icon(Icons.add),
                        label: Text('Abonar')),
                    ButtonSegment(
                        value: 'debit',
                        icon: Icon(Icons.remove),
                        label: Text('Descontar')),
                  ],
                  selected: {direction},
                  onSelectionChanged: (v) => update(() => direction = v.first),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: amountController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                      labelText: 'Monto ($currency)',
                      border: const OutlineInputBorder()),
                  validator: (raw) {
                    final v = parseAdminMoney(raw ?? '', currency);
                    if (v == null || v <= 0) return 'Ingresa un monto mayor a 0';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: reasonController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                      labelText: 'Comentario / justificación (requerido)',
                      border: OutlineInputBorder()),
                  validator: (raw) => (raw ?? '').trim().length < 3
                      ? 'Escribe al menos 3 caracteres'
                      : null,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar')),
          FilledButton(
            style: direction == 'debit'
                ? FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFB3261E))
                : null,
            onPressed: () {
              if (formKey.currentState?.validate() == true) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: Text(direction == 'credit' ? 'Abonar' : 'Descontar'),
          ),
        ],
      ),
    ),
  );
  final amount = parseAdminMoney(amountController.text, currency);
  final reason = reasonController.text.trim();
  amountController.dispose();
  reasonController.dispose();
  if (confirmed != true || amount == null || userId.isEmpty || !context.mounted) return false;
  if (!await confirmAdjustment(context, name: name, direction: direction, amount: amount, currency: currency)) return false;
  final operation = 'adjust:$zoneId:$userId';
  try {
    final value = await supabase.rpc('admin_finance_adjust_wallet_v1', params: {
      'p_zone_id': zoneId,
      'p_user_id': userId,
      'p_direction': direction,
      'p_amount': amount,
      'p_reason': reason,
      'p_idempotency_key': MoneyKeys.of(operation, '$direction|$amount|$reason'),
    });
    MoneyKeys.done(operation);
    messenger.showSnackBar(SnackBar(
        content: Text('Ajuste aplicado. Saldo nuevo: ${adminWalletMoney(value is Map ? value['balance_after'] : null, currency)}.')));
    return true;
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    return false;
  }
}

Future<bool> grantDriverGift(BuildContext context, {required String channel, required Map<String, dynamic> driver, String defaultDays = ''}) async {
  final messenger = ScaffoldMessenger.of(context);
  final name = driver['full_name']?.toString().trim().isNotEmpty == true
      ? driver['full_name'].toString()
      : driver['email']?.toString() ?? 'este conductor';
      final ctrl = TextEditingController(text: defaultDays);
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text('Regalo de bienvenida · ' + name),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Se le activará una suscripción gratis para que pruebe Express. Después de esos días deberá pagar un plan.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Días de regalo'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Dar regalo'),
        ),
      ],
    ),
  );
  final days = int.tryParse(ctrl.text.trim());
  ctrl.dispose();
  if (ok != true) return false;
  if (days == null || days <= 0 || days > 365) {
    _say(messenger, 'Escribe un número de días entre 1 y 365.');
    return false;
  }
  try {
    await supabase.rpc(
      'admin_driver_welcome_gift_grant_v1',
      params: {
        'p_driver_id': driver['driver_id'],
        'p_days': days,
        'p_channel': channel,
      },
    );
    _say(messenger, 'Regalo de $days días activado para ' + name + '.');
    return true;
  } catch (e) {
    _say(messenger, 'No se pudo dar el regalo: ' + friendlyError(e));
    return false;
  }
}

Future<bool> removeDriverSubscription(BuildContext context, {required String channel, required Map<String, dynamic> driver}) async {
  final messenger = ScaffoldMessenger.of(context);
  final name = driver['full_name']?.toString().trim().isNotEmpty == true
      ? driver['full_name'].toString()
      : driver['email']?.toString() ?? 'este conductor';
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text('Quitar suscripción · ' + name),
      content: const Text(
        'Su suscripción termina ahora mismo. Si la zona exige suscripción y está conectado, quedará desconectado. No se devuelve dinero. Esta acción queda registrada en el historial.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB42318)),
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Quitar suscripción'),
        ),
      ],
    ),
  );
  if (ok != true) return false;
  try {
    await supabase.rpc(
      'admin_driver_subscription_remove_v1',
      params: {
        'p_driver_id': driver['driver_id'],
        'p_channel': channel,
        'p_notes': 'Suscripción quitada desde Adminexpress',
      },
    );
    _say(messenger, 'Suscripción quitada a ' + name + '.');
    return true;
  } catch (e) {
    _say(messenger, 'No se pudo quitar: ' + friendlyError(e));
    return false;
  }
}

Future<bool> assignDriverPlan(BuildContext context, {required String channel, required Map<String, dynamic> driver, required List<Map<String, dynamic>> plans, required String Function(Object?) money}) async {
  final messenger = ScaffoldMessenger.of(context);
  if (plans.isEmpty) return false;
  final validPlanIds =
      plans.map((plan) => _int(plan['id'])).toSet();
  final currentPlanId = _int(driver['plan_id']);
  int selected = validPlanIds.contains(currentPlanId)
      ? currentPlanId
      : _int(plans.first['id']);
  int customDays = 0;

  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setLocal) => AlertDialog(
        titlePadding: adminTitlePadding(context), title: AdminDialogHeader(
          child: Text(
            'Plan de ' +
                (driver['full_name']?.toString().trim().isNotEmpty == true
                    ? driver['full_name'].toString()
                    : driver['email']?.toString() ?? 'Conductor'),
          ),
        ),
        content: SizedBox(
          width: MediaQuery.of(dialogContext).size.width < 560
              ? MediaQuery.of(dialogContext).size.width - 96
              : 480,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final plan in plans)
                  RadioListTile<int>(
                    contentPadding: EdgeInsets.zero,
                    value: _int(plan['id']),
                    groupValue: selected,
                    title: Text(plan['name']?.toString() ?? 'Plan'),
                    secondary: Text(money(plan['amount']) + ' · ' + plan['days'].toString() + ' días',
                        style: const TextStyle(fontSize: 12, color: Color(0xFF667085))),
                    onChanged: (v) {
                      if (v != null) setLocal(() => selected = v);
                    },
                  ),
                AdminMoreOptions([
                  AdminWide(TextFormField(
                    initialValue: '$customDays',
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Días personalizados (opcional)',
                      helperText: '0 usa la duración normal del plan.',
                    ),
                    onChanged: (v) => customDays = int.tryParse(v) ?? 0,
                  )),
                ]),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Asignar'),
          ),
        ],
      ),
    ),
  );
  if (ok != true) return false;

  DateTime? expiry;
  if (customDays > 0) {
    expiry = DateTime.now().toUtc().add(Duration(days: customDays));
  }
  try {
    await supabase.rpc(
      'admin_set_driver_subscription_channel_v1',
      params: {
        'p_driver_id': driver['driver_id'],
        'p_plan_id': selected,
        'p_expires_at': expiry?.toIso8601String(),
        'p_notes': 'Asignado desde Adminexpress',
        'p_channel': channel,
      },
    );
    _say(messenger, 'Suscripción activada.');
    return true;
  } catch (e) {
    _say(messenger, 'No se pudo asignar: ' + friendlyError(e));
    return false;
  }
}
