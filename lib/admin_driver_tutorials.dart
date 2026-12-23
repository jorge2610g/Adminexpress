import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/admin_friendly_error.dart';
import 'core/supabase_client.dart';

const Map<String, String> tutorialCategoryLabels = <String, String>{
  'primeros_pasos': 'Primeros pasos',
  'viajes': 'Viajes',
  'billetera': 'Billetera',
  'seguridad': 'Seguridad',
  'general': 'General',
};

/// «2:40» o «1:05:10» a segundos. Vacío = sin duración (null). Inválido = -1.
int? parseTutorialDuration(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;
  final parts = text.split(':');
  if (parts.length < 2 || parts.length > 3) return -1;
  final nums = parts.map(int.tryParse).toList();
  if (nums.any((n) => n == null || n < 0)) return -1;
  if (nums.length == 2) {
    if (nums[1]! > 59) return -1;
    return nums[0]! * 60 + nums[1]!;
  }
  if (nums[1]! > 59 || nums[2]! > 59) return -1;
  return nums[0]! * 3600 + nums[1]! * 60 + nums[2]!;
}

String formatTutorialSeconds(int? seconds) {
  if (seconds == null || seconds < 0) return '';
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  final s = (seconds % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s';
}

/// Un paso por línea; ignora líneas vacías.
List<String> tutorialStepsFromText(String text) => text
    .split('\n')
    .map((l) => l.trim())
    .where((l) => l.isNotEmpty)
    .toList();

/// «Todas las zonas» o los nombres de las zonas elegidas.
String tutorialZonesLabel(List<String> zoneIds, List<Map<String, dynamic>> zones) {
  if (zoneIds.isEmpty) return 'Todas las zonas';
  final names = <String>[
    for (final id in zoneIds)
      zones
              .where((z) => '${z['id']}' == id)
              .map((z) => '${z['name'] ?? z['city'] ?? ''}')
              .firstOrNull ??
          'Zona',
  ];
  return names.join(', ');
}

String _extOf(String name, {required String fallback}) {
  final i = name.lastIndexOf('.');
  if (i < 0 || i == name.length - 1) return fallback;
  return name.substring(i + 1).toLowerCase();
}

String _videoContentType(String ext) => switch (ext) {
      'webm' => 'video/webm',
      'mov' => 'video/quicktime',
      _ => 'video/mp4',
    };

String _imageContentType(String ext) => switch (ext) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };

const int tutorialMaxVideoBytes = 200 * 1024 * 1024;

/// Tutoriales en video para los conductores. Solo el super administrador los
/// sube; cada conductor ve los de su zona (o los marcados para todas).
class AdminDriverTutorialsPage extends StatefulWidget {
  const AdminDriverTutorialsPage({super.key});

  @override
  State<AdminDriverTutorialsPage> createState() =>
      _AdminDriverTutorialsPageState();
}

