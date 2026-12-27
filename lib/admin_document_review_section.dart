import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException;

import 'core/admin_friendly_error.dart';
import 'core/supabase_client.dart';

typedef DocumentReviewLoader = Future<Map<String, dynamic>> Function(String status);
typedef DocumentReviewResolver = Future<void> Function(String caseId, String status);
typedef DocumentReviewAction = Future<Map<String, dynamic>> Function();

const documentReviewReasonLabels = <String, String>{
  'number_duplicate': 'Número repetido en otra cuenta',
  'number_mismatch': 'El número leído no coincide con el tecleado',
  'odd_look': 'No se ve como un carnet oficial',
  'name_mismatch': 'El nombre leído no coincide con el de la cuenta',
  'expired': 'Documento vencido (solo aviso)',
  'unreadable': 'No se pudo leer',
  'not_a_document': 'La foto no parece un documento',
  'wrong_document_type': 'El documento no es del tipo pedido',
};

String documentReviewReasonsText(dynamic reasons) {
  final list = reasons is List ? reasons.map((e) => e.toString()).toList() : <String>[];
  if (list.isEmpty) return 'Sin motivo';
  return list.map((r) => documentReviewReasonLabels[r] ?? r).join(' · ');
}

String documentReviewKindText(String? kind) =>
    kind == 'driver_license' ? 'Licencia de conducir' : 'Cédula de identidad';

String documentReviewStatusText(String? status) {
  switch (status) {
    case 'approved':
      return 'Aprobado';
    case 'rejected':
      return 'Rechazado';
    case 'same_person':
      return 'Misma persona';
  }
  return 'Pendiente';
}

String documentReviewLinkedText(dynamic linked, dynamic count) {
  if (linked is! Map) return 'sin cuenta vinculada';
  final env = linked['environment'] == 'production'
      ? 'Producción'
      : linked['environment'] == 'preview'
          ? 'Prueba'
          : 'otro entorno';
  final code = linked['code']?.toString();
  final extra = count is num && count > 1 ? ' (+${count.toInt() - 1} más)' : '';
  if (code == null || code.isEmpty) return 'cuenta de $env (sin acceso para verla)$extra';
  return 'cuenta $code de $env$extra';
}

/// Una línea de explicación de lo que el sistema hace con el caso según el modo.
String documentReviewEffectText(Map<String, dynamic> c) {
  if (c['status'] != 'pending' && c['status'] != 'rejected') return '';
  if (c['is_blocking'] == true) return 'El conductor no puede ponerse en línea hasta resolverlo.';
  if (c['blocks_online'] == true) {
    return 'Modo sombra: habría impedido ponerse en línea (hoy no bloquea a nadie).';
  }
  return 'No bloquea al conductor.';
}

typedef DriverReviewPeopleLoader = Future<Map<String, dynamic>> Function(List<String> cases, List<String> decisions);

/// Nombre y cuenta de cada caso o decisión. Si no se puede consultar, la lista sigue
/// funcionando con el código de cuenta.
Future<Map<String, dynamic>> loadDriverReviewPeople(List<String> cases, List<String> decisions) async {
  if (cases.isEmpty && decisions.isEmpty) return const {};
  try {
    return Map<String, dynamic>.from(await supabase.rpc('admin_driver_review_people_v1',
        params: {'p_cases': cases, 'p_decisions': decisions}) as Map);
  } catch (_) {
    return const {};
  }
}

/// Carnés y licencias que el sistema no pudo confirmar. Muestra de quién es cada uno para
/// abrir su ficha; del número solo se ven los últimos dígitos.
class AdminDocumentReviewSection extends StatefulWidget {
  const AdminDocumentReviewSection({
    super.key,
    this.loader,
    this.resolver,
    this.drain,
    this.backfill,
    this.scanTyped,
    this.people,
    this.onOpenDriver,
    this.canEdit = true,
    this.showTools = true,
    this.toolsOnly = false,
  });

  final DocumentReviewLoader? loader;
  final DocumentReviewResolver? resolver;
  final DocumentReviewAction? drain;
  final DocumentReviewAction? backfill;
  final DocumentReviewAction? scanTyped;
  final DriverReviewPeopleLoader? people;
  final ValueChanged<String>? onOpenDriver;
  final bool canEdit;

  /// Lecturas y búsquedas de todas las ciudades: solo para el administrador central.
  final bool showTools;

  /// Solo las herramientas de lectura: los casos están en la bandeja de Solicitudes.
  final bool toolsOnly;

  @override
  State<AdminDocumentReviewSection> createState() => _AdminDocumentReviewSectionState();
}

class _AdminDocumentReviewSectionState extends State<AdminDocumentReviewSection> {
  static const _filters = <String, String>{
    'pending': 'Pendientes',
    'rejected': 'Rechazados',
    'approved': 'Aprobados',
    'same_person': 'Misma persona',
    'all': 'Todos',
  };

