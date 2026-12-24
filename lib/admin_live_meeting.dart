import 'package:flutter/material.dart';

import 'core/admin_controls.dart';
import 'core/admin_ui.dart' show adminUiMuted;
import 'admin_module_ui.dart';
import 'admin_notices_editor.dart' show confirmNoticePush;
import 'core/admin_dropdown_field.dart';
import 'core/admin_friendly_error.dart';
import 'core/supabase_client.dart';

/// «En directo»: activa una reunión de Google Meet. A los conductores les aparece un
/// círculo parpadeante en su pantalla con el botón para entrar.
const Color _live = Color(0xFFE5252A);
const Color _muted = Color(0xFF64748B);

class AdminLiveMeetingRpc {
  static const get = 'admin_live_meeting_get_v1';
  static const save = 'admin_live_meeting_save_v1';
  static const end = 'admin_live_meeting_end_v1';

  static bool isMeetUrl(String url) => RegExp(
        r'^https://meet\.google\.com/[A-Za-z0-9_?=&./-]+$',
        caseSensitive: false,
      ).hasMatch(url.trim());

  /// Hora de apagado de hoy (o de mañana si ya pasó). `null` si no se indicó hora.
  static DateTime? endsAt(TimeOfDay? time, DateTime now) {
    if (time == null) return null;
    var at = DateTime(now.year, now.month, now.day, time.hour, time.minute);
    if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
    return at;
  }
}

class AdminLiveMeetingTab extends StatefulWidget {
  final String channel;
  final String? zoneId;
  final String? zoneName;
  final bool operatorOnly;
  final bool canEdit;

  const AdminLiveMeetingTab({
    super.key,
    required this.channel,
    required this.zoneId,
    this.zoneName,
    this.operatorOnly = false,
    this.canEdit = false,
  });

  @override
  State<AdminLiveMeetingTab> createState() => _AdminLiveMeetingTabState();
}

class _AdminLiveMeetingTabState extends State<AdminLiveMeetingTab> {
  final title = TextEditingController(text: 'Reunión con conductores');
  final message = TextEditingController(
    text:
        'Estamos reunidos por Google Meet. Entra para escuchar las novedades y hacer tus preguntas.',
  );
  final link = TextEditingController();
  String audience = 'drivers';
  bool allZones = false;
  bool sendPush = true;
  TimeOfDay? endTime;
  bool busy = false;
  bool loading = true;
  Object? loadError;
  int request = 0;
  Map<String, dynamic>? current;

