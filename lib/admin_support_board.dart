import 'dart:async';

import 'package:flutter/material.dart';

import 'admin_comm_support_avisos.dart' show AdminCommRpc;
import 'admin_drivers_board.dart' show driverVehicle;
import 'admin_module_ui.dart';
import 'admin_people_board.dart';
import 'admin_services_board.dart';
import 'admin_services_dialogs.dart';
import 'admin_services_model.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_money.dart';
import 'core/admin_page_visibility.dart';
import 'core/admin_ui.dart';
import 'core/admin_zone_clock.dart';
import 'core/supabase_client.dart';

// Soporte: las conversaciones, la elegida y quién escribe.

typedef SupportRpc = Future<dynamic> Function(String name, Map<String, dynamic> params);

Map<String, dynamic> _map(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Map<String, dynamic>> _list(Object? v) => [for (final e in (v is List ? v : const [])) if (e is Map) _map(e)];

String _when(Object? raw) {
  final at = serviceDate(raw);
  return at == null ? '' : serviceClock(at);
}

class AdminSupportBoard extends StatefulWidget {
  final String channel;
  final String? zoneId;

  /// Abre la ficha de quien escribe; `null` si la cuenta no puede.
  final Future<void> Function(String userId, bool driver)? onOpenPerson;
  /// Responder, cerrar y reabrir; sin permiso solo se lee.
  final bool canWrite;
  final bool canSeeTrips;
  final bool superAdmin;
  final SupportRpc? rpc;
  const AdminSupportBoard({
    super.key,
    required this.channel,
    required this.zoneId,
    this.onOpenPerson,
    required this.canWrite,
    this.canSeeTrips = true,
    this.superAdmin = false,
    this.rpc,
  });

  @override
  State<AdminSupportBoard> createState() => _AdminSupportBoardState();
}

class _AdminSupportBoardState extends State<AdminSupportBoard> {
  final reply = TextEditingController();
  String status = 'open', role = 'all';
  String? selected;
  Map<String, dynamic>? data, chat, person;
  Object? error, chatError;
  String? chatFor, personFor;
  bool busy = false, wide = false;
  Timer? timer;

  SupportRpc get rpc => widget.rpc ?? (name, params) async => supabase.rpc(name, params: params);

  @override
  void initState() {
    super.initState();
    _load();
    timer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (adminPageIsVisible()) _load();
    });
  }

  @override
  void didUpdateWidget(AdminSupportBoard old) {
    super.didUpdateWidget(old);
    if (old.channel != widget.channel || old.zoneId != widget.zoneId) {
      data = chat = person = null;
      selected = chatFor = personFor = null;
    }
    _load();
  }

  @override
  void dispose() {
    timer?.cancel();
    reply.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> get tickets =>
      [for (final t in _list(data?['tickets'])) if (role == 'all' || t['role'] == role) t];

  /// En computadora se abre sola la primera; en el teléfono, la que se toca.
  Map<String, dynamic>? get current {
    final list = tickets;
    for (final t in list) {
      if ('${t['ticket_id']}' == selected) return t;
    }
    return wide && list.isNotEmpty ? list.first : null;
  }

  Future<void> _load() async {
    final zone = widget.zoneId, channel = widget.channel, asked = status;
    // Una respuesta de otra ciudad, entorno o pestaña se descarta.
    bool stale() => !mounted || zone != widget.zoneId || channel != widget.channel || asked != status;
    if (zone == null || zone.isEmpty) return;
    try {
      final value = _map(await rpc(AdminCommRpc.tickets, {'p_channel': widget.channel, 'p_zone_id': zone, 'p_status': asked}));
      if (stale()) return;
      setState(() { data = value; error = null; });
      final t = current;
      if (t != null) await _open(t, reload: true);
    } catch (e) {
      if (!stale()) setState(() => error = e);
    }
  }

  /// Mensajes y datos de la persona de una conversación.
  Future<void> _open(Map<String, dynamic> t, {bool reload = false}) async {
    final id = '${t['ticket_id']}', user = '${t['user_id']}';
    if (chatFor != id) {
      setState(() { chat = null; chatError = null; });
    } else if (!reload) {
      return;
    }
    chatFor = id;
    final zone = widget.zoneId, channel = widget.channel;
    bool stale() => !mounted || chatFor != id || zone != widget.zoneId || channel != widget.channel;
    if (personFor != user) _loadPerson(user, t['role'] == 'driver');
    try {
      final value = _map(await rpc(AdminCommRpc.ticketMessages, {'p_channel': widget.channel, 'p_ticket_id': id}));
      if (!stale()) setState(() { chat = value; chatError = null; });
    } catch (e) {
      if (!stale()) setState(() => chatError = e);
    }
  }

  Future<void> _loadPerson(String user, bool driver) async {
    personFor = user;
    person = null;
    final zone = widget.zoneId, channel = widget.channel;
    Future<Map<String, dynamic>> read(String name, Map<String, dynamic> params) async {
      try {
        return _map(await rpc(name, params));
      } catch (_) {
        return {};
      }
    }

    final found = driver
        ? {'summary': await read('admin_driver_summary_v1', {'p_driver_id': user, 'p_channel': widget.channel})}
        : {
            'summary': await read('admin_customer_summary_v1', {'p_user_id': user, 'p_channel': widget.channel}),
            'detail': await read('admin_user_detail_v2', {'p_user_id': user, 'p_channel': widget.channel}),
          };
    if (mounted && personFor == user && zone == widget.zoneId && channel == widget.channel) setState(() => person = found);
  }

  void _select(Map<String, dynamic>? t) {
    setState(() { selected = t?['ticket_id']?.toString(); reply.clear(); });
    if (t != null) _open(t);
  }

  void _filter(VoidCallback change) {
    setState(() { change(); selected = null; reply.clear(); });
  }

  Future<void> _act(String name, Map<String, dynamic> params, {String done = '', VoidCallback? then}) async {
    if (busy) return;
    setState(() => busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await rpc(name, params);
      if (!mounted) return;
      then?.call();
      if (done.isNotEmpty) messenger.showSnackBar(SnackBar(content: Text(done)));
      await _load();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _send(String id) async {
    final text = reply.text.trim();
    if (text.isEmpty) return;
    await _act(AdminCommRpc.ticketReply, {'p_channel': widget.channel, 'p_ticket_id': id, 'p_body': text}, then: reply.clear);
  }

  Future<void> _close(String id, String name) async {
    var note = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AdminWindow(
        title: 'Cerrar conversación',
        width: 420,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('La conversación con $name quedará guardada como cerrada. Si vuelve a escribir, se abre una conversación nueva.'),
          const SizedBox(height: 16),
          TextField(
              maxLength: 500,
              onChanged: (v) => note = v,
              decoration: const InputDecoration(labelText: 'Nota interna (opcional)', counterText: '')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Cerrar conversación')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _act(AdminCommRpc.ticketClose, {'p_channel': widget.channel, 'p_ticket_id': id, 'p_note': note.trim().isEmpty ? null : note.trim()},
        done: 'Conversación cerrada.', then: () => selected = null);
  }

  Future<void> _reopen(String id) => _act(AdminCommRpc.ticketReopen, {'p_channel': widget.channel, 'p_ticket_id': id},
      done: 'Conversación reabierta.', then: () { status = 'open'; selected = id; });

  static String _name(Map t) => svText(t['full_name']).isEmpty ? 'Sin nombre' : svText(t['full_name']);
  static String _kind(Map t) => t['role'] == 'driver' ? 'Conductor' : 'Cliente';

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        wide = box.maxWidth >= 700;
        final t = current;
        if (t != null && chatFor != '${t['ticket_id']}') {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _open(t);
          });
        }
        final height = (MediaQuery.sizeOf(context).height - 250).clamp(360.0, 760.0);
        final Widget body;
        if (!wide) {
          body = t == null ? _listCard() : _chatCard(t, height, back: true);
        } else if (box.maxWidth >= 920) {
          body = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 270, child: _listCard()),
            const SizedBox(width: 14),
            Expanded(child: _chatCard(t, height)),
            if (t != null) ...[const SizedBox(width: 14), SizedBox(width: 200, child: _personCard(t))],
          ]);
        } else {
          body = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 260, child: _listCard()),
            const SizedBox(width: 14),
            Expanded(child: Column(children: [_chatCard(t, height), if (t != null) _personCard(t)])),
          ]);
        }
        return AdminModulePage(
          summary: 'Clientes y conductores que escribieron desde la app',
          onRefresh: _load,
          children: [body],
        );
      });

  Widget _listCard() {
    final list = tickets, now = current;
    return AdminCard(children: [
      CountTabs(
        tabs: [
          ('open', 'Abiertas', (data?['open_count'] as num?)?.toInt()),
          ('closed', 'Cerradas', (data?['closed_count'] as num?)?.toInt()),
        ],
        value: status,
        onChanged: (v) {
          _filter(() { status = v; data = null; });
          _load();
        },
      ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: SvPills(
          options: const [('all', 'Todos', null), ('passenger', 'Clientes', null), ('driver', 'Conductores', null)],
          value: role,
          onChanged: (v) => _filter(() => role = v),
        ),
      ),
      if (error != null) SvNote(friendlyError(error), svRed, Icons.cloud_off_rounded),
      if (error != null && data == null)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: OutlinedButton.icon(
            onPressed: () {
              setState(() => error = null);
              _load();
            },
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Reintentar'),
          ),
        ),
      if (data == null && error == null)
        const PeopleSkeleton()
      else if (list.isEmpty && error == null)
        PeopleEmpty(status == 'open' ? 'No hay conversaciones abiertas.' : 'No hay conversaciones cerradas.', icon: Icons.support_agent_rounded),
      for (final (i, t) in list.indexed) ...[
        if (i > 0) const Divider(height: 1, color: adminUiLine),
        _tile(t, wide && t['ticket_id'] == now?['ticket_id']),
      ],
    ]);
  }

  Widget _tile(Map<String, dynamic> t, bool on) {
    final unread = (t['unread_count'] as num?)?.toInt() ?? 0;
    return Material(
      color: on ? const Color(0xFFEAF2FF) : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _select(t),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Row(children: [
            PersonAvatar(_name(t)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_name(t), maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: svInk)),
                Text(svText(t['last_message']), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: svGray)),
              ]),
            ),
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(_when(t['last_message_at']), style: const TextStyle(fontSize: 11.5, color: svGray)),
              if (unread > 0)
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(color: svBlue, borderRadius: BorderRadius.circular(999)),
                  child: Text('$unread', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
                ),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _chatCard(Map<String, dynamic>? t, double height, {bool back = false}) {
    if (t == null) {
      return const AdminCard(children: [Text('Elige una conversación.', style: TextStyle(color: svGray))]);
    }
    final id = '${t['ticket_id']}', closed = t['status'] == 'closed';
    final mine = chatFor == id ? chat : null, info = _map(mine?['ticket']);
    final messages = _list(mine?['messages']).reversed.toList();
    return AdminCard(children: [
      Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            if (back) IconButton(tooltip: 'Volver', onPressed: () => _select(null), icon: const Icon(Icons.arrow_back_rounded)),
            PersonAvatar(_name(t)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_name(t), maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: svInk)),
                Text('${_kind(t)} · abierta ${_when(t['opened_at'])}', maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: svGray)),
              ]),
            ),
            if (!wide && widget.onOpenPerson != null)
              IconButton(
                tooltip: 'Abrir ficha',
                onPressed: () => widget.onOpenPerson!('${t['user_id']}', t['role'] == 'driver'),
                icon: const Icon(Icons.open_in_new_rounded, size: 20),
              ),
            if (widget.canWrite)
              closed
                  ? OutlinedButton.icon(onPressed: busy ? null : () => _reopen(id), icon: const Icon(Icons.lock_open_rounded, size: 18), label: const Text('Reabrir'))
                  : OutlinedButton.icon(
                      onPressed: busy ? null : () => _close(id, _name(t)),
                      icon: const Icon(Icons.check_circle_outline, size: 18),
                      label: const Text('Cerrar')),
          ]),
          const Divider(height: 20),
          ..._related(t),
          if (closed)
            SvNote(
                'Cerrada ${_when(info['closed_at'] ?? t['closed_at'])}'
                '${svText(info['closed_by_name']).isEmpty ? '' : ' por ${info['closed_by_name']}'}'
                '${svText(info['close_note']).isEmpty ? '' : '\nNota: ${info['close_note']}'}',
                svGray, Icons.inventory_2_outlined),
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: 190, maxHeight: height - 160),
            child: chatError != null
                ? Center(child: Text(friendlyError(chatError)))
                : mine == null
                    ? const Center(child: CircularProgressIndicator())
                    : messages.isEmpty
                        ? const Center(child: Text('Sin mensajes.', style: TextStyle(color: svGray)))
                        // Empieza arriba y, si no caben, se ve el último.
                        : SingleChildScrollView(
                            reverse: true,
                            child: LayoutBuilder(
                              builder: (_, c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                for (final m in messages.reversed) _bubble(m, c.maxWidth * .78),
                              ]),
                            ),
                          ),
          ),
          if (!closed && widget.canWrite) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final text in const ['Lo estamos revisando.', 'Ya hablé con el repartidor.', 'Tu dinero vuelve en unos días.'])
                AdminPillChoice(
                  label: text,
                  selected: false,
                  onSelected: (_) => reply.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length)),
                ),
            ]),
          ],
          if (!closed && widget.canWrite)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: reply,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 2000,
                    decoration: const InputDecoration(labelText: 'Responder', counterText: ''),
                    onSubmitted: (_) => _send(id),
                  ),
                ),
                const SizedBox(width: 8),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: reply,
                  builder: (_, value, __) => FilledButton.icon(
                    onPressed: busy || value.text.trim().isEmpty ? null : () => _send(id),
                    icon: const Icon(Icons.send_rounded, size: 17),
                    label: const Text('Enviar'),
                  ),
                ),
              ]),
            ),
      ]),
    ]);
  }

  Widget _bubble(Map<String, dynamic> m, double maxWidth) {
    final mine = m['sender_role'] == 'admin';
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: maxWidth),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(color: mine ? const Color(0xFFDBE8FF) : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(14), topRight: const Radius.circular(14),
                bottomLeft: Radius.circular(mine ? 14 : 4), bottomRight: Radius.circular(mine ? 4 : 14))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(svText(m['body']), style: const TextStyle(fontSize: 13.5)),
          Text(_when(m['created_at']), style: const TextStyle(fontSize: 11, color: svGray)),
        ]),
      ),
    );
  }

  /// Lo que esa persona tiene en curso, o lo último de las últimas 24 horas.
  List<Widget> _related(Map<String, dynamic> t) {
    if (personFor != '${t['user_id']}') return const [];
    final rows = _list(_map(person?['summary'])['services']);
    final since = zoneNow().subtract(const Duration(hours: 24));
    final row = rows.where((r) => r['state'] == 'curso').firstOrNull ??
        rows.where((r) => serviceDate(r['created_at'])?.isAfter(since) == true).firstOrNull;
    if (row == null) return const [];
    final kind = serviceKindOf(row);
    return [
      Material(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: !widget.canSeeTrips ? null : () => showServiceDialog(context,
              channel: widget.channel, id: svText(row['id']), superAdmin: widget.superAdmin, onChanged: _load),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(children: [
              ServiceIcon(kind),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${row['ref'] == null ? '' : '#${row['ref']} · '}${serviceFrom(row)} → ${serviceTo(row)}', maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: svInk)),
                  Text('${serviceState(row).$1} · ${serviceMoney(row)}', maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: svGray)),
                ]),
              ),
              if (widget.canSeeTrips) const Icon(Icons.chevron_right_rounded, size: 20, color: svGray),
            ]),
          ),
        ),
      ),
      const SizedBox(height: 8),
    ];
  }

  Widget _personCard(Map<String, dynamic> t) {
    final driver = t['role'] == 'driver', loaded = personFor == '${t['user_id']}' ? person : null;
    final summary = _map(loaded?['summary']), detail = _map(loaded?['detail']), row = _map(summary['row']);
    final ratings = _map(detail['rating_summary']);
    final rating = num.tryParse(svText(driver ? row['rating'] : ratings['average']));
    final rated = driver ? row['completed_trips'] != 0 : (num.tryParse(svText(ratings['count'])) ?? 0) != 0;
    final since = serviceDate(_map(detail['user'])['created_at']);
    final done = _map(summary['by_service']).values.fold<num>(0, (a, b) => a + (num.tryParse('$b') ?? 0));
    String two(int v) => v.toString().padLeft(2, '0');
    final money = summary['money'] == true ? adminMoney(driver ? row['balance'] : summary['balance'], svText(summary['currency_code'])) : null;
    return AdminCard(title: 'Quién es', children: [
      if (loaded == null)
        const Center(child: CircularProgressIndicator())
      else
        AdminInfoGrid([
          if (driver) ('Vehículo', row.isEmpty ? '' : driverVehicle(row)) else ('Pedidos', summary.isEmpty ? '' : '$done'),
          ('Nota', rating == null || !rated ? '' : rating.toStringAsFixed(1).replaceAll('.', ',')),
          if (money != null) ('Saldo', money),
          if (driver)
            ('Avisos', row.isEmpty ? '' : row['push_active'] == true ? 'Activos' : 'No le llegan')
          else
            ('Desde', since == null ? '' : '${two(since.day)}/${two(since.month)}/${since.year}'),
          ('Teléfono', svText(t['phone'])),
        ]),
      if (widget.onOpenPerson != null) ...[
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => widget.onOpenPerson!('${t['user_id']}', driver),
          icon: const Icon(Icons.open_in_new_rounded, size: 18),
          label: const Text('Abrir ficha'),
        ),
      ],
    ]);
  }
}
