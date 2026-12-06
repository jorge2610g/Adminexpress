import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException;

import 'core/admin_friendly_error.dart';
import 'core/supabase_client.dart';

typedef FacePilotResultsLoader = Future<Map<String, dynamic>> Function();
typedef FacePilotCandidatesLoader = Future<List<Map<String, dynamic>>> Function();
typedef FacePilotStoredRunner = Future<Map<String, dynamic>> Function(String driverId);

/// Aviso del recorte automático del carnet (vacío si no aplica).
String facePilotCropText(Map<String, dynamic> r) {
  if (r['document_face_found'] == false) return ' · no se encontró cara en el carnet';
  if (r['document_auto_cropped'] == true) return ' · carnet recortado automáticamente';
  return '';
}

String facePilotKindText(String? kind) =>
    kind == 'stored_document_vs_profile'
        ? 'carnet guardado vs foto de perfil'
        : 'selfie vs carnet';

/// Frase simple del resultado de la prueba con fotos guardadas.
String facePilotStoredMessage(Map<String, dynamic> r) {
  if (r['ok'] != true) return (r['message'] ?? 'No se pudo completar la prueba.').toString();
  if (r['no_face_detected'] == true) {
    return 'No se detectó cara en una de las fotos guardadas (probablemente el carnet, porque la cara es pequeña).';
  }
  final p = r['similarity_percent'];
  return p is num ? 'Coincidencia: ${p.toStringAsFixed(1)} %' : 'Sin dato de coincidencia.';
}

String facePilotDecisionText(String? decision) {
  switch (decision) {
    case 'pass':
      return 'Aprobaría';
    case 'fail':
      return 'No aprobaría';
    case 'manual_review':
      return 'Revisión manual';
  }
  return '—';
}

/// Resultados del piloto de verificación facial y gasto mensual de llamadas.
/// Sin imágenes: solo puntuaciones y decisión sugerida.
class AdminFacePilotResultsCard extends StatefulWidget {
  const AdminFacePilotResultsCard({
    super.key,
    this.loader,
    this.candidatesLoader,
    this.storedRunner,
  });

  final FacePilotResultsLoader? loader;
  final FacePilotCandidatesLoader? candidatesLoader;
  final FacePilotStoredRunner? storedRunner;

  @override
  State<AdminFacePilotResultsCard> createState() => _AdminFacePilotResultsCardState();
}

class _AdminFacePilotResultsCardState extends State<AdminFacePilotResultsCard> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _data = const {};
  List<Map<String, dynamic>> _candidates = const [];
  String? _selected;
  bool _running = false;
  String? _storedMessage;

  Future<void> _loadCandidates() async {
    try {
      final custom = widget.candidatesLoader;
      final list = custom != null
          ? await custom()
          : ((await supabase.rpc('admin_face_pilot_stored_candidates_v1')) as List? ?? const [])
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

  Future<void> _runStored() async {
    final id = _selected;
    if (id == null || _running) return;
    setState(() {
      _running = true;
      _storedMessage = null;
    });
    String msg;
    try {
      final custom = widget.storedRunner;
      Map<String, dynamic> r;
      if (custom != null) {
        r = await custom(id);
      } else {
        try {
          final res = await supabase.functions.invoke('luxand-stored-photos-check', body: {'driver_id': id});
          r = res.data is Map ? Map<String, dynamic>.from(res.data as Map) : <String, dynamic>{};
        } on FunctionException catch (e) {
          r = e.details is Map ? Map<String, dynamic>.from(e.details as Map) : <String, dynamic>{};
        }
      }
      msg = facePilotStoredMessage(r);
    } catch (e) {
      msg = 'No se pudo completar la prueba: ${friendlyError(e)}';
    }
    if (!mounted) return;
    setState(() {
      _running = false;
      _storedMessage = msg;
    });
    await _load();
  }

  @override
  void initState() {
    super.initState();
    _load();
    _loadCandidates();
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
              (await supabase.rpc('admin_face_pilot_results_v1', params: {'p_limit': 50})) as Map);
      if (!mounted) return;
      setState(() => _data = raw);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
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
    final used = _data['calls_this_month'] ?? 0;
    final cap = _data['monthly_cap'] ?? 90;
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
              child: Text('Piloto de verificación facial: resultados',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            ),
            IconButton(
              tooltip: 'Actualizar',
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ]),
          if (_loading && _data.isEmpty)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            Text('No se pudieron cargar los resultados: $_error')
          else ...[
            Text('Llamadas usadas este mes: $used de $cap',
                key: const ValueKey('face-pilot-usage'),
                style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            const Text(
                'Selfie vs carnet gasta 2 llamadas; comparar fotos guardadas gasta 1. No se guardan fotos.'),
            const SizedBox(height: 8),
            if (_candidates.isNotEmpty) ...[
              Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                DropdownButton<String>(
                  key: const ValueKey('face-pilot-stored-driver'),
                  value: _selected,
                  items: [
                    for (final c in _candidates)
                      DropdownMenuItem(value: c['driver_id']?.toString(), child: Text('${c['who']}')),
                  ],
                  onChanged: _running ? null : (v) => setState(() => _selected = v),
                ),
                FilledButton.icon(
                  key: const ValueKey('face-pilot-stored-run'),
                  onPressed: _running ? null : _runStored,
                  icon: const Icon(Icons.compare_rounded),
                  label: Text(_running ? 'Comparando…' : 'Comparar fotos guardadas (1 llamada)'),
                ),
              ]),
              if (_storedMessage != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(_storedMessage!, key: const ValueKey('face-pilot-stored-message')),
                ),
              const SizedBox(height: 8),
            ],
            if (results.isEmpty)
              const Text('Todavía no hay pruebas.')
            else
              for (final r in results)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    r['test_kind'] == 'stored_document_vs_profile'
                        ? '${_date(r['created_at']?.toString())} · ${r['who']} · ${facePilotKindText(r['test_kind']?.toString())} · '
                            '${r['error'] == 'no_face_detected' ? 'no se detectó cara en una de las fotos (probablemente el carnet)' : 'parecido: ${r['similarity_score'] is num ? '${((r['similarity_score'] as num) * 100).toStringAsFixed(1)} %' : 'sin dato'}'}'
                            '${r['error'] != null && r['error'] != 'no_face_detected' ? ' · error ${r['error']}' : ''}${facePilotCropText(r)} · solo medición'
                        : '${_date(r['created_at']?.toString())} · ${r['who']} · '
                    'persona real: ${r['liveness_live'] == null ? 'sin dato' : (r['liveness_live'] == true ? 'sí' : 'no')} · '
                    'parecido: ${r['similarity_score'] is num ? '${((r['similarity_score'] as num) * 100).toStringAsFixed(1)} %' : 'sin dato'} · '
                    '${facePilotDecisionText(r['decision']?.toString())}'
                    '${r['error'] != null ? ' · error ${r['error']}' : ''}${facePilotCropText(r)}',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
          ],
        ],
      ),
    );
  }
}