  bool _loading = true;
  bool _busy = false;
  String? _error;
  String? _message;
  String _filter = 'pending';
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
          ? await custom(_filter)
          : Map<String, dynamic>.from((await supabase.rpc('admin_document_review_overview_v1',
              params: {'p_status': _filter, 'p_limit': 100})) as Map);
      if (!mounted) return;
      setState(() => _data = raw);
      final ids = [for (final c in (raw['cases'] as List?) ?? const []) '${(c as Map)['id']}'];
      // En las pruebas con datos propios no se consulta el servidor.
      final people = widget.people ?? (custom == null ? loadDriverReviewPeople : null);
      if (people != null) {
        final found = await people(ids, const []);
        if (mounted) setState(() => _people = found);
      }
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _resolve(Map<String, dynamic> c, String status, String confirmText) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmar'),
        content: Text(confirmText),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            key: const ValueKey('document-review-confirm'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final custom = widget.resolver;
      if (custom != null) {
        await custom(c['id'].toString(), status);
      } else {
        await supabase.rpc('admin_document_review_resolve_v1',
            params: {'p_case': c['id'], 'p_status': status});
      }
      _snack('Caso resuelto.');
    } catch (e) {
      _snack('No se pudo guardar: ${friendlyError(e)}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    await _load();
  }

  Future<Map<String, dynamic>> _rpcAction(String name) async {
    final raw = await supabase.rpc(name);
    return raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
  }

  Future<void> _runAction(String label, DocumentReviewAction action, String Function(Map<String, dynamic>) text) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    String msg;
    try {
      final r = await action();
      msg = r['ok'] == false
          ? (r['error'] == 'disabled'
              ? 'Primero enciende «Leer carnés y licencias» en Aprobación automática.'
              : 'No se pudo completar.')
          : text(r);
    } catch (e) {
      msg = '$label: ${friendlyError(e)}';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = msg;
    });
    await _load();
  }

  // Lee los trabajos pendientes de a uno (cada lectura cuesta centavos) con un tope por pulsación.
  Future<Map<String, dynamic>> _drainPending() async {
    var read = 0;
    var processed = 0;
    for (var i = 0; i < 8; i++) {
      final custom = widget.drain;
      Map<String, dynamic> r;
      if (custom != null) {
        r = await custom();
      } else {
        try {
          final res = await supabase.functions.invoke('document-review-run', body: {'drain': true});
          r = res.data is Map ? Map<String, dynamic>.from(res.data as Map) : <String, dynamic>{};
        } on FunctionException catch (e) {
          r = e.details is Map ? Map<String, dynamic>.from(e.details as Map) : <String, dynamic>{};
          if (r['ok'] != true) rethrow;
        }
      }
      final n = (r['processed'] as num?)?.toInt() ?? 0;
      processed += n;
      read += (r['read'] as num?)?.toInt() ?? 0;
      if (n == 0 || r['capped'] == true) break;
    }
    return {'ok': true, 'processed': processed, 'read': read};
  }

  Map? _person(Map<String, dynamic> c) => _people['${c['id']}'] as Map?;
  String? _driver(Map<String, dynamic> c) => _person(c)?['driver_id']?.toString();
  String _name(Map<String, dynamic> c) => _person(c)?['name']?.toString() ?? 'Cuenta ${c['account_code']}';

  String _date(String? iso) {
    final d = DateTime.tryParse(iso ?? '')?.toLocal();
    if (d == null) return '—';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)} ${two(d.hour)}:${two(d.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final cases = ((_data['cases'] as List?) ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final counts = Map<String, dynamic>.from((_data['counts'] as Map?) ?? const {});
    final cost = _data['cost_this_month_usd'];
    final pendingReads = (_data['pending_reads'] as num?)?.toInt() ?? 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Text(widget.toolsOnly ? 'Lectura de documentos' : 'Documentos por revisar',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            ),
            IconButton(
              tooltip: 'Actualizar',
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ]),
          if (!widget.toolsOnly) const Text('El sistema tuvo dudas. Lo demás ya se aprobó solo.'),
          const SizedBox(height: 8),
          if (_loading && _data.isEmpty)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            Text('No se pudieron cargar los casos: $_error')
          else ...[
            if (!widget.toolsOnly) ...[
            Wrap(spacing: 8, children: [
              for (final f in _filters.entries)
                ChoiceChip(
                  key: ValueKey('document-review-filter-${f.key}'),
                  label: Text('${f.value}${f.key != 'all' && counts[f.key] is num ? ' (${counts[f.key]})' : ''}'),
                  selected: _filter == f.key,
                  onSelected: (_) {
                    setState(() => _filter = f.key);
                    _load();
                  },
                ),
            ]),
            const SizedBox(height: 8),
            if (cases.isEmpty)
              const Text('No hay casos en esta lista.')
            else
              for (final c in cases)
                Container(
                  key: ValueKey('document-review-case-${c['id']}'),
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_name(c), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                    Text(
                      '${documentReviewKindText(c['kind']?.toString())}'
                      '${c['card_type'] == 'old' ? ' (carnet antiguo)' : c['card_type'] == 'new' ? ' (carnet nuevo)' : ''}'
                      '${c['number_tail'] != null ? ' · termina en …${c['number_tail']}' : ''}'
                      ' · ${documentReviewStatusText(c['status']?.toString())}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(documentReviewReasonsText(c['reasons'])),
                    Text(
                      '${_date(c['created_at']?.toString())}'
                      '${c['min_confidence'] is num ? ' · confianza mínima ${((c['min_confidence'] as num) * 100).round()} %' : ''}'
                      ' · vinculada: ${documentReviewLinkedText(c['linked'], c['linked_count'])}',
                      style: const TextStyle(fontSize: 13, color: Color(0xFF475569)),
                    ),
                    if (documentReviewEffectText(c).isNotEmpty)
                      Text(documentReviewEffectText(c),
                          style: const TextStyle(fontSize: 13, color: Color(0xFF475569))),
                    if (c['status'] == 'pending' || c['status'] == 'rejected' || _driver(c) != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Wrap(spacing: 8, runSpacing: 6, children: [
                          if (_driver(c) != null && widget.onOpenDriver != null)
                            OutlinedButton.icon(
                              key: ValueKey('document-review-open-${c['id']}'),
                              onPressed: () => widget.onOpenDriver!(_driver(c)!),
                              icon: const Icon(Icons.open_in_new_rounded, size: 17),
                              label: const Text('Ver ficha'),
                            ),
                          if (widget.canEdit && c['status'] == 'pending')
                            OutlinedButton(
                              key: ValueKey('document-review-reject-${c['id']}'),
                              onPressed: _busy
                                  ? null
                                  : () => _resolve(c, 'rejected',
                                      '¿Rechazar este documento? Si el caso era por número repetido, el conductor sigue sin poder ponerse en línea.'),
                              child: const Text('Rechazar'),
                            ),
                          if (widget.canEdit && (c['status'] == 'pending' || c['status'] == 'rejected')) ...[
                          FilledButton(
                            key: ValueKey('document-review-approve-${c['id']}'),
                            onPressed: _busy
                                ? null
                                : () => _resolve(c, 'approved',
                                    '¿Aprobar este documento? El conductor podrá ponerse en línea.'),
                            child: const Text('Está bien'),
                          ),
                          OutlinedButton(
                            key: ValueKey('document-review-same-${c['id']}'),
                            onPressed: _busy
                                ? null
                                : () => _resolve(c, 'same_person',
                                    '¿Confirmas que es la misma persona con dos cuentas? El conductor podrá ponerse en línea.'),
                            child: const Text('Es la misma persona'),
                          ),
                          ],
                        ]),
                      ),
                  ]),
                ),
            ],
            const SizedBox(height: 8),
            if (widget.showTools) Material(type: MaterialType.transparency, child: ExpansionTile(
              key: const ValueKey('document-review-more'),
              tilePadding: EdgeInsets.zero,
              title: const Text('Más opciones', style: TextStyle(fontWeight: FontWeight.w700)),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Lecturas este mes: ${_data['reads_this_month'] ?? 0} de ${_data['monthly_cap'] ?? 300}'
                  '${cost is num ? ' · gasto estimado US\$ ${cost.toStringAsFixed(4)}' : ''}'
                  ' · Lecturas en espera: $pendingReads'
                  ' · Casos: ${counts.values.fold<num>(0, (a, b) => a + (b is num ? b : 0)).toInt()}',
                  key: const ValueKey('document-review-usage'),
                ),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  OutlinedButton.icon(
                    key: const ValueKey('document-review-drain'),
                    onPressed: _busy || !widget.canEdit ? null : () => _runAction('No se pudo leer', _drainPending,
                        (r) => 'Se leyeron ${r['read']} de ${r['processed']} documentos en espera.'),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Leer pendientes ahora'),
                  ),
                  OutlinedButton.icon(
                    key: const ValueKey('document-review-backfill'),
                    onPressed: _busy || !widget.canEdit ? null : () => _runAction('No se pudo preparar',
                        widget.backfill ?? () => _rpcAction('admin_document_review_backfill_v1'),
                        (r) => 'Quedaron ${r['queued']} documentos guardados en espera de lectura.'),
                    icon: const Icon(Icons.history_rounded),
                    label: const Text('Leer los carnés ya guardados'),
                  ),
                  OutlinedButton.icon(
                    key: const ValueKey('document-review-scan'),
                    onPressed: _busy || !widget.canEdit ? null : () => _runAction('No se pudo buscar',
                        widget.scanTyped ?? () => _rpcAction('admin_document_review_scan_typed_v1'),
                        (r) => 'Se crearon ${r['created']} casos por números ya tecleados repetidos.'),
                    icon: const Icon(Icons.manage_search_rounded),
                    label: const Text('Buscar números repetidos ya tecleados'),
                  ),
                ]),
                if (_message != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(_message!, key: const ValueKey('document-review-message')),
                  ),
                const SizedBox(height: 8),
              ],
            )),
          ],
        ],
      ),
    );
  }
}
