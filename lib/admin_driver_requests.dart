import 'dart:async';

import 'package:flutter/material.dart';

import 'admin_document_review_section.dart';
import 'admin_drivers_board.dart';
import 'admin_people_board.dart';
import 'admin_services_board.dart';
import 'admin_services_dialogs.dart';
import 'admin_services_model.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_page_visibility.dart';
import 'core/admin_ui.dart';
import 'core/supabase_client.dart';

// Solicitudes: una sola bandeja con conductores nuevos, documentos con dudas,
// Solicitudes de servicio y cambios de perfil. Los permisos los decide el servidor.

class AdminDriverRequestsRpc {
  static const list = 'admin_driver_requests_v1';
  static const review = 'admin_driver_profile_change_review_v1';
  static const setPermission = 'admin_set_driver_work_permission';
  static const rejectPermission = 'admin_reject_driver_work_permission';

  static const serviceLabels = <String, String>{
    'ride': 'Taxi y pasajeros',
    'parcel': 'Paquetería y documentos',
    'market': 'Pedidos de restaurantes',
  };

  static String title(Map<String, dynamic> row) {
    switch (row['request_kind']) {
      case 'photo':
        return 'Quiere cambiar su foto de perfil';
      case 'name':
        return 'Quiere cambiar su nombre';
      case 'phone':
        return 'Quiere cambiar su teléfono';
      case 'service':
        final key = row['service_key']?.toString() ?? '';
        return 'Pide autorización para ${serviceLabels[key] ?? key}';
      default:
        return 'Solicitud';
    }
  }
}

const requestKinds = <String, (String, IconData, Color)>{
  'alta': ('Conductor nuevo', Icons.person_add_alt_1_rounded, svBlue),
  'documento': ('Documento', Icons.badge_outlined, svAmber),
  'servicio': ('Servicio', Icons.apps_rounded, svPurple),
  'perfil': ('Cambio de perfil', Icons.edit_outlined, svGreen),
};

/// Una solicitud de cualquier tipo, lista para mostrarse.
class AdminRequest {
  final String kind;
  final String id;
  final String name;
  final String? driverId;
  final String title;
  final String at;

  /// null mientras espera respuesta.
  final String? result;
  final Map<String, dynamic> row;
  const AdminRequest({required this.kind, required this.id, required this.name, required this.driverId,
      required this.title, required this.at, required this.row, this.result});

  String get key => '$kind:$id';

  factory AdminRequest.driver(Map<String, dynamic> r) => AdminRequest(
        kind: 'alta', id: '${r['user_id']}', driverId: '${r['user_id']}', row: r, at: svText(r['created_at']),
        name: svText(r['full_name']).isEmpty ? 'Sin nombre' : svText(r['full_name']),
        title: 'Quiere trabajar con ${driverVehicleName(r['vehicle_type'])}');

  factory AdminRequest.change(Map<String, dynamic> r) => AdminRequest(
        kind: r['request_kind'] == 'service' ? 'servicio' : 'perfil',
        id: '${r['id']}', driverId: r['driver_id']?.toString(), row: r, at: svText(r['created_at']),
        name: svText(r['driver_name']).isEmpty ? 'Conductor' : svText(r['driver_name']),
        title: AdminDriverRequestsRpc.title(r),
        result: switch (r['status']) { 'approved' => 'Aprobada', 'rejected' => 'Rechazada', _ => null });

  factory AdminRequest.document(Map<String, dynamic> c, Map<String, dynamic> people) {
    final person = people['${c['id']}'] is Map ? people['${c['id']}'] as Map : const {};
    return AdminRequest(
        kind: 'documento', id: '${c['id']}', driverId: person['driver_id']?.toString(), row: c, at: svText(c['created_at']),
        name: svText(person['name']).isEmpty ? 'Cuenta ${c['account_code']}' : svText(person['name']),
        title: documentReviewKindText(c['kind']?.toString()),
        result: c['status'] == 'pending' ? null : documentReviewStatusText(c['status']?.toString()));
  }
}