class _AdminDriverTutorialsPageState extends State<AdminDriverTutorialsPage> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _tutorials = const [];
  List<Map<String, dynamic>> _zones = const [];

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
      final data = await supabase.rpc('admin_driver_tutorials_v1');
      final map = data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
      List<Map<String, dynamic>> rows(Object? v) => v is List
          ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : <Map<String, dynamic>>[];
      if (!mounted) return;
      setState(() {
        _tutorials = rows(map['tutorials']);
        _zones = rows(map['zones']);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = friendlyError(e);
        _loading = false;
      });
    }
  }

  void _toast(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _edit([Map<String, dynamic>? tutorial]) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _TutorialFormDialog(tutorial: tutorial, zones: _zones),
    );
    if (saved == true) {
      _toast('Tutorial guardado.');
      await _load();
    }
  }

  Future<void> _togglePublished(Map<String, dynamic> t) async {
    try {
      await supabase.rpc('admin_save_driver_tutorial_v1', params: {
        'p_id': t['id'],
        'p_title': t['title'],
        'p_description': t['description'],
        'p_steps': (t['steps'] as List? ?? const []).map((e) => '$e').toList(),
        'p_category': t['category'],
        'p_video_path': null,
        'p_thumbnail_path': null,
        'p_duration_seconds': null,
        'p_zone_ids': (t['zone_ids'] as List? ?? const []).map((e) => '$e').toList(),
        'p_sort_order': t['sort_order'],
        'p_published': t['published'] != true,
        'p_required': t['required'] == true,
      });
      await _load();
    } catch (e) {
      _toast(friendlyError(e));
    }
  }

  Future<void> _delete(Map<String, dynamic> t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Borrar tutorial'),
        content: Text('Se borra «${t['title']}» y su video. Los conductores dejan de verlo.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Borrar')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final res = await supabase.rpc('admin_delete_driver_tutorial_v1', params: {'p_id': t['id']});
      final paths = <String>[
        if (res is Map && '${res['video_path'] ?? ''}'.isNotEmpty) '${res['video_path']}',
        if (res is Map && '${res['thumbnail_path'] ?? ''}'.isNotEmpty) '${res['thumbnail_path']}',
      ];
      if (paths.isNotEmpty) {
        try {
          await supabase.storage.from('driver-tutorials').remove(paths);
        } catch (_) {}
      }
      await _load();
    } catch (e) {
      _toast(friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_error!),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _load, child: const Text('Reintentar')),
        ]),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(children: [
          const Expanded(
            child: Text('Tutoriales para conductores',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          ),
          FilledButton.icon(
            key: const ValueKey('tutorial-new'),
            onPressed: () => _edit(),
            icon: const Icon(Icons.upload_rounded),
            label: const Text('Subir video'),
          ),
        ]),
        const SizedBox(height: 6),
        const Text(
          'Cada conductor ve los videos de su zona en la app (menú y botón «Tutoriales»). '
          'Solo el administrador principal puede subirlos.',
        ),
        const SizedBox(height: 12),
        if (_tutorials.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('Todavía no hay tutoriales. Sube el primero.')),
          ),
        for (final t in _tutorials) _row(t),
      ],
    );
  }

  Widget _row(Map<String, dynamic> t) {
    final published = t['published'] == true;
    final zoneIds = (t['zone_ids'] as List? ?? const []).map((e) => '$e').toList();
    final dur = formatTutorialSeconds((t['duration_seconds'] as num?)?.toInt());
    return Card(
      key: ValueKey('tutorial-row-${t['id']}'),
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${t['title']}', style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(
                '${tutorialCategoryLabels['${t['category']}'] ?? 'General'}'
                '${dur.isEmpty ? '' : ' · $dur'} · orden ${t['sort_order']}',
                style: const TextStyle(fontSize: 12),
              ),
              Text(tutorialZonesLabel(zoneIds, _zones), style: const TextStyle(fontSize: 12)),
              Text('${t['views'] ?? 0} lo abrieron · ${t['completed'] ?? 0} lo vieron completo',
                  style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                if (t['required'] == true) const Chip(label: Text('Obligatorio')),
                Chip(label: Text(published ? 'Publicado' : 'Oculto')),
              ]),
            ]),
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'edit') _edit(t);
              if (v == 'toggle') _togglePublished(t);
              if (v == 'delete') _delete(t);
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'edit', child: Text('Editar')),
              PopupMenuItem(value: 'toggle', child: Text(published ? 'Ocultar' : 'Publicar')),
              const PopupMenuItem(value: 'delete', child: Text('Borrar')),
            ],
          ),
        ]),
      ),
    );
  }
}

class _TutorialFormDialog extends StatefulWidget {
  const _TutorialFormDialog({required this.tutorial, required this.zones});
  final Map<String, dynamic>? tutorial;
  final List<Map<String, dynamic>> zones;

  @override
  State<_TutorialFormDialog> createState() => _TutorialFormDialogState();
}

class _TutorialFormDialogState extends State<_TutorialFormDialog> {
  final _title = TextEditingController();
  final _desc = TextEditingController();
  final _steps = TextEditingController();
  final _duration = TextEditingController();
  final _order = TextEditingController(text: '0');
  String _category = 'primeros_pasos';
  bool _published = true;
  bool _required = false;
  final Set<String> _zoneIds = <String>{};
  XFile? _video;
  int _videoBytes = 0;
  XFile? _thumb;
  bool _saving = false;
  String? _error;

  bool get _editing => widget.tutorial != null;

