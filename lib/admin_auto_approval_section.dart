import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException;

import 'admin_document_review_section.dart' show loadDriverReviewPeople;
import 'core/admin_friendly_error.dart';
import 'core/supabase_client.dart';

typedef AutoApprovalLoader = Future<Map<String, dynamic>> Function(String mode);
typedef AutoApprovalAction = Future<Map<String, dynamic>> Function();

const _docNames = {'identity': 'Carné', 'license': 'Licencia'};
const _docReasons = {
  'unreadable': 'no se pudo leer',
  'not_document': 'la foto no parece un documento',
  'wrong_type': 'no es del tipo pedido',
  'number_mismatch': 'el número leído no coincide con el tecleado',
  'odd_look': 'no se ve como uno oficial',
  'expired': 'vencido',
  'expiry_unknown': 'no se pudo leer el vencimiento',
  'rut_invalid': 'RUT no válido',
  'low_confidence': 'lectura poco segura',
  'number_duplicate': 'número repetido en otra cuenta',
};

const autoApprovalReasonLabels = <String, String>{
  'country_missing': 'Falta el país del conductor',
  'names_unreadable': 'No se pudo leer el nombre del carné o de la licencia',
  'names_differ': 'El nombre del carné no coincide con el de la licencia',
  'open_blocking_case': 'Hay un caso abierto que bloquea (por ejemplo, número repetido)',
  'duplicate_image': 'La misma foto está en otra cuenta',
  'face_unavailable': 'Verificación facial no disponible',
  'face_no_face_in_document': 'No se encontró la cara en el carné',
  'face_not_live': 'La foto de perfil no parece de una persona real',
  'face_low_similarity': 'La cara del perfil no se parece lo suficiente a la del carné',
  'face_same_image': 'La foto de perfil y la del carné son la misma',
  'approval_failed': 'No se pudo completar la aprobación',
  'photo_quality': 'La foto de perfil no está bien sacada (sin polera, oscura, borrosa…)',
  // Conductores de Chile verificados con Socure.
  'socure_rejected': 'Socure no aprobó la identidad',
  'socure_review': 'Socure dejó la identidad en duda',
  'socure_number_mismatch': 'El RUT escrito no coincide con el número que leyó Socure',
  'socure_expired': 'Carné vencido según Socure',
  'socure_data_missing': 'Socure no leyó el nombre o el número del carné',
};

/// Texto claro de un motivo (por ejemplo `identity_expired` -> «Carné: vencido»).
String autoApprovalReasonText(String code) {
  final direct = autoApprovalReasonLabels[code];
  if (direct != null) return direct;
  for (final p in _docNames.entries) {
    if (code.startsWith('${p.key}_')) {
      final tail = code.substring(p.key.length + 1);
      return '${p.value}: ${_docReasons[tail] ?? tail}';
    }
  }
  return code;
}

String autoApprovalReasonsText(dynamic reasons) {
  final list = reasons is List ? reasons.map((e) => e.toString()).toList() : <String>[];
  if (list.isEmpty) return 'Todo coincide';
  return list.map(autoApprovalReasonText).join(' · ');
}

String autoApprovalDecisionText(String? decision, String? mode) {
  switch (decision) {
    case 'would_approve':
      return 'Habría aprobado (sombra)';
    case 'approved':
      return 'Aprobado automáticamente';
    case 'manual_review':
      return mode == 'real' ? 'Revisión manual' : 'Revisión manual (sombra)';
    case 'photo_retry':
      return 'Se le pidió otra foto de perfil';
    case 'document_retry':
      return 'Se le pidió subir de nuevo sus documentos';
  }
  return 'Sin decisión';
}

String autoApprovalOutcomeText(String? outcome) {
  switch (outcome) {
    case 'approved':
      return 'Una persona aprobó';
    case 'rejected':
      return 'Una persona rechazó';
  }
  return 'Sin resultado todavía';
}

/// Últimas decisiones de la aprobación automática, con sus motivos y porcentajes.
/// Nunca muestra números de documento ni fotos.
class AdminAutoApprovalSection extends StatefulWidget {
  const AdminAutoApprovalSection({super.key, this.zoneId, this.loader, this.evaluate, this.onOpenDriver});

