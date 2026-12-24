import 'package:flutter/material.dart';

import 'core/admin_friendly_error.dart';
import 'core/supabase_client.dart';

/// Soporte con conversaciones (abiertas / cerradas) y Avisos de la empresa.
///
/// Las RPC viven en `20261124150000_support_tickets_and_announcements.sql`.
/// Un aviso es un mensaje editorial que el usuario puede reabrir desde su menú
/// «Avisos»; la notificación push es solo el timbre que apunta a él.
const Color _blue = Color(0xFF2563EB);
const Color _muted = Color(0xFF64748B);
const Color _line = Color(0xFFE7ECF3);

class AdminCommRpc {
  static const tickets = 'admin_support_tickets_v1';
  static const ticketMessages = 'admin_support_ticket_messages_v1';
  static const ticketReply = 'admin_support_ticket_reply_v1';
  static const ticketClose = 'admin_support_ticket_close_v1';
  static const ticketReopen = 'admin_support_ticket_reopen_v1';
  static const announcementSave = 'admin_announcement_save_v1';
  static const announcementList = 'admin_announcement_list_v1';
  static const announcementSetStatus = 'admin_announcement_set_status_v1';
  static const announcementDelete = 'admin_announcement_delete_v1';
  static const sendPush = 'admin_send_push_v1';

  static const announcementCategories = <String, String>{
    'aviso': 'Aviso',
    'evento': 'Evento',
    'importante': 'Importante',
    'novedad': 'Novedad',
  };

  static const audienceLabels = <String, String>{
    'drivers': 'Conductores',
    'passengers': 'Pasajeros',
    'all': 'Todos',
  };

  /// Texto corto de la push a partir del cuerpo del aviso.
  static String pushBodyFrom(String body) {
    final flat = body.replaceAll(RegExp(r'\s+'), ' ').trim();
    return flat.length <= 140 ? flat : '${flat.substring(0, 137)}...';
  }

  static String pushTitleFrom(String title) =>
      title.length <= 90 ? title : title.substring(0, 90);
}

List<Map<String, dynamic>> _rows(Object? value) {
  if (value is List) {
    return value
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }
  return const [];
}

Map<String, dynamic> _row(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

String _fmt(Object? raw) {
  final date = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
  if (date == null) return '';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(date.day)}/${two(date.month)}/${date.year} '
      '${two(date.hour)}:${two(date.minute)}';
}

void _toast(BuildContext context, Object message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message is String ? message : friendlyError(message)),
    ),
  );
}

// ───────────────────────────── SOPORTE ─────────────────────────────

class AdminSupportTicketsTab extends StatefulWidget {
  final String channel;
  final String? zoneId;

  const AdminSupportTicketsTab({
    super.key,
    required this.channel,
    required this.zoneId,
  });

  @override
  State<AdminSupportTicketsTab> createState() => _AdminSupportTicketsTabState();
}

class _AdminSupportTicketsTabState extends State<AdminSupportTicketsTab> {
  int revision = 0;
  String status = 'open';
  String roleFilter = 'all';
  String? selectedTicketId;
  bool busy = false;
  final reply = TextEditingController();

  @override
  void dispose() {
    reply.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _load() async {
    final zone = widget.zoneId;
    if (zone == null || zone.isEmpty) return const {};
    final value = await supabase.rpc(
      AdminCommRpc.tickets,
      params: {
        'p_channel': widget.channel,
        'p_zone_id': zone,
        'p_status': status,
      },
    );
    return _row(value);
  }

  Future<Map<String, dynamic>> _conversation(String ticketId) async {
    final value = await supabase.rpc(
      AdminCommRpc.ticketMessages,
      params: {'p_channel': widget.channel, 'p_ticket_id': ticketId},
    );
    return _row(value);
  }

  Future<void> _send(String ticketId) async {
    final text = reply.text.trim();
    if (text.isEmpty || busy) return;
    setState(() => busy = true);
    try {
      await supabase.rpc(
        AdminCommRpc.ticketReply,
        params: {
          'p_channel': widget.channel,
          'p_ticket_id': ticketId,
          'p_body': text,
        },
      );
      reply.clear();
      if (mounted) setState(() => revision++);
    } catch (e) {
      if (mounted) _toast(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _close(String ticketId, String name) async {
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cerrar conversación'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'La conversación con $name quedará guardada como cerrada. '
              'Si el usuario vuelve a escribir, se abre una conversación nueva.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: note,
              maxLength: 500,
              decoration: const InputDecoration(
                labelText: 'Nota interna (opcional)',
              ),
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
            child: const Text('Cerrar conversación'),
          ),
        ],
      ),
    );
    final noteText = note.text.trim();
    note.dispose();
    if (ok != true || !mounted) return;
    await _act(
      AdminCommRpc.ticketClose,
      {
        'p_channel': widget.channel,
        'p_ticket_id': ticketId,
        'p_note': noteText.isEmpty ? null : noteText,
      },
      'Conversación cerrada.',
    );
  }