class AdminDriverRequestsPage extends StatefulWidget {
  final String channel;
  final String? zoneId;
  final bool canEdit;
  final bool canApprove;
  final bool canReject;

  /// null: esta cuenta no ve documentos con dudas.
  final bool? canReviewDocuments;

  /// Los documentos con dudas son los del entorno de la cuenta.
  final String accountChannel;
  final Future<void> Function(String id)? onOpenDriver;
  final WidgetBuilder? automatic;
  final VoidCallback? onChanged;

  const AdminDriverRequestsPage({
    super.key,
    required this.channel,
    required this.zoneId,
    required this.canEdit,
    this.canApprove = false,
    this.canReject = false,
    this.canReviewDocuments,
    this.accountChannel = '',
    this.onOpenDriver,
    this.automatic,
    this.onChanged,
  });

  @override
  State<AdminDriverRequestsPage> createState() => _AdminDriverRequestsPageState();
}

class _AdminDriverRequestsPageState extends State<AdminDriverRequestsPage> {
  String mode = 'pendientes', kind = '';
  String? selected;
  List<AdminRequest>? pending, answered;
  Object? error;
  bool busy = false;
  int request = 0;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    _load();
    timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mode != 'auto' && !busy && adminPageIsVisible()) _load();
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  List<Map<String, dynamic>> _rows(Object? value) =>
      [for (final e in (value as List? ?? const [])) Map<String, dynamic>.from(e as Map)];

  bool get _documents => widget.canReviewDocuments != null && widget.accountChannel == widget.channel;

  Future<List<AdminRequest>> _documentCases(String status, String zone) async {
    if (!_documents) return const [];
    final data = await supabase.rpc('admin_document_review_overview_v1', params: {'p_status': status, 'p_limit': 100, 'p_zone_id': zone});
    final cases = _rows((data as Map)['cases']).where((c) => status == 'pending' || c['status'] != 'pending').toList();
    final people = await loadDriverReviewPeople([for (final c in cases) '${c['id']}'], const []);
    return [for (final c in cases) AdminRequest.document(c, people)];
  }

  Future<void> _load() async {
    final zone = widget.zoneId, mine = ++request, history = mode == 'respondidas';
    if (zone == null || zone.isEmpty) return;
    try {
      final parts = await Future.wait([
        supabase.rpc(AdminDriverRequestsRpc.list, params: {
          'p_channel': widget.channel, 'p_zone_id': zone, 'p_status': history ? 'history' : 'pending',
        }).then((v) => [for (final r in _rows(v)) AdminRequest.change(r)]),
        if (!history && (widget.canApprove || widget.canReject))
          supabase.rpc('admin_drivers_board_v1', params: {
            'p_channel': widget.channel, 'p_zone_id': zone, 'p_search': null, 'p_tab': 'por_aprobar', 'p_limit': 200, 'p_offset': 0,
          }).then((v) => [for (final r in _rows((v as Map)['rows'])) AdminRequest.driver(r)]),
        _documentCases(history ? 'all' : 'pending', zone),
      ]);
      if (!mounted || mine != request) return;
      final all = parts.expand((e) => e).toList()..sort((a, b) => b.at.compareTo(a.at));
      setState(() { history ? answered = all : pending = all; error = null; });
    } catch (e) {
      if (mounted && mine == request) setState(() => error = e);
    }
  }

  void _toast(Object message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message is String ? message : friendlyError(message))));
  }

  /// Manda la respuesta y vuelve a cargar. Devuelve true si se guardó.
  Future<bool> _run(String done, Future<void> Function() action) async {
    if (busy) return false;
    setState(() => busy = true);
    var ok = false;
    try {
      await action();
      ok = true;
      _toast(done);
      answered = null;
      selected = null;
      await _load();
      widget.onChanged?.call();
    } catch (e) {
      _toast(e);
    }
    if (mounted) setState(() => busy = false);
    return ok;
  }

  Future<bool> _decide(AdminRequest r, String action) async {
    if (r.kind == 'documento') {
      final (question, status, done) = switch (action) {
        'reject' => ('¿Rechazar este documento? Si el caso era por número repetido, el conductor sigue sin poder ponerse en línea.', 'rejected', 'Documento rechazado.'),
        'same' => ('¿Confirmas que es la misma persona con dos cuentas? El conductor podrá ponerse en línea.', 'same_person', 'Listo.'),
        _ => ('¿Aprobar este documento? El conductor podrá ponerse en línea.', 'approved', 'Documento aprobado.'),
      };
      if (!await _confirm(question)) return false;
      return _run(done, () => supabase.rpc('admin_document_review_resolve_v1', params: {'p_case': r.id, 'p_status': status}));
    }
    final approve = action == 'approve';
    if (r.kind == 'alta') {
      if (!await _confirm(approve ? '¿Aprobar a ${r.name}? Ya podrá conectarse.' : '¿Rechazar a ${r.name}? Podrá corregir y enviar de nuevo sus documentos.')) return false;
      return _run('${r.name}: ${approve ? 'aprobado' : 'rechazado'}.', () => supabase.rpc('admin_set_driver_approval_v2',
          params: {'p_user_id': r.id, 'p_status': approve ? 'approved' : 'rejected', 'p_channel': widget.channel}));
    }
    String? reason;
    if (!approve) {
      reason = await showDialog<String>(context: context, builder: (_) => _ReasonDialog(name: r.name));
      if (reason == null) return false;
    }
    return _run(approve ? 'Solicitud aprobada.' : 'Solicitud rechazada.', () async {
      if (r.kind == 'servicio' && !approve) {
        await supabase.rpc(AdminDriverRequestsRpc.rejectPermission, params: {
          'p_driver_id': r.driverId, 'p_service_key': r.row['service_key'], 'p_channel': widget.channel, 'p_reason': reason,
        });
      } else if (r.kind == 'servicio') {
        await supabase.rpc(AdminDriverRequestsRpc.setPermission, params: {
          'p_driver_id': r.driverId, 'p_service_key': r.row['service_key'], 'p_status': 'approved', 'p_channel': widget.channel,
        });
      } else {
        await supabase.rpc(AdminDriverRequestsRpc.review,
            params: {'p_channel': widget.channel, 'p_id': r.id, 'p_approve': approve, 'p_reason': reason});
      }
    });
  }

  Future<bool> _confirm(String text) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Confirmar'),
          content: Text(text),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirmar')),
          ],
        ),
      ) ??
      false;

  bool _can(AdminRequest r, String action) => switch (r.kind) {
        'alta' => action == 'approve' ? widget.canApprove : widget.canReject,
        'documento' => widget.canReviewDocuments == true,
        _ => widget.canEdit,
      };

  Widget _detail(AdminRequest r, {VoidCallback? close}) => RequestDetail(
        request: r,
        busy: busy,
        can: (action) => _can(r, action),
        onAction: (action) async { if (await _decide(r, action)) close?.call(); },
        onOpenDriver: r.driverId == null || widget.onOpenDriver == null ? null : () async {
          close?.call();
          await widget.onOpenDriver!(r.driverId!);
          if (mounted) await _load();
        },
      );

  void _openDialog(AdminRequest r) => showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
          backgroundColor: Colors.white,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Align(alignment: Alignment.centerRight, child: IconButton(tooltip: 'Cerrar', onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close_rounded))),
                _detail(r, close: () { if (ctx.mounted) Navigator.pop(ctx); }),
              ]),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 700, side = narrow ? 12.0 : 22.0;
    final all = mode == 'respondidas' ? answered : pending;
    final kinds = requestKinds.keys.where((k) => (all ?? const []).any((r) => r.kind == k)).toList();
    final rows = (all ?? const <AdminRequest>[]).where((r) => kind.isEmpty || !kinds.contains(kind) || r.kind == kind).toList();
    final header = Padding(
      padding: EdgeInsets.fromLTRB(side, narrow ? 12 : 20, side, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PeopleHeader(
          title: '',
          subtitle: pending == null ? 'Cargando…' : pending!.isEmpty ? 'Todo respondido'
              : pending!.length == 1 ? '1 espera tu respuesta' : '${pending!.length} esperan tu respuesta',
        ),
        const SizedBox(height: 14),
        CountTabs(
          tabs: [
            ('pendientes', 'Pendientes', pending?.length),
            const ('respondidas', 'Respondidas', null),
            if (widget.automatic != null) const ('auto', 'Aprobación automática', null),
          ],
          value: mode,
          onChanged: (v) {
            setState(() { mode = v; selected = null; error = null; });
            if (v != 'auto') _load();
          },
        ),
      ]),
    );
    if (mode == 'auto') return Column(children: [header, Expanded(child: widget.automatic!(context))]);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.only(bottom: 26), children: [
        header,
        Padding(
          padding: EdgeInsets.fromLTRB(side, 14, side, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (kinds.length > 1) ...[
              SvPills(
                options: [const ('', 'Todas', null), for (final k in kinds) (k, requestKinds[k]!.$1, null)],
                value: kinds.contains(kind) ? kind : '',
                onChanged: (v) => setState(() { kind = v; selected = null; }),
              ),
              const SizedBox(height: 14),
            ],
            if (error != null) SvNote(all == null ? friendlyError(error) : 'No se pudo actualizar. Se reintenta solo en unos segundos.', svRed, Icons.cloud_off_rounded),
            if (all == null && error == null)
              _card(const PeopleSkeleton())
            else if (all != null && rows.isEmpty)
              _card(PeopleEmpty(mode == 'pendientes' ? 'Nada pendiente.' : 'Todavía no hay solicitudes respondidas.', icon: Icons.task_alt_rounded))
            else if (rows.isNotEmpty)
              LayoutBuilder(builder: (_, box) => _list(rows, box.maxWidth >= 860)),
          ]),
        ),
      ]),
    );
  }

  Widget _card(Widget child) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFDDE6F0))),
        child: child,
      );

  Widget _list(List<AdminRequest> rows, bool wide) {
    final current = rows.firstWhere((r) => r.key == selected, orElse: () => rows.first);
    final list = _card(Column(children: [
      for (final (i, r) in rows.indexed) ...[
        if (i > 0) const Divider(height: 1, color: adminUiLine),
        _RequestTile(r, selected: wide && r == current, onTap: () => wide ? setState(() => selected = r.key) : _openDialog(r)),
      ],
    ]));
    if (!wide) return list;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(width: 330, child: list),
      const SizedBox(width: 14),
      Expanded(
        child: _card(Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: KeyedSubtree(key: ValueKey(current.key), child: _detail(current)))),
      ),
    ]);
  }
}

