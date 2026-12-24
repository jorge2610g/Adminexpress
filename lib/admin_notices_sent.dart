import 'package:flutter/material.dart';

import 'admin_comm_support_avisos.dart' show AdminCommRpc;
import 'admin_config_pages.dart' show AdminSettingsRpc;
import 'core/admin_controls.dart';
import 'admin_module_ui.dart';
import 'admin_notices_editor.dart';
import 'admin_notices_page.dart';
import 'admin_people_board.dart' show PeopleAction;
import 'admin_services_board.dart' show SvPills;
import 'admin_services_dialogs.dart' show SvNote;
import 'admin_services_model.dart';
import 'core/admin_friendly_error.dart';
import 'core/supabase_client.dart';

String _when(Object? raw) {
  final d = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
  if (d == null) return '';
  String two(int n) => '$n'.padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)} ${two(d.hour)}:${two(d.minute)}';
}

/// Avisos · Enviados: los guardados en la app y las notificaciones sueltas, con sus cifras.
class AdminNoticesSentPage extends StatefulWidget {
  final String channel;
  final String? zoneId;
  final NoticeTargets targets;
  final ValueChanged<AdminNoticeDraft> onResend;
  final AdminSettingsRpc? rpc;

  /// En solo lectura se ven los avisos y sus cifras.
  final bool canWrite;
  const AdminNoticesSentPage(
      {super.key,
      required this.channel,
      required this.zoneId,
      required this.targets,
      required this.onResend,
      this.canWrite = false,
      this.rpc});

  @override
  State<AdminNoticesSentPage> createState() => _AdminNoticesSentPageState();
}

/// Un aviso guardado (con su notificación, si la tuvo) o una notificación suelta.
typedef _Sent = ({Map<String, dynamic>? aviso, Map<String, dynamic>? push});

class _AdminNoticesSentPageState extends State<AdminNoticesSentPage> {
  List<_Sent>? rows;
  Object? error, pushError;
  String category = 'all';
  bool busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<dynamic> _rpc(String name, Map<String, dynamic> params) async =>
      widget.rpc != null ? widget.rpc!(name, params) : supabase.rpc(name, params: params);

  int request = 0;

  Future<void> _load() async {
    final zone = widget.zoneId, ticket = ++request;
    if (zone == null || zone.isEmpty) return setState(() => rows = const []);
    try {
      final avisos = noticeRows(await _rpc(AdminCommRpc.announcementList,
          {'p_channel': widget.channel, 'p_zone_id': zone, 'p_limit': 100}));
      var pushes = <Map<String, dynamic>>[];
      Object? failed;
      try {
        pushes = noticeRows(await _rpc('admin_notification_campaign_list_scoped',
            {'p_channel': widget.channel, 'p_zone_id': zone, 'p_from': null, 'p_to': null, 'p_limit': 100}));
      } catch (e) {
        failed = e;
      }
      Map<String, dynamic>? take(Object? id) {
        final i = id == null ? -1 : pushes.indexWhere((p) => (p['campaign_id'] ?? p['id']) == id);
        return i < 0 ? null : pushes.removeAt(i);
      }

      final found = <_Sent>[for (final a in avisos) (aviso: a, push: take(a['push_campaign_id']))];
      found.addAll([for (final p in pushes) (aviso: null, push: p)]);
      String date(_Sent s) => '${(s.aviso ?? s.push)!['created_at']}';
      found.sort((a, b) => date(b).compareTo(date(a)));
      if (mounted && ticket == request) {
        setState(() {
          rows = found;
          error = null;
          pushError = failed;
        });
      }
    } catch (e) {
      if (mounted && ticket == request) setState(() => error = e);
    }
  }

