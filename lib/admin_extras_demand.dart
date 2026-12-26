import 'package:flutter/material.dart';

import 'admin_extras_model.dart';
import 'admin_module_ui.dart';
import 'admin_pricing_model.dart' show numText;
import 'admin_services_dialogs.dart' show SvNote;
import 'admin_services_model.dart';
import 'core/admin_money.dart';
import 'core/admin_ui.dart';

String extrasClock(int minutes) => '${minutes ~/ 60}:${'${minutes % 60}'.padLeft(2, '0')}';
String _time(DateTime at, Duration offset) {
  final t = at.toUtc().add(offset);
  return '${t.hour}:${'${t.minute}'.padLeft(2, '0')}';
}

String _people(int n) => n == 1 ? '1 pasajero' : '$n pasajeros';
String _free(int n) => n == 1 ? '1 conductor libre' : '$n conductores libres';
int _minutesSince(DateTime at, DateTime now) => now.difference(at).inMinutes.clamp(0, 100000);

const _muted = TextStyle(fontSize: 12.5, color: adminUiMuted);
const _strong = TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: adminUiInk);

/// «Ahora mismo»: gasto, barrios encendidos y los tranquilos.
class ExtrasNowCard extends StatelessWidget {
  const ExtrasNowCard({
    super.key,
    required this.live,
    required this.failure,
    required this.on,
    required this.enabled,
    required this.currency,
    required this.now,
    required this.map,
    required this.onStop,
    required this.onWhy,
    required this.onRetry,
  });

  /// Lo último que respondió el servidor; `null` si todavía no llegó nada.
  final ExtrasLive? live;
  final Object? failure;

  /// Demanda encendida (lo guardado) e interruptor de la ciudad.
  final bool on, enabled;
  final String currency;
  final DateTime now;
  final Widget map;
  final void Function(ExtrasActive)? onStop;
  final ValueChanged<ExtrasActive> onWhy;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final data = live;
    final active = data?.active ?? const <ExtrasActive>[];
    final full = data != null && data.cap > 0 && data.spent >= data.cap;
    return AdminCard(
      title: 'Ahora mismo',
      subtitle: data == null ? 'Se revisa cada minuto' : '${data.now} · se revisa cada minuto',
      trailing: active.isEmpty
          ? null
          : AdminStatusPill(
              label: active.length == 1 ? '1 encendida' : '${active.length} encendidas', color: adminUiBlue),
      children: [
        if (failure != null) ...[
          SvNote(
              '${extrasError(failure)}${data == null ? '' : ' Se muestra lo de las ${data.now}.'}', svRed,
              Icons.cloud_off_rounded),
          Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: onRetry, child: const Text('Reintentar'))),
        ],
        if (data != null) ...[
          Row(children: [
            const Expanded(child: Text('Gastado hoy', style: _muted)),
            Text('${adminMoney(data.spent, currency)} de ${adminMoney(data.cap, currency)}', style: _strong),
          ]),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: data.cap <= 0 ? 0 : (data.spent / data.cap).clamp(0, 1).toDouble(),
            minHeight: 6,
            borderRadius: BorderRadius.circular(3),
            color: full ? svRed : adminUiBlue,
            backgroundColor: adminUiLine,
          ),
          const SizedBox(height: 10),
          if (!enabled)
            const _Empty(Icons.visibility_off_outlined, 'El interruptor está apagado',
                'No se enciende ningún barrio ni se paga nada.', svGray)
          else if (!on)
            const _Empty(Icons.visibility_off_outlined, 'Apagado: no se enciende ningún barrio',
                'Enciéndelo arriba y guarda para que funcione solo.', svGray)
          else if (full)
            const SvNote('Se llegó al tope de hoy. No se enciende nada más hasta mañana.', svAmber,
                Icons.info_outline_rounded)
          else if (active.isEmpty)
            const _Empty(Icons.task_alt_rounded, 'Todo tranquilo', 'Se encenderá solo cuando falten conductores.',
                svGreen),
          for (final zone in active)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(children: [
                Expanded(
                  child: InkWell(
                    key: ValueKey('extras-why-${zone.eventId}'),
                    onTap: () => onWhy(zone),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                        Text(zone.name, style: _strong),
                        AdminStatusPill(label: '+ ${adminMoney(zone.amount, currency)}', color: adminUiBlue),
                      ]),
                      Text('${_people(zone.passengers)} pidiendo · ${_free(zone.drivers)}', style: _muted),
                      Text.rich(TextSpan(style: _muted, children: [
                        TextSpan(text: 'Encendida hace ${_minutesSince(zone.startedAt, now)} min · '),
                        const TextSpan(
                            text: '¿Por qué?',
                            style: TextStyle(color: adminUiBlue, fontWeight: FontWeight.w700)),
                      ])),
                    ]),
                  ),
                ),
                if (onStop != null) ...[
                  const SizedBox(width: 8),
                  OutlinedButton(
                    key: ValueKey('extras-stop-${zone.eventId}'),
                    style: OutlinedButton.styleFrom(
                        foregroundColor: svRed, side: const BorderSide(color: Color(0xFFFECDCA))),
                    onPressed: () => onStop!(zone),
                    child: const Text('Apagar'),
                  ),
                ],
              ]),
            ),
        ] else if (failure == null)
          const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator())),
        map,
        if (data != null && on && enabled && data.quiet.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text('Tranquilos (${data.quiet.length}): ${data.quiet.join(', ')}.', style: _muted),
          ),
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.icon, this.title, this.text, this.color);

  final IconData icon;
  final String title, text;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(children: [
          Icon(icon, size: 32, color: color),
          const SizedBox(height: 6),
          Text(title, textAlign: TextAlign.center, style: _strong),
          Text(text, textAlign: TextAlign.center, style: _muted),
        ]),
      );
}