class _RequestTile extends StatelessWidget {
  final AdminRequest r;
  final bool selected;
  final VoidCallback onTap;
  const _RequestTile(this.r, {required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final (label, icon, color) = requestKinds[r.kind]!;
    final at = serviceDate(r.at);
    return Material(
      color: selected ? adminUiBlueSoft : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Row(children: [
            Tooltip(message: label, child: AdminIconTile(icon: icon, color: color, background: color.withValues(alpha: .1), size: 38)),
            const SizedBox(width: 11),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: svInk)),
                Text(r.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: svGray)),
              ]),
            ),
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              if (at != null) Text(serviceDayClock(at), style: const TextStyle(fontSize: 11.5, color: svGray)),
              if (r.result != null) SvChip(r.result!, r.result == 'Rechazada' || r.result == 'Rechazado' ? svRed : svGreen)
              else if (r.kind == 'documento') const Icon(Icons.warning_amber_rounded, size: 17, color: svAmber),
            ]),
          ]),
        ),
      ),
    );
  }
}

class RequestDetail extends StatelessWidget {
  final AdminRequest request;
  final bool busy;
  final bool Function(String action) can;
  final Future<void> Function(String action) onAction;
  final VoidCallback? onOpenDriver;
  const RequestDetail({super.key, required this.request, required this.busy, required this.can, required this.onAction, this.onOpenDriver});

