import 'package:flutter/material.dart';

import 'admin_config_pages.dart' show AdminSettingsRpc;
import 'admin_csv_download.dart';
import 'admin_module_ui.dart';
import 'core/admin_friendly_labels.dart';
import 'core/admin_zone_clock.dart';
import 'core/supabase_client.dart';

/// Reportes · Quién hizo qué: acciones de Producción y Prueba en una sola lista, cada una marcada.
/// El servidor solo la entrega al administrador central.
class AdminAuditTrailPage extends StatefulWidget {
  final bool includePreview;
  final bool includeProduction;
  final AdminSettingsRpc? rpc;

  /// La ciudad elegida arriba, para la cabecera.
  final String zoneName;
  const AdminAuditTrailPage(
      {super.key, required this.includePreview, required this.includeProduction, this.rpc, this.zoneName = ''});

  @override
  State<AdminAuditTrailPage> createState() => _AdminAuditTrailPageState();
}

class _AdminAuditTrailPageState extends State<AdminAuditTrailPage> {
  List<Map<String, dynamic>>? rows;
  /// `null`: no se pudo saber quién es operador.
  Set<String>? operators;
  Object? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<dynamic> _rpc(String name, [Map<String, dynamic>? params]) async =>
      widget.rpc != null ? widget.rpc!(name, params) : supabase.rpc(name, params: params);

  Future<void> _load() async {
    final channels = [if (widget.includeProduction) 'production', if (widget.includePreview) 'preview'];
    try {
      final results = await Future.wait(channels.map((channel) =>
          _rpc('admin_audit_list_v2', {'p_channel': channel, 'p_limit': 200})));
      final found = <Map<String, dynamic>>[];
      for (var i = 0; i < channels.length; i++) {
        final result = results[i];
        if (result is! List) throw StateError('Respuesta de auditoría no válida');
        for (final raw in result.whereType<Map>()) {
          found.add({...Map<String, dynamic>.from(raw), 'source_channel': channels[i]});
        }
      }
      DateTime at(Map<String, dynamic> r) => DateTime.tryParse('${r['created_at']}') ?? DateTime(0);
      found.sort((a, b) => at(b).compareTo(at(a)));
      // Solo sirve para separar las pestañas; si falla, no se muestran.
      Set<String>? ops;
      try {
        final access = await _rpc('admin_panel_access_list');
        ops = {
          for (final r in (access as List? ?? const []).whereType<Map>())
            if (r['access_role'] == 'operator') '${r['user_id']}',
        };
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        rows = found.take(300).toList();
        operators = ops;
        error = null;
      });
    } catch (e) {
      if (mounted) setState(() => error = e);
    }
  }

  static bool _automatic(Map<String, dynamic> r) =>
      '${r['admin_name'] ?? ''}'.trim().isEmpty && r['details'] is Map && (r['details'] as Map)['source'] == 'auto_approval';

  bool _operator(Map<String, dynamic> r) => operators?.contains('${r['admin_user_id']}') == true;

  String _who(Map<String, dynamic> r) {
    final name = '${r['admin_name'] ?? ''}'.trim();
    if (_automatic(r)) return 'Aprobación automática';
    return name.isEmpty ? 'Administrador' : name;
  }

  String _title(Map<String, dynamic> r) => friendlyAudit('${r['action'] ?? ''}', '${r['entity_type'] ?? ''}');

  String _when(Object? raw) {
    final at = zoneParse(raw);
    if (at == null) return '—';
    final now = zoneNow();
    String two(int n) => '$n'.padLeft(2, '0');
    final days = DateTime.utc(now.year, now.month, now.day).difference(DateTime.utc(at.year, at.month, at.day)).inDays;
    final day = days == 0 ? 'Hoy' : days == 1 ? 'Ayer' : '${two(at.day)}/${two(at.month)}/${at.year}';
    return '$day ${two(at.hour)}:${two(at.minute)}';
  }

  /// La lista que se ve, en CSV.
  String _csv() {
    String cell(Object? v) {
      final text = '${v ?? ''}'.replaceAll('"', '""');
      return text.startsWith(RegExp(r'[=@+-]')) ? '"\'$text"' : '"$text"';
    }

    return [
      ['Fecha', 'Persona', 'Acción', 'Entorno'],
      for (final r in rows ?? const <Map<String, dynamic>>[])
        [_when(r['created_at']), _who(r), _title(r), r['source_channel'] == 'preview' ? 'Prueba' : 'Producción'],
    ].map((line) => line.map(cell).join(',')).join('\n');
  }

  @override
  Widget build(BuildContext context) => AdminModulePage(
        summary: widget.zoneName,
        actions: [
          OutlinedButton.icon(
            onPressed: rows == null
                ? null
                : () => adminDownloadTextFile('acciones-${DateTime.now().toIso8601String().split('T').first}.csv', _csv()),
            icon: const Icon(Icons.download_rounded, size: 18),
            label: const Text('Exportar'),
          ),
        ],
        onRefresh: _load,
        children: [
          if (error != null)
            Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: _load, child: const Text('Reintentar'))),
          AdminBoard<Map<String, dynamic>>(
            rows: rows,
            error: error,
            searchHint: 'Buscar persona o acción',
            searchText: (r) => '${_who(r)} ${_title(r)}',
            tabs: [
              AdminBoardTab('todo', 'Todo', (_) => true),
              if (operators != null) ...[
                AdminBoardTab('admin', 'Administrador', (r) => !_automatic(r) && !_operator(r)),
                AdminBoardTab('oper', 'Operadores', _operator),
              ],
              AdminBoardTab('auto', 'Sistema', _automatic),
            ],
            empty: 'Sin acciones.',
            emptyIcon: Icons.history_rounded,
            row: (context, r) {
              final test = r['source_channel'] == 'preview';
              return AdminRow(
                icon: test ? Icons.science_rounded : Icons.history_rounded,
                color: test ? const Color(0xFFB54708) : const Color(0xFF2563EB),
                title: _title(r),
                subtitle: '${_who(r)}${test ? ' · Prueba' : ''}',
                value: Text(_when(r['created_at']), style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
              );
            },
          ),
        ],
      );
}