  /// Ciudad elegida arriba.
  final String? zoneId;

  final AutoApprovalLoader? loader;
  final AutoApprovalAction? evaluate;
  final ValueChanged<String>? onOpenDriver;

  @override
  State<AdminAutoApprovalSection> createState() => _AdminAutoApprovalSectionState();
}

class _AdminAutoApprovalSectionState extends State<AdminAutoApprovalSection> {
  static const _filters = <String, String>{
    'all': 'Todas',
    'shadow': 'Sombra',
    'real': 'Real',
  };

  bool _loading = true;
  bool _busy = false;
  String? _error;
  String? _message;
  String _mode = 'all';
  Map<String, dynamic> _data = const {};
  Map<String, dynamic> _people = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final custom = widget.loader;
      final raw = custom != null
          ? await custom(_mode)
          : Map<String, dynamic>.from((await supabase.rpc('admin_auto_approval_overview_v1',
              params: {'p_mode': _mode, 'p_limit': 100, 'p_zone_id': widget.zoneId})) as Map);
      if (!mounted) return;
      setState(() => _data = raw);
      if (custom == null) {
        final found = await loadDriverReviewPeople(
            const [], [for (final d in (raw['decisions'] as List?) ?? const []) '${(d as Map)['id']}']);
        if (mounted) setState(() => _people = found);
      }
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<Map<String, dynamic>> _evaluateBatch() async {
    final custom = widget.evaluate;
    if (custom != null) return custom();
    try {
      final res = await supabase.functions.invoke('driver-auto-approval-run', body: {'batch': true});
      return res.data is Map ? Map<String, dynamic>.from(res.data as Map) : <String, dynamic>{};
    } on FunctionException catch (e) {
      final r = e.details is Map ? Map<String, dynamic>.from(e.details as Map) : <String, dynamic>{};
      if (r['ok'] != true) rethrow;
      return r;
    }
  }

