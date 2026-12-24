import 'package:flutter/material.dart';

import 'admin_comm_support_avisos.dart' show AdminCommRpc;
import 'admin_config_pages.dart' show AdminSettingsRpc;
import 'admin_module_ui.dart';
import 'admin_notices_editor.dart';
import 'admin_notices_page.dart';
import 'admin_notification_schedules.dart' show AdminNotificationScheduleRpc, showNoticeScheduleDialog;
import 'admin_services_board.dart' show SvPills;
import 'core/admin_dropdown_field.dart';
import 'core/admin_ui.dart';
import 'core/admin_zone_clock.dart';
import 'core/supabase_client.dart';
import 'core/admin_controls.dart';

/// Avisos · Enviar: notificación al teléfono y, si se quiere, guardada en la app.
class AdminNoticeSendPage extends StatefulWidget {
  final String channel;
  final String? countryCode;
  final String? zoneId;
  final NoticeTargets targets;
  final AdminNoticeDraft? draft;
  final AdminSettingsRpc? rpc;
  const AdminNoticeSendPage(
      {super.key,
      required this.channel,
      required this.countryCode,
      required this.zoneId,
      required this.targets,
      this.draft,
      this.rpc});

  @override
  State<AdminNoticeSendPage> createState() => _AdminNoticeSendPageState();
}

class _AdminNoticeSendPageState extends State<AdminNoticeSendPage> {
  late final title = TextEditingController(text: widget.draft?.title ?? '');
  late final body = TextEditingController(text: widget.draft?.body ?? '');
  late String audience = widget.draft?.audience ?? 'drivers';
  late String? partnerId = widget.draft?.partnerId;
  bool keep = false;
  bool sending = false;
  late Future<Map<String, dynamic>> estimate = _estimate();

  @override
  void dispose() {
    title.dispose();
    body.dispose();
    super.dispose();
  }

  Future<dynamic> _rpc(String name, Map<String, dynamic> params) async =>
      widget.rpc != null ? widget.rpc!(name, params) : supabase.rpc(name, params: params);

  List<Map<String, dynamic>> get _partners => [
        for (final p in widget.targets.partners)
          if (widget.zoneId == null || p['zone_id']?.toString() == widget.zoneId) p,
      ];

  String? get _partner =>
      audience == 'drivers' && _partners.any((p) => '${p['id']}' == partnerId) ? partnerId : null;

  Future<Map<String, dynamic>> _estimate() async {
    final value = await _rpc(AdminNotificationScheduleRpc.estimate,
        {'p_channel': widget.channel, 'p_audience': audience, 'p_zone_id': widget.zoneId, 'p_partner_id': _partner});
    return value is Map ? Map<String, dynamic>.from(value) : const {};
  }

  void _choose(VoidCallback change) => setState(() {
        change();
        estimate = _estimate();
      });

  String get _people => switch (audience) { 'drivers' => 'conductores', 'passengers' => 'pasajeros', _ => 'personas' };

  Future<void> _send() async {
    final t = title.text.trim(), b = body.text.trim();
    if (t.isEmpty || b.isEmpty || sending) return;
    // Se marca antes de contar y confirmar: un segundo toque no abre otro envío.
    setState(() => sending = true);
    try {
      keep ? await _publish() : await _confirmAndSend(t, b);
    } catch (e) {
      if (mounted) adminNoticeToast(context, e);
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> _confirmAndSend(String t, String b) async {
    final audienceLabel = switch (audience) {
      'drivers' => 'conductores',
      'passengers' => 'pasajeros',
      _ => 'todos los usuarios',
    };
    final partner = _partners.where((p) => '${p['id']}' == _partner).firstOrNull;
    final place = partner != null ? partner['name'] ?? 'la organización' : widget.targets.zoneName;
    final target = place == null ? audienceLabel : '$audienceLabel de $place';
    final ok = await confirmNoticePush(context,
        channel: widget.channel,
        text: 'Se enviará “$t” a $target.',
        audience: audience,
        zoneId: widget.zoneId,
        partnerId: _partner,
        rpc: widget.rpc);
    if (!ok || !mounted) return;
    final result = await _rpc(AdminCommRpc.sendPush, {
      'p_channel': widget.channel,
      'p_mode': 'push_only',
      'p_title': t,
      'p_body': b,
      'p_audience': audience,
      'p_zone_id': widget.zoneId,
      'p_partner_id': _partner,
    });
    if (!mounted) return;
    title.clear();
    body.clear();
    adminNoticeToast(context,
        'Notificación push enviada a ${result is Map ? result['recipients'] ?? '—' : '—'} destinatarios.');
  }

  /// Guardado en la app: se completa categoría, imagen, botones y cuánto dura.
  Future<void> _publish() async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => AdminAvisoDialog(
        channel: widget.channel,
        zoneId: widget.zoneId,
        zoneName: widget.targets.zoneName,
        partners: widget.targets.partners,
        aviso: null,
        draft: {'title': title.text.trim(), 'body': body.text.trim(), 'audience': audience, 'partner_id': _partner},
      ),
    );
    if (saved == true && mounted) {
      title.clear();
      body.clear();
      setState(() {});
      adminNoticeToast(context, 'Aviso publicado.');
    }
  }