  @override
  Widget build(BuildContext context) {
    final r = request, row = r.row, at = serviceDate(r.at);
    final (label, _, color) = requestKinds[r.kind]!;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        PersonAvatar(r.name, size: 46),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: svInk)),
            Text('${r.title}${at == null ? '' : ' · ${serviceDayClock(at)}'}', style: const TextStyle(fontSize: 12.5, color: svGray)),
          ]),
        ),
        const SizedBox(width: 8),
        SvChip(label, color),
      ]),
      ...switch (r.kind) { 'alta' => _driver(row), 'documento' => _document(row), 'servicio' => _service(row), _ => _profile(row) },
      if (r.result != null)
        SvNote(_answer(r), r.result == 'Rechazada' || r.result == 'Rechazado' ? svRed : svGreen, Icons.history_rounded),
      const SizedBox(height: 14),
      Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        if (r.result == null || (r.kind == 'documento' && row['status'] == 'rejected')) ...[
          if (can('approve'))
            FilledButton.icon(
              key: const ValueKey('request-approve'),
              onPressed: busy ? null : () => onAction('approve'),
              icon: const Icon(Icons.check_rounded, size: 18), label: Text(r.kind == 'documento' ? 'Está bien' : 'Aprobar')),
          if (r.kind == 'documento' && can('approve'))
            OutlinedButton(onPressed: busy ? null : () => onAction('same'), child: const Text('Es la misma persona')),
          if (r.result == null && can('reject'))
            OutlinedButton.icon(
              key: const ValueKey('request-reject'),
              style: OutlinedButton.styleFrom(foregroundColor: svRed),
              onPressed: busy ? null : () => onAction('reject'),
              icon: const Icon(Icons.close_rounded, size: 18), label: const Text('Rechazar')),
        ],
        if (onOpenDriver != null)
          TextButton.icon(onPressed: onOpenDriver, icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: Text(r.kind == 'alta' ? 'Ver sus documentos' : 'Ver ficha')),
        if (busy) const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)),
      ]),
    ]);
  }

  static String _answer(AdminRequest r) {
    final at = serviceDate(r.row['reviewed_at']), by = svText(r.row['reviewed_by_name']), reason = svText(r.row['reject_reason']);
    return '${r.result}${by.isEmpty ? '' : ' por $by'}${at == null ? '' : ' · ${serviceDayClock(at)}'}${reason.isEmpty ? '' : '. Motivo: $reason'}';
  }

  Widget _facts(List<(String, String)> items) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: LayoutBuilder(builder: (_, box) {
          final columns = box.maxWidth >= 420 ? 3 : 2;
          final width = ((box.maxWidth - 14 * (columns - 1)) / columns).floorToDouble();
          return Wrap(spacing: 14, runSpacing: 12, children: [
            for (final (label, value) in items) if (value.isNotEmpty) AdminDetailCell(label: label, value: value, width: width),
          ]);
        }),
      );

  List<Widget> _driver(Map<String, dynamic> r) => [
        for (final i in driverIssues(r))
          SvNote(switch (i) {
            'sin_documentos' => 'Todavía no subió ningún documento.',
            'documento_rechazado' => 'Tiene un documento rechazado: falta que lo suba de nuevo.',
            _ => 'Subió sus documentos: falta que alguien los revise.',
          }, driverIssueColor(i), i == 'por_revisar' ? Icons.fact_check_outlined : Icons.warning_amber_rounded),
        _facts([
          ('Vehículo', driverVehicleName(r['vehicle_type'])), ('Modelo', svText(r['vehicle'])), ('Color', svText(r['color'])),
          ('Placa', svText(r['plate'])), ('Teléfono', svText(r['phone'])), ('Correo', svText(r['email'])),
        ]),
      ];

  List<Widget> _document(Map<String, dynamic> c) => [
        SvNote(documentReviewReasonsText(c['reasons']), svAmber, Icons.warning_amber_rounded),
        _facts([
          ('Tipo de carné', switch (c['card_type']) { 'old' => 'Antiguo', 'new' => 'Nuevo', _ => '' }),
          ('Número', c['number_tail'] == null ? '' : 'Termina en …${c['number_tail']}'),
          ('Seguridad de la lectura', c['min_confidence'] is num ? '${((c['min_confidence'] as num) * 100).round()} %' : ''),
        ]),
        if (c['linked'] is Map)
          Padding(padding: const EdgeInsets.only(top: 12),
              child: Text('También figura en: ${documentReviewLinkedText(c['linked'], c['linked_count'])}', style: const TextStyle(fontSize: 12.5, color: svInk))),
        if (documentReviewEffectText(c).isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 8), child: Text(documentReviewEffectText(c), style: const TextStyle(fontSize: 12.5, color: svGray))),
      ];

  List<Widget> _service(Map<String, dynamic> r) => [
        _facts([('Servicio', AdminDriverRequestsRpc.serviceLabels[r['service_key']] ?? ''), ('Ciudad', svText(r['city'])), ('Teléfono', svText(r['driver_phone']))]),
      ];

  List<Widget> _profile(Map<String, dynamic> r) {
    Widget side(String title, String value) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(12), border: Border.all(color: adminUiLine)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 11.5, color: svGray, fontWeight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text(value.isEmpty ? '—' : value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: svInk)),
            ]),
          ),
        );
    return [
      const SizedBox(height: 12),
      if (r['request_kind'] == 'photo')
        _RequestPhoto(path: svText(r['new_photo_path']))
      else
        Row(children: [
          side('Antes', svText(r['old_value'])),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Icon(Icons.arrow_forward_rounded, size: 20, color: svGray)),
          side('Ahora', svText(r['new_value'])),
        ]),
    ];
  }
}