  @override
  void initState() {
    super.initState();
    final t = widget.tutorial;
    if (t != null) {
      _title.text = '${t['title'] ?? ''}';
      _desc.text = '${t['description'] ?? ''}';
      _steps.text = (t['steps'] as List? ?? const []).join('\n');
      _duration.text = formatTutorialSeconds((t['duration_seconds'] as num?)?.toInt());
      _order.text = '${t['sort_order'] ?? 0}';
      _category = '${t['category'] ?? 'general'}';
      _published = t['published'] != false;
      _required = t['required'] == true;
      _zoneIds.addAll((t['zone_ids'] as List? ?? const []).map((e) => '$e'));
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    _steps.dispose();
    _duration.dispose();
    _order.dispose();
    super.dispose();
  }

  Future<void> _pickVideo() async {
    final f = await ImagePicker().pickVideo(source: ImageSource.gallery);
    if (f == null) return;
    final size = await f.length();
    if (!mounted) return;
    if (size > tutorialMaxVideoBytes) {
      setState(() => _error = 'El video pesa más de 200 MB. Comprímelo y vuelve a subirlo.');
      return;
    }
    setState(() {
      _video = f;
      _videoBytes = size;
      _error = null;
    });
  }

  Future<void> _pickThumb() async {
    final f = await ImagePicker().pickImage(
        source: ImageSource.gallery, maxWidth: 1280, imageQuality: 85);
    if (f == null) return;
    setState(() => _thumb = f);
  }

  Future<String> _upload(XFile file, String folder, String contentType, String ext) async {
    final path = '$folder/${DateTime.now().microsecondsSinceEpoch}.$ext';
    final bytes = await file.readAsBytes();
    await supabase.storage.from('driver-tutorials').uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: false),
        );
    return path;
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.length < 3) {
      setState(() => _error = 'Escribe el título (al menos 3 letras).');
      return;
    }
    if (!_editing && _video == null) {
      setState(() => _error = 'Elige el video.');
      return;
    }
    final duration = parseTutorialDuration(_duration.text);
    if (duration == -1) {
      setState(() => _error = 'La duración se escribe como 2:40 (minutos:segundos).');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final uploaded = <String>[];
    try {
      String? videoPath;
      String? thumbPath;
      if (_video != null) {
        final ext = _extOf(_video!.name, fallback: 'mp4');
        videoPath = await _upload(_video!, 'videos', _videoContentType(ext), ext);
        uploaded.add(videoPath);
      }
      if (_thumb != null) {
        final ext = _extOf(_thumb!.name, fallback: 'jpg');
        thumbPath = await _upload(_thumb!, 'thumbs', _imageContentType(ext), ext);
        uploaded.add(thumbPath);
      }
      await supabase.rpc('admin_save_driver_tutorial_v1', params: {
        'p_id': widget.tutorial?['id'],
        'p_title': title,
        'p_description': _desc.text.trim(),
        'p_steps': tutorialStepsFromText(_steps.text),
        'p_category': _category,
        'p_video_path': videoPath,
        'p_thumbnail_path': thumbPath,
        'p_duration_seconds': duration,
        'p_zone_ids': _zoneIds.toList(),
        'p_sort_order': int.tryParse(_order.text.trim()) ?? 0,
        'p_published': _published,
        'p_required': _required,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (uploaded.isNotEmpty) {
        try {
          await supabase.storage.from('driver-tutorials').remove(uploaded);
        } catch (_) {}
      }
      if (mounted) {
        setState(() {
          _saving = false;
          _error = friendlyError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_editing ? 'Editar tutorial' : 'Subir tutorial'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                key: const ValueKey('tutorial-title'),
                controller: _title,
                decoration: const InputDecoration(labelText: 'Título'),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: const InputDecoration(labelText: 'Categoría'),
                items: [
                  for (final e in tutorialCategoryLabels.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) => setState(() => _category = v ?? 'general'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _desc,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Descripción (opcional)'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _steps,
                minLines: 2,
                maxLines: 6,
                decoration: const InputDecoration(
                  labelText: 'Pasos «En este video» (uno por línea, opcional)',
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: const ValueKey('tutorial-pick-video'),
                onPressed: _saving ? null : _pickVideo,
                icon: const Icon(Icons.video_file_rounded),
                label: Text(_video == null
                    ? (_editing ? 'Cambiar el video (opcional)' : 'Elegir video (MP4, hasta 200 MB)')
                    : '${_video!.name} · ${(_videoBytes / 1048576).toStringAsFixed(1)} MB'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _saving ? null : _pickThumb,
                icon: const Icon(Icons.image_rounded),
                label: Text(_thumb == null ? 'Miniatura (opcional)' : _thumb!.name),
              ),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _duration,
                    decoration: const InputDecoration(
                        labelText: 'Duración (2:40, opcional)'),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 110,
                  child: TextField(
                    controller: _order,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Orden'),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              const Text('Zonas donde se ve', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                FilterChip(
                  label: const Text('Todas las zonas'),
                  selected: _zoneIds.isEmpty,
                  onSelected: (_) => setState(_zoneIds.clear),
                ),
                for (final z in widget.zones)
                  FilterChip(
                    label: Text('${z['name'] ?? z['city']}'),
                    selected: _zoneIds.contains('${z['id']}'),
                    onSelected: (on) => setState(() {
                      on ? _zoneIds.add('${z['id']}') : _zoneIds.remove('${z['id']}');
                    }),
                  ),
              ]),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Publicado'),
                value: _published,
                onChanged: (v) => setState(() => _published = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Obligatorio'),
                subtitle: const Text(
                    'Los conductores que nunca completaron un servicio deben verlo completo para conectarse.'),
                value: _required,
                onChanged: (v) => setState(() => _required = v),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ),
              if (_saving)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: LinearProgressIndicator(),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const ValueKey('tutorial-save'),
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Subiendo…' : 'Guardar'),
        ),
      ],
    );
  }
}
