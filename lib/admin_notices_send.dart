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
import 'core/supabase_client.dart';

/// Avisos · Enviar: notificación al teléfono y, si se quiere, guardada en la app.
class AdminNoticeSendPage extends StatefulWidget {
  final String channel;
  final String? countryCode;
  final String? zoneId;
  final NoticeTargets targets;
  final bool canSchedule;
  final bool canWrite;
  final AdminNoticeDraft? draft;
  final AdminSettingsRpc? rpc;
  const AdminNoticeSendPage(
      {super.key,
      required this.channel,
      required this.countryCode,
      required this.zoneId,
      required this.targets,
      required this.canSchedule,
      this.canWrite = false,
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
    if (keep) return _publish();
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
    setState(() => sending = true);
    try {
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
          'Notificación push enviada a ${result is Map ? result['recipients'] ?? 0 : 0} destinatarios.');
    } catch (e) {
      if (mounted) adminNoticeToast(context, e);
    } finally {
      if (mounted) setState(() => sending = false);
    }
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
      if (!widget.canWrite)
        const Padding(
          padding: EdgeInsets.only(bottom: 10),
          child: Text('Solo lectura: no puedes enviar avisos.', style: TextStyle(fontSize: 12.5, color: adminUiMuted)),
        ),
      const Text('A quién', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: adminUiMuted)),
      const SizedBox(height: 6),
      SvPills(
        options: const [('drivers', 'Conductores', null), ('passengers', 'Pasajeros', null), ('all', 'Todos', null)],
        value: audience,
        onChanged: (v) => _choose(() => audience = v),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: title,
        maxLength: 90,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(labelText: 'Título', hintText: 'Ej.: Hoy hay premio'),
      ),
      TextField(
        controller: body,
        maxLength: 1000,
        minLines: 3,
        maxLines: 8,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(labelText: 'Mensaje', alignLabelWithHint: true),
      ),
      if (audience == 'drivers' && _partners.isNotEmpty) ...[
        const SizedBox(height: 4),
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
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Guardarlo en la app'),
        subtitle: const Text('Lo pueden abrir después en «Avisos».'),
        value: keep,
        onChanged: (v) => setState(() => keep = v),
      ),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        FilledButton.icon(
          onPressed: ready && !sending && widget.canWrite ? _send : null,
          icon: const Icon(Icons.send_rounded, size: 18),
          label: const Text('Enviar ahora'),
        ),
        if (widget.canSchedule)
          OutlinedButton.icon(
            onPressed: _schedule,
            icon: const Icon(Icons.schedule_rounded, size: 18),
            label: const Text('Programar'),
          ),
      ]),
    ]);
    final preview = AdminCard(title: 'Así se verá', children: [
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF0B1220), Color(0xFF1E3A8A)], begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const AdminIconTile(icon: Icons.bolt_rounded, color: Colors.white, background: adminUiBlue, size: 32),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title.text.trim().isEmpty ? 'Título' : title.text.trim(),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: adminUiInk)),
                Text(body.text.trim().isEmpty ? 'Aquí va tu mensaje.' : body.text.trim(),
                    maxLines: 4, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: adminUiInk)),
              ]),
            ),
          ]),
        ),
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