  Future<void> _run(Future<dynamic> Function() action, String done) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
      if (!mounted) return;
      adminNoticeToast(context, done);
      await _load();
    } catch (e) {
      if (mounted) adminNoticeToast(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _edit(Map<String, dynamic>? aviso) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => AdminAvisoDialog(
        channel: widget.channel,
        zoneId: widget.zoneId,
        zoneName: widget.targets.zoneName,
        partners: widget.targets.partners,
        aviso: aviso,
      ),
    );
    if (saved == true && mounted) await _load();
  }

  Future<void> _push(Map<String, dynamic> a) async {
    if (busy) return;
    setState(() => busy = true);
    final ok = await confirmNoticePush(
      context,
      channel: widget.channel,
      text: 'Se avisará por push a ${AdminCommRpc.audienceLabels[a['audience']] ?? 'todos'}'
          ' y al tocarla se abrirá el aviso “${a['title']}”.',
      audience: a['audience'],
      zoneId: widget.zoneId,
      partnerId: a['partner_id'],
      rpc: widget.rpc,
    );
    if (!mounted) return;
    // _run vuelve a marcarlo sin dejar hueco.
    busy = false;
    if (!ok) return setState(() {});
    await _run(
      () => _rpc(AdminCommRpc.sendPush, {
        'p_channel': widget.channel,
        'p_mode': 'with_announcement',
        'p_title': AdminCommRpc.pushTitleFrom('${a['title']}'),
        'p_body': AdminCommRpc.pushBodyFrom('${a['body']}'),
        'p_audience': a['audience'],
        'p_zone_id': widget.zoneId,
        'p_partner_id': a['partner_id'],
        'p_announcement_id': a['id'],
      }),
      'Notificación push enviada.',
    );
  }

  Future<void> _delete(Map<String, dynamic> a) async {
    final ok = await adminConfirm(
      context,
      title: 'Eliminar aviso',
      text: '“${a['title']}” dejará de aparecer a los usuarios. Para conservarlo sin mostrarlo, usa Archivar.',
      action: 'Eliminar',
      danger: true,
    );
    if (!ok) return;
    await _run(() => _rpc(AdminCommRpc.announcementDelete, {'p_channel': widget.channel, 'p_id': a['id']}), 'Aviso eliminado.');
  }

  Future<void> _status(Map<String, dynamic> a, String status) => _run(
        () => _rpc(AdminCommRpc.announcementSetStatus, {'p_channel': widget.channel, 'p_id': a['id'], 'p_status': status}),
        status == 'archived' ? 'Aviso archivado.' : 'Aviso publicado.',
      );

  List<PeopleAction> _actions(_Sent s) {
    final a = s.aviso, source = a ?? s.push!;
    // Las alertas personales son solo de lectura.
    if (!widget.canWrite || busy || a?['is_individual'] == true) return const [];
    final published = a?['status'] == 'published';
    return [
      if (a != null) PeopleAction(Icons.edit_outlined, 'Editar', () => _edit(a)),
      if (published && a!['with_push'] != true)
        PeopleAction(Icons.notifications_active_outlined, 'Enviar push', () => _push(a)),
      if ('${source['body'] ?? ''}'.isNotEmpty)
        PeopleAction(
            Icons.replay_rounded,
            'Volver a enviar',
            () => widget.onResend((
                  title: AdminCommRpc.pushTitleFrom('${source['title']}'),
                  body: '${source['body']}',
                  audience: '${source['audience'] ?? 'drivers'}',
                  partnerId: source['partner_id']?.toString(),
                ))),
      if (a != null) ...[
        published
            ? PeopleAction(Icons.inventory_2_outlined, 'Archivar', () => _status(a, 'archived'))
            : PeopleAction(Icons.publish_rounded, 'Publicar', () => _status(a, 'published')),
        PeopleAction(Icons.delete_outline_rounded, 'Eliminar', () => _delete(a), danger: true),
      ],
    ];
  }

  Widget _row(BuildContext context, _Sent s) {
    final a = s.aviso, p = s.push;
    final source = a ?? p!;
    final individual = a?['is_individual'] == true;
    final state = switch ('${a?['state'] ?? ''}') {
      'visible' => 'Visible',
      'programado' => 'Programado',
      'vencido' => 'Vencido',
      'individual' => 'Alerta personal',
      'draft' => 'Borrador',
      'archived' => 'Archivado',
      final other => other,
    };
    final first = [
      a == null ? '${p!['partner_name'] ?? p['zone_name'] ?? AdminCommRpc.audienceLabels[p['audience']] ?? 'Todos'}'
          : AdminCommRpc.audienceLabels[a['audience']] ?? 'Todos',
      if (a != null) a['zone_name'] ?? 'Todas las zonas',
      _when(source['created_at']),
    ].join(' · ');
    final lines = [
      first,
      if (a != null)
        [
          AdminCommRpc.announcementCategories[a['category']] ?? 'Aviso',
          state,
          if (individual) 'Para ${a['recipient_name'] ?? 'una cuenta'} · solo lectura',
          if (a['with_push'] == true) 'Con push',
          'Leído ${a['read_count'] ?? 0} de ${a['audience_size'] ?? 0}',
          a['expires_at'] == null ? 'No caduca' : 'Se borra ${_when(a['expires_at'])}',
        ].join(' · '),
      if (p != null)
        [
          'Destinatarios ${p['recipients_targeted'] ?? 0}',
          'Con avisos ${p['push_enabled_recipients'] ?? 0}',
          'Leídos ${p['read_users'] ?? 0}',
          if ((p['provider_invalid_attempts'] ?? 0) != 0) 'Teléfonos sin registro ${p['provider_invalid_attempts']}',
        ].join(' · '),
    ];
    final counts = p == null
        ? null
        : Text('${p['provider_accepted_users'] ?? 0} recibidos\n${p['opened_users'] ?? 0} abiertos',
            textAlign: TextAlign.right, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)));
    final actions = _actions(s);
    // En el teléfono las cifras y el menú bajan debajo del texto.
    final narrow = adminNarrow(context);
    return AdminRow(
      icon: Icons.campaign_outlined,
      title: '${source['title'] ?? 'Aviso'}',
      subtitle: lines.join('\n'),
      value: narrow ? null : counts,
      chips: [
        if (narrow && counts != null) counts,
        if (narrow && actions.isNotEmpty) AdminRowMenu(actions),
      ],
      actions: narrow ? const [] : actions,
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = rows == null
        ? null
        : [
            for (final s in rows!)
              if (category == 'all' || s.aviso?['category'] == category) s,
          ];
    bool audience(_Sent s, String key) {
      final a = (s.aviso ?? s.push)!['audience'];
      return a == key || a == 'all';
    }

    return AdminModulePage(onRefresh: _load, children: [
      if (pushError != null) SvNote('No se pudieron cargar las cifras: ${friendlyError(pushError)}', svRed, Icons.cloud_off_rounded),
      // El tipo se elige encima de la lista.
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: SvPills(
          options: const [
            ('all', 'Todas', null),
            ('aviso', 'Avisos', null),
            ('evento', 'Eventos', null),
            ('importante', 'Importantes', null),
            ('novedad', 'Novedades', null),
          ],
          value: category,
          onChanged: (v) => setState(() => category = v),
        ),
      ),
      AdminBoard<_Sent>(
        rows: list,
        error: error,
        searchHint: 'Buscar aviso',
        searchText: (s) => '${(s.aviso ?? s.push)!['title']} ${(s.aviso ?? s.push)!['body']}',
        tabs: [
          AdminBoardTab('all', 'Todos', (_) => true),
          AdminBoardTab('passengers', 'Pasajeros', (s) => audience(s, 'passengers')),
          AdminBoardTab('drivers', 'Conductores', (s) => audience(s, 'drivers')),
        ],
        trailing: [
          if (error != null) TextButton(onPressed: _load, child: const Text('Reintentar')),
          if (widget.canWrite) AdminSmallButtons(child: FilledButton.icon(
            onPressed: () => _edit(null),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Nuevo aviso'),
          )),
        ],
        empty: 'Todavía no enviaste avisos.',
        emptyIcon: Icons.campaign_outlined,
        row: _row,
      ),
    ]);
  }
}
