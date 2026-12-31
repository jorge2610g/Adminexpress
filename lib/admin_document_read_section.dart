import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException;

import 'core/admin_friendly_error.dart';
import 'core/supabase_client.dart';

typedef DocumentReadResultsLoader = Future<Map<String, dynamic>> Function();
typedef DocumentReadCandidatesLoader = Future<List<Map<String, dynamic>>> Function();
typedef DocumentReadRunner = Future<Map<String, dynamic>> Function(String driverId);

const _fieldLabels = <String, String>{
  'number': 'Número',
  'complement': 'Complemento',
  'surnames': 'Apellidos',
  'given_names': 'Nombres',
  'birth_date': 'Nacimiento',
  'issue_date': 'Emisión',
  'expiry_date': 'Vencimiento',
};

String documentReadCountryText(String? c) {
  switch (c) {
    case 'BO':
      return 'Bolivia';
    case 'CL':
      return 'Chile';
    case 'PA':
      return 'Panamá';
    case 'OTHER':
      return 'otro país';
  }
  return 'sin dato';
}

String documentReadTypeText(String? t) {
  switch (t) {
    case 'cedula_identidad':
      return 'cédula de identidad';
    case 'licencia_conducir':
      return 'licencia de conducir';
    case 'cedula_extranjero':
      return 'cédula de extranjero';
    case 'otro':
      return 'otro documento';
  }
  return 'sin dato';
}

String documentReadMatchText(String? m) {
  switch (m) {
    case 'coincide':
      return 'sí';
    case 'no_coincide':
      return 'no';
    case 'revisar':
      return 'revisar';
    case 'sin_tecleado':
      return 'sin dato tecleado';
  }
  return 'sin dato';
}

String documentReadExistsText(dynamic exists, dynamic count) {
  if (exists is! bool) return 'sin dato';
  if (!exists) return 'no';
  return count is num ? 'sí, en $count cuenta${count == 1 ? '' : 's'}' : 'sí';
}

/// Confianza por campo, sin mostrar ningún dato leído: «Número 95 %, Apellidos 40 %».
String documentReadConfidenceText(dynamic confidence) {
  if (confidence is! Map) return 'sin dato';
  final parts = <String>[];
  for (final e in _fieldLabels.entries) {
    final v = confidence[e.key];
    if (v is num && v > 0) parts.add('${e.value} ${(v * 100).round()} %');
  }
  return parts.isEmpty ? 'sin dato' : parts.join(', ');
}

String documentReadSummary(Map<String, dynamic> r) {
  if (r['ok'] != true) {
    return (r['message'] ?? 'No se pudo completar la lectura.').toString();
  }
  if (r['is_identity_document'] == false) {
    return 'La foto no parece un carnet o una licencia.';
  }
  final latency = r['latency_ms'];
  return '${documentReadCountryText(r['country']?.toString())} · '
      '${documentReadTypeText(r['document_type']?.toString())} · '
      'confianza: ${documentReadConfidenceText(r['confidence'])} · '
      'coincide con lo tecleado: ${documentReadMatchText(r['matches_typed']?.toString())} · '
      'número en otra cuenta: ${documentReadExistsText(r['number_exists_elsewhere'], r['other_accounts_count'])}'
      '${latency is num ? ' · ${(latency / 1000).toStringAsFixed(1)} s' : ''}';
}

/// Lectura del carnet guardado de un conductor de Prueba (Fase 1: solo medición).
/// No muestra números ni nombres leídos: solo qué tan seguro quedó cada dato y las banderas.
class AdminDocumentReadSection extends StatefulWidget {
  const AdminDocumentReadSection({
    super.key,
    this.loader,
    this.candidatesLoader,
    this.runner,
  });

  final DocumentReadResultsLoader? loader;
  final DocumentReadCandidatesLoader? candidatesLoader;
  final DocumentReadRunner? runner;

  @override
  State<AdminDocumentReadSection> createState() => _AdminDocumentReadSectionState();
}

