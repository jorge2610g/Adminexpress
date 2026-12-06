import 'package:flutter/material.dart';

import 'core/admin_friendly_error.dart';
import 'core/supabase_client.dart';

typedef FacePilotResultsLoader = Future<Map<String, dynamic>> Function();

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
  const AdminFacePilotResultsCard({super.key, this.loader});

  final FacePilotResultsLoader? loader;

  @override
  State<AdminFacePilotResultsCard> createState() => _AdminFacePilotResultsCardState();
}

class _AdminFacePilotResultsCardState extends State<AdminFacePilotResultsCard> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _data = const {};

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
            const Text('Cada prueba gasta 2 llamadas. No se guardan fotos.'),
            const SizedBox(height: 8),
            if (results.isEmpty)
              const Text('Todavía no hay pruebas.')
            else
              for (final r in results)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '${_date(r['created_at']?.toString())} · ${r['who']} · '
                    'persona real: ${r['liveness_live'] == null ? 'sin dato' : (r['liveness_live'] == true ? 'sí' : 'no')} · '
                    'parecido: ${r['similarity_score'] is num ? '${((r['similarity_score'] as num) * 100).toStringAsFixed(1)} %' : 'sin dato'} · '
                    '${facePilotDecisionText(r['decision']?.toString())}'
                    '${r['error'] != null ? ' · error ${r['error']}' : ''}',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
          ],
        ],
      ),
    );
  }
}