/// «Lo que pasó hoy»: cada adicional por demanda que ya se apagó.
class ExtrasHistoryCard extends StatelessWidget {
  const ExtrasHistoryCard({super.key, required this.live, required this.currency, required this.now});

  final ExtrasLive live;
  final String currency;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final offset = live.offset(now);
    final total = live.today.fold<num>(0, (sum, e) => sum + e.paid);
    return AdminCard(title: 'Lo que pasó hoy', children: [
      if (live.today.isEmpty)
        const Text('Hoy todavía no se apagó ningún adicional por demanda.', style: _muted),
      for (final e in live.today)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('${e.name} · + ${adminMoney(e.amount, currency)}', style: _strong)),
              Text(adminMoney(e.paid, currency), style: _strong),
            ]),
            Text('${_time(e.startedAt, offset)} a ${_time(e.endedAt, offset)} · ${_people(e.passengers)} pidiendo · '
                '${e.trips == 1 ? '1 viaje tomado' : '${e.trips} viajes tomados'}', style: _muted),
            if (extrasEndReasons[e.reason] != null) Text(extrasEndReasons[e.reason]!, style: _muted),
          ]),
        ),
      if (live.today.isNotEmpty)
        Row(children: [
          const Expanded(child: Text('Pagado en estos', style: _strong)),
          Text(adminMoney(total, currency), style: _strong),
        ]),
    ]);
  }
}

/// «¿Por qué se encendió?». Devuelve `true` si se pidió apagarlo.
Future<bool?> showExtrasWhy(BuildContext context,
    {required ExtrasActive zone,
    required ExtrasLive live,
    required Map<String, num> demand,
    required String currency,
    required DateTime now,
    required bool canStop}) {
  final missing = zone.passengers - zone.drivers;
  return showDialog<bool>(
    context: context,
    builder: (context) => AdminWindow(
      title: '¿Por qué se encendió?',
      subtitle: '${zone.name} · hoy a las ${_time(zone.startedAt, live.offset(now))}',
      width: 460,
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar')),
        if (canStop)
          OutlinedButton(
            style: OutlinedButton.styleFrom(foregroundColor: svRed, side: const BorderSide(color: Color(0xFFFECDCA))),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Apagar'),
          ),
      ],
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(
            'En los últimos ${numText(demand['window_minutes'])} min piden ${_people(zone.passengers)} y hay '
            '${_free(zone.drivers)} en el barrio o a ${numText(demand['radius_m'])} m de su centro.',
            style: const TextStyle(fontSize: 13.5, color: adminUiInk)),
        const SizedBox(height: 12),
        AdminInfoGrid([
          ('Pasajeros pidiendo', '${zone.passengers}'),
          ('Conductores libres', '${zone.drivers}'),
          ('Faltan', '${missing < 0 ? 0 : missing}'),
          ('Paga por viaje', '+ ${adminMoney(zone.amount, currency)}'),
          ('Encendida hace', '${_minutesSince(zone.startedAt, now)} min'),
          ('Viajes tomados', '${zone.trips}'),
        ]),
        SvNote(
            'Paga más cuantos más conductores faltan, de ${adminMoney(demand['min_amount'], currency)} a '
            '${adminMoney(demand['max_amount'], currency)}. Mientras está encendida el monto solo puede subir.',
            svGray,
            Icons.trending_up_rounded),
      ]),
    ),
  );
}

/// Un número que se sube o baja con dos botones.
class ExtrasStepper extends StatelessWidget {
  const ExtrasStepper({
    super.key,
    required this.id,
    required this.label,
    required this.value,
    required this.text,
    required this.min,
    required this.max,
    required this.step,
    required this.onChanged,
  });

  final String id, label, text;
  final num value, min, max, step;
  final ValueChanged<num>? onChanged;

  void _move(int way) {
    var next = (value + way * step).clamp(min, max);
    next = num.parse(next.toStringAsFixed(2));
    onChanged!(next == next.roundToDouble() ? next.toInt() : next);
  }

  Widget _button(String name, IconData icon, String tooltip, int way, bool can) => IconButton.outlined(
        key: ValueKey('extras-$name-$id'),
        tooltip: '$tooltip: $label',
        visualDensity: VisualDensity.compact,
        onPressed: onChanged != null && can ? () => _move(way) : null,
        icon: Icon(icon, size: 18),
      );

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 13, color: adminUiInk))),
          _button('less', Icons.remove_rounded, 'Menos', -1, value > min),
          SizedBox(
            width: 96,
            child: FittedBox(fit: BoxFit.scaleDown, child: Text(text, style: _strong)),
          ),
          _button('more', Icons.add_rounded, 'Más', 1, value < max),
        ]),
      );
}