  Future<void> _schedule() async {
    final zoneId = widget.zoneId;
    if (zoneId == null || zoneId.isEmpty) return;
    final saved = await showNoticeScheduleDialog(
      context,
      channel: widget.channel,
      zoneId: zoneId,
      zoneName: widget.targets.zoneName,
      countryCode: widget.countryCode,
      partners: _partners,
      prefill: {'title': title.text.trim(), 'body': body.text.trim(), 'audience': audience, 'partner_id': _partner},
    );
    if (saved && mounted) adminNoticeToast(context, 'Programación creada.');
  }

  @override
  Widget build(BuildContext context) {
    final ready = title.text.trim().isNotEmpty && body.text.trim().isNotEmpty;
    final form = AdminCard(title: 'Nuevo aviso', children: [
      const Text('A quién', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: adminUiInk)),
      const SizedBox(height: 6),
      SvPills(
        options: const [('drivers', 'Conductores', null), ('passengers', 'Pasajeros', null), ('all', 'Todos', null)],
        value: audience,
        onChanged: (v) => _choose(() => audience = v),
      ),
      const SizedBox(height: 14),
      TextField(
        controller: title,
        maxLength: 90,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(labelText: 'Título', hintText: 'Ej.: Hoy hay premio', counterText: ''),
      ),
      const SizedBox(height: 14),
      TextField(
        controller: body,
        maxLength: 1000,
        minLines: 3,
        maxLines: 8,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(labelText: 'Mensaje', alignLabelWithHint: true, counterText: ''),
      ),
      if (audience == 'drivers' && _partners.isNotEmpty) ...[
        const SizedBox(height: 14),
        AdminDropdownField<String?>(
          initialValue: _partner,
          decoration: const InputDecoration(labelText: 'Solo de una organización (opcional)'),
          items: [
            const DropdownMenuItem<String?>(value: null, child: Text('Todas')),
            for (final p in _partners)
              DropdownMenuItem<String?>(value: '${p['id']}', child: Text('${p['name'] ?? 'Organización'}')),
          ],
          onChanged: (v) => _choose(() => partnerId = v),
        ),
      ],
      AdminSwitchTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Guardarlo en la app'),
        subtitle: const Text('Lo pueden abrir después en «Avisos».'),
        value: keep,
        onChanged: (v) => setState(() => keep = v),
      ),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        FilledButton.icon(
          onPressed: ready && !sending ? _send : null,
          icon: const Icon(Icons.send_rounded, size: 18),
          label: const Text('Enviar ahora'),
        ),
        OutlinedButton.icon(
            onPressed: _schedule,
            icon: const Icon(Icons.schedule_rounded, size: 18),
            label: const Text('Programar'),
          ),
      ]),
    ]);
    final now = zoneNow();
    final preview = AdminCard(children: [
      const Text('Así se verá', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: adminUiInk)),
      const SizedBox(height: 8),
      // Como la pantalla de bloqueo del teléfono.
      Container(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 46),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
              colors: [Color(0xFF1E3A8A), Color(0xFF0F172A)], begin: Alignment(-.35, -1), end: Alignment(.35, 1)),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white)),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                      colors: [Color(0xFF2563EB), Color(0xFF22D3EE)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(Icons.bolt_rounded, size: 18, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title.text.trim().isEmpty ? 'Título' : title.text.trim(),
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: adminUiInk)),
                  Text(body.text.trim().isEmpty ? 'Aquí va tu mensaje.' : body.text.trim(),
                      maxLines: 4, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: adminUiInk)),
                ]),
              ),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      FutureBuilder<Map<String, dynamic>>(
        future: estimate,
        builder: (context, s) {
          final e = s.data;
          final where = widget.targets.zoneName == null ? '' : ' de ${widget.targets.zoneName}';
          if (s.hasError) {
            return Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
              const Text('No se pudo estimar el alcance.', style: TextStyle(fontSize: 12.5, color: adminUiMuted)),
              TextButton(onPressed: () => _choose(() {}), child: const Text('Reintentar')),
            ]);
          }
          return Text(
            s.connectionState != ConnectionState.done
                ? 'Contando destinatarios…'
                : e == null
                    ? 'Sin datos del alcance.'
                    : 'Lo reciben ${e['push_enabled'] ?? '—'} de ${e['recipients'] ?? '—'} $_people$where. '
                        'Los demás tienen los avisos apagados.\nAndroid ${e['native_enabled'] ?? '—'} · Web ${e['web_enabled'] ?? '—'}',
            style: const TextStyle(fontSize: 12.5, color: adminUiMuted, height: 1.4),
          );
        },
      ),
    ]);
    return AdminModulePage(children: [
      LayoutBuilder(
        builder: (_, box) => box.maxWidth < 800
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [form, preview])
            : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: form),
                const SizedBox(width: 14),
                Expanded(child: preview),
              ]),
      ),
    ]);
  }
}