  bool get active => current?['active'] == true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AdminLiveMeetingTab old) {
    super.didUpdateWidget(old);
    if (old.zoneId != widget.zoneId || old.channel != widget.channel) _load();
  }

  @override
  void dispose() {
    title.dispose();
    message.dispose();
    link.dispose();
    super.dispose();
  }

  String? get _scopeZone => allZones ? null : widget.zoneId;

  Future<void> _load() async {
    final ticket = ++request;
    setState(() {
      loading = true;
      loadError = null;
    });
    try {
      final value = await supabase.rpc(
        AdminLiveMeetingRpc.get,
        params: {'p_channel': widget.channel, 'p_zone_id': _scopeZone},
      );
      if (!mounted || ticket != request) return;
      setState(() {
        current = value is Map ? Map<String, dynamic>.from(value) : null;
        final m = current;
        if (m != null && m['active'] == true) {
          title.text = m['title']?.toString() ?? title.text;
          message.text = m['message']?.toString() ?? message.text;
          link.text = m['meet_url']?.toString() ?? link.text;
          audience = m['audience']?.toString() ?? audience;
        }
      });
    } catch (e) {
      if (mounted && ticket == request) {
        setState(() {
          current = null;
          loadError = e;
        });
      }
    } finally {
      if (mounted && ticket == request) setState(() => loading = false);
    }
  }

  void _toast(Object message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message is String ? message : friendlyError(message)),
      ),
    );
  }

  Future<void> _start() async {
    if (busy) return;
    if (title.text.trim().isEmpty) {
      _toast('Escribe un título.');
      return;
    }
    if (!AdminLiveMeetingRpc.isMeetUrl(link.text)) {
      _toast(
          'El enlace debe ser de Google Meet (https://meet.google.com/...).');
      return;
    }
    setState(() => busy = true);
    if (sendPush) {
      final ok = await confirmNoticePush(context,
          channel: widget.channel,
          text: 'Se mostrará la reunión y se avisará al teléfono.',
          audience: audience,
          zoneId: _scopeZone,
          partnerId: null);
      if (!mounted) return;
      if (!ok) return setState(() => busy = false);
    }
    try {
      await supabase.rpc(
        AdminLiveMeetingRpc.save,
        params: {
          'p_channel': widget.channel,
          'p_zone_id': _scopeZone,
          'p_title': title.text.trim(),
          'p_message': message.text.trim(),
          'p_meet_url': link.text.trim(),
          'p_audience': audience,
          'p_ends_at': AdminLiveMeetingRpc.endsAt(endTime, DateTime.now())
              ?.toUtc()
              .toIso8601String(),
          'p_send_push': sendPush,
        },
      );
      await _load();
      _toast('Reunión empezada. El círculo ya se ve en la app.');
    } catch (e) {
      _toast(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _end() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await supabase.rpc(
        AdminLiveMeetingRpc.end,
        params: {'p_channel': widget.channel, 'p_zone_id': _scopeZone},
      );
      await _load();
      _toast('Reunión terminada. El círculo desapareció.');
    } catch (e) {
      _toast(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final joins = (current?['joins'] as num?)?.toInt() ?? 0;
    final fields = <Widget>[
      TextField(controller: title, maxLength: 80, decoration: const InputDecoration(labelText: 'Título', counterText: '')),
      TextField(
        controller: link,
        keyboardType: TextInputType.url,
        decoration: const InputDecoration(
          labelText: 'Enlace de Google Meet',
          hintText: 'https://meet.google.com/abc-defg-hij',
        ),
      ),
      AdminDropdownField<String>(
        initialValue: audience,
        decoration: const InputDecoration(labelText: 'Quién la ve'),
        items: const [
          DropdownMenuItem(value: 'drivers', child: Text('Conductores')),
          DropdownMenuItem(value: 'passengers', child: Text('Pasajeros')),
          DropdownMenuItem(value: 'all', child: Text('Todos')),
        ],
        onChanged: (v) {
          if (v != null) setState(() => audience = v);
        },
      ),
      AdminDropdownField<bool>(
        initialValue: allZones,
        decoration: const InputDecoration(labelText: 'Zona'),
        items: [
          DropdownMenuItem(value: false, child: Text(widget.zoneName ?? 'Zona seleccionada')),
          if (!widget.operatorOnly) const DropdownMenuItem(value: true, child: Text('Todas las zonas')),
        ],
        onChanged: (v) {
          if (v == null) return;
          setState(() => allZones = v);
          _load();
        },
      ),
    ];
    final note = TextField(
        controller: message,
        maxLength: 300,
        minLines: 2,
        maxLines: 4,
        decoration: const InputDecoration(labelText: 'Mensaje corto', counterText: ''),
    );
    return AdminModulePage(
      children: [
        AdminCard(
          title: 'Reunión por Google Meet',
          subtitle: 'Un círculo parpadea en la app; al tocarlo entran.',
          trailing: loading
              ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : loadError != null
                  ? null
                  : _StatePill(active: active),
          children: [
            if (loadError != null)
              Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text('No se pudo saber si hay una reunión: ${friendlyError(loadError)}', style: const TextStyle(color: _live)),
                TextButton(onPressed: _load, child: const Text('Reintentar')),
              ]),
            if (!widget.canEdit && active) Text('${title.text}\n${link.text}'),
            if (widget.canEdit) ...[
            LayoutBuilder(builder: (_, box) {
              final per = box.maxWidth < 560 ? 1 : box.maxWidth < 800 ? 2 : 4;
              final width = (box.maxWidth - 12 * (per - 1)) / per;
              return Wrap(spacing: 12, runSpacing: 14, children: [
                for (final f in fields) SizedBox(width: width.floorToDouble(), child: f),
                SizedBox(width: box.maxWidth, child: note),
              ]);
            }),
            Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
              Text(endTime == null
                  ? 'Se apaga solo: sin hora (lo terminas tú)'
                  : 'Se apaga solo a las ${endTime!.format(context)}',
                  style: const TextStyle(fontSize: 12, color: adminUiMuted)),
              AdminSmallButtons(child: TextButton(
                onPressed: () async {
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: endTime ?? const TimeOfDay(hour: 21, minute: 0),
                  );
                  if (picked != null) setState(() => endTime = picked);
                },
                child: const Text('Elegir hora'),
              )),
              if (endTime != null)
                IconButton(
                  tooltip: 'Quitar hora',
                  onPressed: () => setState(() => endTime = null),
                  icon: const Icon(Icons.close_rounded),
                ),
            ]),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              horizontalTitleGap: 4,
              visualDensity: const VisualDensity(horizontal: -4, vertical: -4),
              controlAffinity: ListTileControlAffinity.leading,
              value: sendPush,
              onChanged: (v) => setState(() => sendPush = v ?? false),
              title: const Text('Avisar también con una notificación push'),
            ),
            const SizedBox(height: 8),
            if (loadError == null) Wrap(spacing: 10, runSpacing: 8, children: [
              FilledButton.icon(
                onPressed: busy || loading ? null : _start,
                icon: const Icon(Icons.sensors_rounded),
                label: Text(active ? 'Guardar cambios' : 'Empezar'),
              ),
              if (active)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: _live),
                  onPressed: busy ? null : _end,
                  child: const Text('Terminar reunión'),
                ),
            ]),
            ],
            const SizedBox(height: 12),
            if (loadError == null) Text(
              active
                  ? 'Han entrado $joins ${joins == 1 ? 'persona' : 'personas'} a la reunión.'
                  : 'Cada vez que alguien entra queda registrado para que veas cuántos asistieron.',
              style: const TextStyle(color: _muted, fontSize: 12),
            ),
          ],
        ),
      ],
    );
  }
}
class _StatePill extends StatelessWidget {
  final bool active;
  const _StatePill({required this.active});

  @override
  Widget build(BuildContext context) {
    final color = active ? _live : _muted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        active ? 'En vivo' : 'Apagada',
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
