import 'package:flutter/material.dart';

import 'admin_config_pages.dart' show AdminSettingsRpc;
import 'admin_live_meeting.dart';
import 'admin_module_ui.dart';
import 'admin_notices_send.dart';
import 'admin_notices_sent.dart';
import 'admin_notification_schedules.dart';
import 'admin_rules.dart';
import 'core/supabase_client.dart';

/// Lo que se vuelve a enviar: llega escrito a «Enviar».
typedef AdminNoticeDraft = ({String title, String body, String audience, String? partnerId});

/// Ciudad y organizaciones a las que se puede escribir.
typedef NoticeTargets = ({String? zoneName, List<Map<String, dynamic>> partners});

List<Map<String, dynamic>> noticeRows(Object? value) =>
    value is List ? [for (final e in value.whereType<Map>()) Map<String, dynamic>.from(e)] : const [];

Future<NoticeTargets> loadNoticeTargets(
    {required String? countryCode, required String? zoneId, required bool operatorOnly, AdminSettingsRpc? rpc}) async {
  Future<dynamic> call(String name, Map<String, dynamic> params) async =>
      rpc != null ? rpc(name, params) : supabase.rpc(name, params: params);
  try {
    final zones = await call('admin_zone_list_for_country', {'p_country_code': countryCode});
    String? name;
    for (final z in noticeRows(zones)) {
      if ('${z['id']}' == zoneId) name = z['name']?.toString();
    }
    // Los operadores no consultan socios: su zona es fija.
    final partners = operatorOnly ? const <Map<String, dynamic>>[] : noticeRows(await call('admin_partner_list', {'p_zone_id': zoneId}));
    return (zoneName: name, partners: partners);
  } catch (_) {
    // Sin estos datos se sigue enviando solo a la ciudad elegida, nunca a todas.
    return (zoneName: null, partners: const <Map<String, dynamic>>[]);
  }
}

class _WithTargets extends StatefulWidget {
  final Future<NoticeTargets> Function() load;
  final Widget Function(NoticeTargets targets) builder;
  const _WithTargets({super.key, required this.load, required this.builder});

  @override
  State<_WithTargets> createState() => _WithTargetsState();
}

class _WithTargetsState extends State<_WithTargets> {
  late final Future<NoticeTargets> future = widget.load();

  @override
  Widget build(BuildContext context) => FutureBuilder<NoticeTargets>(
        future: future,
        builder: (context, s) =>
            s.hasData ? widget.builder(s.data!) : const Center(child: CircularProgressIndicator()),
      );
}

/// Pestañas de «Avisos»: Enviar, Enviados, Programados y Reunión en vivo.
AdminModuleTabs adminNoticeTabs({
  required String channel,
  required String? countryCode,
  required String? zoneId,
  required bool operatorOnly,
  required bool canSend,
  required AdminNoticeDraft? draft,
  required ValueChanged<AdminNoticeDraft> onResend,
  required int selected,
  required ValueChanged<int> onSelected,
}) {
  Widget targets(Widget Function(NoticeTargets t) builder) => _WithTargets(
        key: ValueKey('$channel-$zoneId'),
        load: () => loadNoticeTargets(countryCode: countryCode, zoneId: zoneId, operatorOnly: operatorOnly),
        builder: builder,
      );

  return AdminModuleTabs(atTop: true, selected: selected, onSelected: onSelected, tabs: [
    // Sin permiso para enviar no hay formulario: solo las listas.
    if (canSend)
      AdminModuleTab(
          'Enviar',
          Icons.send_rounded,
          (_) => targets((t) => AdminNoticeSendPage(
                key: ValueKey(draft),
                channel: channel,
                countryCode: countryCode,
                zoneId: zoneId,
                targets: t,
                draft: draft,
              ))),
    AdminModuleTab(
        'Enviados',
        Icons.campaign_outlined,
        (_) => targets((t) => AdminNoticesSentPage(channel: channel, zoneId: zoneId, targets: t, canWrite: canSend, onResend: onResend))),
    AdminModuleTab(
        'Programados',
        Icons.schedule_rounded,
        (_) => targets((t) => AdminModulePage(children: [
              AdminNotificationSchedulesSection(
                channel: channel,
                zoneId: zoneId,
                zoneName: t.zoneName,
                countryCode: countryCode,
                partners: t.partners,
                operatorOnly: operatorOnly,
                canEdit: canSend,
              ),
            ]))),
    AdminModuleTab(
        'Reunión en vivo',
        Icons.sensors_rounded,
        (_) => targets((t) => AdminLiveMeetingTab(
            channel: channel, zoneId: zoneId, zoneName: t.zoneName, operatorOnly: operatorOnly, canEdit: canSend))),
  ]);
}
