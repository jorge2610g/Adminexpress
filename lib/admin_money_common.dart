import 'package:flutter/material.dart';

import 'admin_b_ui.dart';
import 'admin_services_dialogs.dart';
import 'admin_services_model.dart';
import 'core/admin_money.dart';
import 'core/supabase_client.dart';

// Lo que comparten las pestañas de Dinero.

typedef MoneyRpc = Future<dynamic> Function(String name, Map<String, dynamic> params);

Future<dynamic> moneyRpc(String name, Map<String, dynamic> params) async => supabase.rpc(name, params: params);

Map<String, dynamic> moneyMap(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Map<String, dynamic>> moneyRows(Object? v) => [for (final e in (v is List ? v : const [])) if (e is Map) moneyMap(e)];

num moneyNum(Object? v) => v is num ? v : num.tryParse('${v ?? ''}') ?? 0;

/// «Hoy 11:02», «23/12 18:30»; vacío si no hay fecha.
String moneyWhen(Object? raw) {
  final at = serviceDate(raw);
  if (at == null) return '';
  final text = serviceClock(at);
  return text.length == 5 ? 'Hoy $text' : text;
}

/// Importes por moneda, sin sumar nunca dos distintas.
String moneyByCurrency(Map<String, num> totals) =>
    totals.entries.map((e) => adminMoney(e.value, e.key)).join(' · ');

/// Botón de una fila; en rojo lo que rechaza.
Widget moneyReject(String label, VoidCallback? onPressed, [BuildContext? small]) => OutlinedButton(
      style: small != null
          ? adminSmallButton(small, foreground: svRed, border: const Color(0xFFFECDCA))
          : OutlinedButton.styleFrom(foregroundColor: svRed, side: const BorderSide(color: Color(0xFFFECDCA))),
      onPressed: onPressed,
      child: Text(label),
    );

Widget moneyAmount(String text, [Color color = svInk]) =>
    Text(text, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: color));

/// Lo que no se pudo cargar, con su botón para volver a intentarlo.
Widget moneyError(String text, VoidCallback onRetry) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SvNote(text, svRed, Icons.cloud_off_rounded),
        TextButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh_rounded, size: 18), label: const Text('Reintentar')),
      ]),
    );