class _AdminDocumentReadSectionState extends State<AdminDocumentReadSection> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _data = const {};
  List<Map<String, dynamic>> _candidates = const [];
  String? _selected;
  bool _running = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _load();
    _loadCandidates();
  }

  Future<void> _loadCandidates() async {
    try {
      final custom = widget.candidatesLoader;
      final list = custom != null
          ? await custom()
          : ((await supabase.rpc('admin_document_read_candidates_v1')) as List? ?? const [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
      if (!mounted) return;
      setState(() {
        _candidates = list;
        _selected = list.isEmpty ? null : list.first['driver_id']?.toString();
      });
    } catch (_) {
      // Sin candidatos no se muestra el botón.
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final custom = widget.loader;
      final raw = custom != null
          ? await custom()
          : Map<String, dynamic>.from(
              (await supabase.rpc('admin_document_read_results_v1', params: {'p_limit': 30})) as Map);
      if (!mounted) return;
      setState(() => _data = raw);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _run() async {
    final id = _selected;
    if (id == null || _running) return;
    setState(() {
      _running = true;
      _message = null;
    });
    String msg;
    try {
      final custom = widget.runner;
      Map<String, dynamic> r;
      if (custom != null) {
        r = await custom(id);
      } else {
        try {
          final res = await supabase.functions.invoke('document-read-pilot', body: {'driver_id': id});
          r = res.data is Map ? Map<String, dynamic>.from(res.data as Map) : <String, dynamic>{};
        } on FunctionException catch (e) {
          r = e.details is Map ? Map<String, dynamic>.from(e.details as Map) : <String, dynamic>{};
        }
      }
      msg = documentReadSummary(r);
    } catch (e) {
      msg = 'No se pudo completar la lectura: ${friendlyError(e)}';
    }
    if (!mounted) return;
    setState(() {
      _running = false;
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

  @override
  Widget build(BuildContext context) {
    final results = ((_data['results'] as List?) ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final used = _data['reads_this_month'] ?? 0;
    final cap = _data['monthly_cap'] ?? 150;
    final cost = _data['cost_this_month_usd'];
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
            const Expanded(
              child: Text('Piloto de lectura del carnet',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            ),
            IconButton(
              tooltip: 'Actualizar',
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ]),
          const Text(
              'Solo medición: lee el carnet guardado de un conductor de Prueba. No cambia ningún registro ni aprobación, y no muestra números ni nombres.'),
          const SizedBox(height: 8),
          if (_loading && _data.isEmpty)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            Text('No se pudieron cargar los resultados: $_error')
          else ...[
            Text(
                'Lecturas este mes: $used de $cap'
                '${cost is num ? ' · costo estimado US\$ ${cost.toStringAsFixed(4)}' : ''}',
                key: const ValueKey('document-read-usage'),
                style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            if (_candidates.isNotEmpty) ...[
              Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                DropdownButton<String>(
                  key: const ValueKey('document-read-driver'),
                  value: _selected,
                  items: [
                    for (final c in _candidates)
                      DropdownMenuItem(value: c['driver_id']?.toString(), child: Text('${c['who']}')),
                  ],
                  onChanged: _running ? null : (v) => setState(() => _selected = v),
                ),
                FilledButton.icon(
                  key: const ValueKey('document-read-run'),
                  onPressed: _running ? null : _run,
                  icon: const Icon(Icons.badge_outlined),
                  label: Text(_running ? 'Leyendo…' : 'Leer carnet guardado (1 lectura)'),
                ),
              ]),
              if (_message != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(_message!, key: const ValueKey('document-read-message')),
                ),
              const SizedBox(height: 8),
            ],
            if (results.isEmpty)
              const Text('Todavía no hay lecturas.')
            else
              for (final r in results)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    r['status'] == 'error'
                        ? '${_date(r['created_at']?.toString())} · ${r['who']} · error ${r['error']}'
                        : '${_date(r['created_at']?.toString())} · ${r['who']} · '
                            '${documentReadCountryText(r['country']?.toString())} · '
                            '${documentReadTypeText(r['document_type']?.toString())} · '
                            'confianza: ${documentReadConfidenceText(r['field_confidence'])} · '
                            'coincide: ${documentReadMatchText(r['matches_typed']?.toString())} · '
                            'otra cuenta: ${documentReadExistsText(r['number_exists_elsewhere'], r['other_accounts_count'])}',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
          ],
        ],
      ),
    );
  }
}