  Future<void> _reopen(String ticketId) => _act(
        AdminCommRpc.ticketReopen,
        {'p_channel': widget.channel, 'p_ticket_id': ticketId},
        'Conversación reabierta.',
        switchTo: 'open',
      );

  Future<void> _act(
    String rpc,
    Map<String, dynamic> params,
    String done, {
    String? switchTo,
  }) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await supabase.rpc(rpc, params: params);
      if (!mounted) return;
      setState(() {
        if (switchTo != null) status = switchTo;
        selectedTicketId = null;
        revision++;
      });
      _toast(context, done);
    } catch (e) {
      if (mounted) _toast(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      key: ValueKey('tickets-$status-$revision'),
      future: _load(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(friendlyError(snapshot.error)),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: () => setState(() => revision++),
                    child: const Text('Reintentar'),
                  ),
                ],
              ),
            ),
          );
        }
        final data = snapshot.data ?? const <String, dynamic>{};
        final allTickets = _rows(data['tickets']);
        final tickets = allTickets.where((ticket) {
          if (roleFilter == 'all') return true;
          return ticket['role']?.toString() == roleFilter;
        }).toList();
        final openCount = (data['open_count'] as num?)?.toInt() ?? 0;
        final closedCount = (data['closed_count'] as num?)?.toInt() ?? 0;
        final current = tickets.isEmpty
            ? null
            : tickets.firstWhere(
                (t) => t['ticket_id']?.toString() == selectedTicketId,
                orElse: () => tickets.first,
              );

        final header = Container(
          width: double.infinity,
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Soporte', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
              const SizedBox(height: 3),
              const Text('Conversaciones de clientes y conductores', style: TextStyle(fontSize: 12, color: _muted)),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 7, children: [
                for (final option in const [('all', 'Todos'), ('passenger', 'Clientes'), ('driver', 'Conductores')])
                  ChoiceChip(
                    label: Text(option.$2),
                    selected: roleFilter == option.$1,
                    onSelected: (_) => setState(() {
                      roleFilter = option.$1;
                      selectedTicketId = null;
                    }),
                  ),
              ]),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: 'open', label: Text('Abiertas ($openCount)'), icon: const Icon(Icons.chat_bubble_outline_rounded)),
                  ButtonSegment(value: 'closed', label: Text('Cerradas ($closedCount)'), icon: const Icon(Icons.inventory_2_outlined)),
                ],
                selected: {status},
                onSelectionChanged: (value) => setState(() {
                  status = value.first;
                  selectedTicketId = null;
                }),
              ),
            ],
          ),
        );

        if (tickets.isEmpty) {
          return Column(
            children: [
              header,
              Expanded(
                child: Center(
                  child: Text(
                    status == 'open'
                        ? 'No hay conversaciones abiertas.'
                        : 'No hay conversaciones cerradas.',
                    style: const TextStyle(color: _muted),
                  ),
                ),
              ),
            ],
          );
        }

        final list = ListView(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
          children: [
            for (final t in tickets)
              _TicketTile(
                ticket: t,
                selected: t['ticket_id'] == current?['ticket_id'],
                onTap: () => setState(() {
                  selectedTicketId = t['ticket_id']?.toString();
                }),
              ),
          ],
        );

        final chat = current == null
            ? const SizedBox.shrink()
            : _TicketChat(
                key: ValueKey('chat-${current['ticket_id']}-$revision'),
                ticket: current,
                load: () => _conversation(current['ticket_id'].toString()),
                reply: reply,
                busy: busy,
                onSend: () => _send(current['ticket_id'].toString()),
                onClose: () => _close(
                  current['ticket_id'].toString(),
                  current['full_name']?.toString() ?? 'el usuario',
                ),
                onReopen: () => _reopen(current['ticket_id'].toString()),
              );

        return LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 850) {
              return Column(
                children: [
                  header,
                  SizedBox(height: 200, child: list),
                  const Divider(height: 1),
                  Expanded(child: chat),
                ],
              );
            }
            return Column(
              children: [
                header,
                Expanded(
                  child: Row(
                    children: [
                      SizedBox(width: 330, child: list),
                      const VerticalDivider(width: 1),
                      Expanded(child: chat),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _TicketTile extends StatelessWidget {
  final Map<String, dynamic> ticket;
  final bool selected;
  final VoidCallback onTap;

  const _TicketTile({
    required this.ticket,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final unread = (ticket['unread_count'] as num?)?.toInt() ?? 0;
    final driver = ticket['role'] == 'driver';
    return Container(
      margin: const EdgeInsets.only(bottom: 7),
      decoration: BoxDecoration(
        color: selected ? const Color(0xFFF4F8FF) : Colors.white,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: selected ? const Color(0xFFCFE0FF) : _line,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          dense: true,
          leading: CircleAvatar(
            child: Icon(
              driver ? Icons.local_taxi_outlined : Icons.person_outline_rounded,
            ),
          ),
          title: Text(
            ticket['full_name']?.toString() ?? 'Usuario Express',
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
          subtitle: Text(
            '${driver ? 'Conductor' : 'Pasajero'} · '
            '${ticket['last_message'] ?? ''}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: unread > 0
              ? CircleAvatar(
                  radius: 12,
                  backgroundColor: _blue,
                  child: Text(
                    '$unread',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                )
              : null,
          onTap: onTap,
        ),
      ),
    );
  }
}

class _TicketChat extends StatelessWidget {
  final Map<String, dynamic> ticket;
  final Future<Map<String, dynamic>> Function() load;
  final TextEditingController reply;
  final bool busy;
  final VoidCallback onSend;
  final VoidCallback onClose;
  final VoidCallback onReopen;

  const _TicketChat({
    super.key,
    required this.ticket,
    required this.load,
    required this.reply,
    required this.busy,
    required this.onSend,
    required this.onClose,
    required this.onReopen,
  });

  @override
  Widget build(BuildContext context) {
    final closed = ticket['status'] == 'closed';
    return FutureBuilder<Map<String, dynamic>>(
      future: load(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text(friendlyError(snapshot.error)));
        }
        final data = snapshot.data ?? const <String, dynamic>{};
        final messages = _rows(data['messages']);
        final info = _row(data['ticket']);
        return Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(bottom: BorderSide(color: _line)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ticket['full_name']?.toString() ?? 'Usuario Express',
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                        Text(
                          'Abierta ${_fmt(ticket['opened_at'])}',
                          style: const TextStyle(color: _muted, fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                  if (closed)
                    OutlinedButton.icon(
                      onPressed: busy ? null : onReopen,
                      icon: const Icon(Icons.lock_open_rounded, size: 18),
                      label: const Text('Reabrir'),
                    )
                  else
                    OutlinedButton.icon(
                      onPressed: busy ? null : onClose,
                      icon: const Icon(Icons.check_circle_outline, size: 18),
                      label: const Text('Cerrar conversación'),
                    ),
                ],
              ),
            ),
            if (closed)
              Container(
                width: double.infinity,
                color: const Color(0xFFF1F5F9),
                padding: const EdgeInsets.all(10),
                child: Text(
                  'Cerrada ${_fmt(info['closed_at'])}'
                  '${(info['closed_by_name'] ?? '').toString().isEmpty ? '' : ' por ${info['closed_by_name']}'}'
                  '${(info['close_note'] ?? '').toString().isEmpty ? '' : '\nNota: ${info['close_note']}'}',
                  style: const TextStyle(color: _muted, fontSize: 11),
                ),
              ),
            Expanded(
              child: messages.isEmpty
                  ? const Center(
                      child: Text('Sin mensajes.',
                          style: TextStyle(color: _muted)),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: messages.length,
                      itemBuilder: (context, index) {
                        final row = messages[index];
                        final admin = row['sender_role'] == 'admin';
                        return Align(
                          alignment: admin
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            constraints: const BoxConstraints(maxWidth: 430),
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 13,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: admin
                                  ? const Color(0xFFEAF2FF)
                                  : const Color(0xFFF2F4F7),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(row['body']?.toString() ?? ''),
                                const SizedBox(height: 3),
                                Text(
                                  _fmt(row['created_at']),
                                  style: const TextStyle(
                                    color: _muted,
                                    fontSize: 9,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            if (!closed)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: reply,
                        minLines: 1,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          hintText: 'Responder desde soporte...',
                        ),
                        onSubmitted: (_) => onSend(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: busy ? null : onSend,
                      icon: busy
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.send_rounded),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