  Future<void> _runEvaluate() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    String msg;
    try {
      final r = await _evaluateBatch();
      final results = r['results'] is List ? r['results'] as List : const [];
      msg = 'Se revisaron ${results.length} conductores pendientes.';
    } catch (e) {
      msg = 'No se pudo evaluar: ${friendlyError(e)}';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = msg;
    });
    await _load();
  }

  String _date(String? iso) {
    final d = DateTime.tryParse(iso ?? '')?.toLocal();
    if (d == null) return '—';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)} ${two(d.hour)}:${two(d.minute)}';
  }

  String _pct(dynamic v) => v is num ? '${(v * 100).round()} %' : '—';

  @override
  Widget build(BuildContext context) {
    final m = Map<String, dynamic>.from((_data['metrics'] as Map?) ?? const {});
    int n(String k) => (m[k] as num?)?.toInt() ?? 0;
    final decisions = ((_data['decisions'] as List?) ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFDDE6F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Expanded(
              child: Text('Últimas decisiones',
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
            ),
            IconButton(
              tooltip: 'Actualizar',
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ]),
          const SizedBox(height: 8),
          if (_loading && _data.isEmpty)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            Text('No se pudo cargar: $_error')
          else ...[
            Text(
              'Verificaciones faciales este mes: ${_data['luxand_calls_this_month'] ?? 0} de ${_data['luxand_monthly_cap'] ?? 120} llamadas'
              ' · Conductores sin decisión todavía: ${_data['waiting_for_data'] ?? 0}',
              key: const ValueKey('auto-approval-usage'),
            ),
            const SizedBox(height: 8),
            Wrap(spacing: 12, runSpacing: 4, key: const ValueKey('auto-approval-metrics'), children: [
              Text('Habría aprobado: ${n('would_approve')} '
                  '(una persona coincidió ${n('would_approve_agreed')}, no coincidió ${n('would_approve_disagreed')}, '
                  'pendientes ${n('would_approve_open')})'),
              Text('Revisión manual: ${n('manual_review')} '
                  '(una persona aprobó ${n('manual_review_person_approved')}, rechazó ${n('manual_review_person_rejected')}, '
                  'pendientes ${n('manual_review_open')})'),
              Text('Aprobados automáticamente: ${n('approved_auto')} (revertidos ${n('approved_auto_reversed')})'),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton.icon(
                key: const ValueKey('auto-approval-evaluate'),
                onPressed: _busy ? null : _runEvaluate,
                icon: const Icon(Icons.fact_check_rounded),
                label: const Text('Evaluar pendientes ahora'),
              ),
              for (final f in _filters.entries)
                ChoiceChip(
                  key: ValueKey('auto-approval-filter-${f.key}'),
                  label: Text(f.value),
                  selected: _mode == f.key,
                  onSelected: (_) {
                    setState(() => _mode = f.key);
                    _load();
                  },
                ),
            ]),
            if (_message != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(_message!, key: const ValueKey('auto-approval-message')),
              ),
            const SizedBox(height: 8),
            if (decisions.isEmpty)
              const Text('Todavía no hay decisiones.', key: ValueKey('auto-approval-empty'))
            else
              for (final d in decisions)
                Container(
                  key: ValueKey('auto-approval-row-${d['id']}'),
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                      '${autoApprovalDecisionText(d['decision']?.toString(), d['mode']?.toString())}'
                      ' · ${_people['${d['id']}']?['name'] ?? 'cuenta ${d['account_code'] ?? '—'}'} · ${_date(d['created_at']?.toString())}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(autoApprovalReasonsText(d['reasons'])),
                    Text(
                      'Parecido facial ${_pct(d['face_similarity'])} · persona real ${_pct(d['face_liveness'])}'
                      ' · nombres ${_pct(d['name_ratio'])} · lectura carné ${_pct(d['identity_confidence'])}'
                      ' · lectura licencia ${_pct(d['license_confidence'])}',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                    Text(autoApprovalOutcomeText(d['human_outcome']?.toString()),
                        style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                    if (widget.onOpenDriver != null && _people['${d['id']}']?['driver_id'] != null)
                      TextButton.icon(
                        onPressed: () => widget.onOpenDriver!('${_people['${d['id']}']['driver_id']}'),
                        icon: const Icon(Icons.open_in_new_rounded, size: 16),
                        label: const Text('Ver ficha'),
                      ),
                  ]),
                ),
          ],
        ],
      ),
    );
  }
}

/// Insignia en la ficha del conductor: lo que decidió (o habría decidido) la aprobación automática.
/// No muestra nada si no hay decisión o si no se puede consultar.
class AdminAutoApprovalBadge extends StatefulWidget {
  const AdminAutoApprovalBadge({super.key, required this.driverId, this.loader});

  final String driverId;
  final Future<Map<String, dynamic>?> Function(String driverId)? loader;

  @override
  State<AdminAutoApprovalBadge> createState() => _AdminAutoApprovalBadgeState();
}

class _AdminAutoApprovalBadgeState extends State<AdminAutoApprovalBadge> {
  late Future<Map<String, dynamic>?> _future;

  @override
  void initState() {
    super.initState();
    _future = _fetch();
  }

  Future<Map<String, dynamic>?> _fetch() async {
    try {
      final custom = widget.loader;
      if (custom != null) return await custom(widget.driverId);
      final raw = await supabase.rpc('admin_driver_auto_approval_badge_v1', params: {'p_driver': widget.driverId});
      return raw is Map ? Map<String, dynamic>.from(raw) : null;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>?>(
      future: _future,
      builder: (context, snap) {
        final d = snap.data;
        if (d == null) return const SizedBox.shrink();
        final ok = d['decision'] == 'would_approve' || d['decision'] == 'approved';
        return Container(
          key: const ValueKey('auto-approval-badge'),
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: ok ? const Color(0xFFECFDF3) : const Color(0xFFFFFAEB),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: ok ? const Color(0xFFA6F4C5) : const Color(0xFFFEDF89)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(autoApprovalDecisionText(d['decision']?.toString(), d['mode']?.toString()),
                style: const TextStyle(fontWeight: FontWeight.w800)),
            if (!ok) Text(autoApprovalReasonsText(d['reasons'])),
          ]),
        );
      },
    );
  }
}