class _ReasonDialog extends StatefulWidget {
  final String name;
  const _ReasonDialog({required this.name});

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final reason = TextEditingController();

  @override
  void dispose() {
    reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Rechazar solicitud'),
        content: SizedBox(
          width: 420,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${widget.name} lo verá en su app y podrá intentarlo de nuevo.'),
            const SizedBox(height: 12),
            TextField(
              controller: reason,
              autofocus: true,
              maxLength: 300,
              minLines: 2,
              maxLines: 4,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Motivo (el conductor lo verá)'),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(
            style: const ButtonStyle(backgroundColor: WidgetStateProperty<Color?>.fromMap({WidgetState.disabled: Color(0xFFF1F5F9), WidgetState.any: svRed})),
            onPressed: reason.text.trim().length < 4 ? null : () => Navigator.pop(context, reason.text.trim()),
            child: const Text('Rechazar'),
          ),
        ],
      );
}

/// La foto nueva vive en el bucket privado de documentos: se muestra con URL firmada.
class _RequestPhoto extends StatefulWidget {
  final String path;
  const _RequestPhoto({required this.path});

  @override
  State<_RequestPhoto> createState() => _RequestPhotoState();
}

class _RequestPhotoState extends State<_RequestPhoto> {
  late final Future<String> url = supabase.storage.from('driver-onboarding').createSignedUrl(widget.path, 600);

  @override
  Widget build(BuildContext context) => widget.path.isEmpty
      ? const Text('Foto no disponible', style: TextStyle(color: svGray))
      : FutureBuilder<String>(
          future: url,
          builder: (context, snapshot) => ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Container(
              height: 260,
              width: double.infinity,
              alignment: Alignment.center,
              color: const Color(0xFFF1F5F9),
              child: snapshot.hasError
                  ? const Text('Foto no disponible')
                  : !snapshot.hasData
                      ? const CircularProgressIndicator(strokeWidth: 2)
                      : Image.network(snapshot.data!, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Text('Foto no disponible')),
            ),
          ),
        );
}
