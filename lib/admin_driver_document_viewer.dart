import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'core/supabase_client.dart';

/// Resuelve un enlace temporal para un archivo del bucket driver-onboarding.
typedef AdminDocumentUrlResolver = Future<String> Function(String path);

Future<String> _signedAdminDocumentUrl(String path) {
  return supabase.storage.from('driver-onboarding').createSignedUrl(path, 300);
}

/// Solo las imágenes se previsualizan; lo demás (PDF) se abre con el visor.
bool isAdminDocumentImagePath(String? path) {
  final lower = (path ?? '').toLowerCase().split('?').first;
  return lower.endsWith('.jpg') ||
      lower.endsWith('.jpeg') ||
      lower.endsWith('.png') ||
      lower.endsWith('.webp') ||
      lower.endsWith('.gif') ||
      lower.endsWith('.heic');
}

/// Cuenta de documentos por estado: Aprobado, Pendiente, Rechazado, Vencido.
class AdminDocumentCounters extends StatelessWidget {
  /// Estados ya traducidos, uno por documento.
  final List<String> labels;

  const AdminDocumentCounters({super.key, required this.labels});

  static const _tones = <String, (Color, Color)>{
    'Aprobado': (Color(0xFFE7F6EC), Color(0xFF067647)),
    'Pendiente': (Color(0xFFFFF4E5), Color(0xFFB54708)),
    'Rechazado': (Color(0xFFFDECEA), Color(0xFFB42318)),
    'Vencido': (Color(0xFFEEF1F5), Color(0xFF475467)),
  };

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final entry in _tones.entries)
          Builder(builder: (context) {
            final n = labels.where((l) => l == entry.key).length;
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: entry.value.$1,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$n ${entry.key.toLowerCase()}${n == 1 ? '' : 's'}',
                style: TextStyle(
                  color: entry.value.$2,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            );
          }),
      ],
    );
  }
}

/// Miniatura de un archivo; al tocarla se abre en el visor.
class AdminDocumentThumbnail extends StatefulWidget {
  final String path;
  final double size;

  /// Alto, si no es cuadrada.
  final double? height;
  final VoidCallback? onTap;
  final AdminDocumentUrlResolver? resolver;
  final String tooltip;

  const AdminDocumentThumbnail({
    super.key,
    required this.path,
    this.size = 44,
    this.height,
    this.onTap,
    this.resolver,
    this.tooltip = 'Ver documento',
  });

  @override
  State<AdminDocumentThumbnail> createState() => _AdminDocumentThumbnailState();
}

class _AdminDocumentThumbnailState extends State<AdminDocumentThumbnail> {
  Future<String>? _url;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AdminDocumentThumbnail old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) _load();
  }

  void _load() {
    _url = isAdminDocumentImagePath(widget.path)
        ? (widget.resolver ?? _signedAdminDocumentUrl)(widget.path)
        : null;
  }

  @override
  Widget build(BuildContext context) {
    const muted = Color(0xFF64748B);
    Widget inner;
    if (!isAdminDocumentImagePath(widget.path)) {
      inner = const Icon(Icons.insert_drive_file_outlined, color: muted);
    } else {
      inner = FutureBuilder<String>(
        future: _url,
        builder: (context, snap) {
          if (snap.hasError) {
            return const Icon(Icons.broken_image_outlined, color: muted);
          }
          if (!snap.hasData) {
            return const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            );
          }
          return Image.network(
            snap.data!,
            width: widget.size,
            height: widget.height ?? widget.size,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) =>
                const Icon(Icons.broken_image_outlined, color: muted),
          );
        },
      );
    }
    return Tooltip(
      message: widget.tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: widget.onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: widget.size,
            height: widget.height ?? widget.size,
            alignment: Alignment.center,
            color: const Color(0xFFE2E8F0),
            child: inner,
          ),
        ),
      ),
    );
  }
}

/// Visor oscuro con zoom. Sirve en un panel lateral o dentro de un diálogo.
class AdminDocumentViewer extends StatefulWidget {
  final String? path;
  final String title;
  final VoidCallback? onClose;
  final AdminDocumentUrlResolver? resolver;

  const AdminDocumentViewer({
    super.key,
    required this.path,
    required this.title,
    this.onClose,
    this.resolver,
  });

  @override
  State<AdminDocumentViewer> createState() => _AdminDocumentViewerState();
}

class _AdminDocumentViewerState extends State<AdminDocumentViewer> {
  final TransformationController _zoom = TransformationController();
  Future<String>? _url;
  double _scale = 1;

  @override
  void initState() {
    super.initState();
    _zoom.addListener(() {
      final next = _zoom.value.getMaxScaleOnAxis();
      if ((next - _scale).abs() > .01 && mounted) setState(() => _scale = next);
    });
    _load();
  }

  @override
  void didUpdateWidget(covariant AdminDocumentViewer old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) _load();
  }

  @override
  void dispose() {
    _zoom.dispose();
    super.dispose();
  }

  void _load() {
    final path = widget.path;
    _zoom.value = Matrix4.identity();
    _url = path == null || path.isEmpty
        ? null
        : (widget.resolver ?? _signedAdminDocumentUrl)(path);
  }

  void _zoomBy(double factor) {
    final target = (_scale * factor).clamp(1.0, 5.0);
    _zoom.value = Matrix4.diagonal3Values(target, target, 1);
  }

  Future<void> _openExternal() async {
    try {
      final url = await _url;
      if (url == null) return;
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo abrir el archivo.')),
      );
    }
  }

  Widget _message(IconData icon, String text, {Widget? action}) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white70, size: 40),
          const SizedBox(height: 8),
          Text(text,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70)),
          if (action != null) ...[const SizedBox(height: 12), action],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final path = widget.path;
    final has = path != null && path.isNotEmpty;
    final image = has && isAdminDocumentImagePath(path);
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF111827),
        borderRadius: BorderRadius.circular(14),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (image) ...[
                  IconButton(
                    tooltip: 'Alejar',
                    onPressed: _scale > 1.01 ? () => _zoomBy(1 / 1.5) : null,
                    icon: const Icon(Icons.remove_rounded, color: Colors.white),
                  ),
                  Text(
                    '${(_scale * 100).round()}%',
                    style: const TextStyle(color: Colors.white),
                  ),
                  IconButton(
                    tooltip: 'Acercar',
                    onPressed: _scale < 4.99 ? () => _zoomBy(1.5) : null,
                    icon: const Icon(Icons.add_rounded, color: Colors.white),
                  ),
                ],
                if (widget.onClose != null)
                  IconButton(
                    tooltip: 'Cerrar vista previa',
                    onPressed: widget.onClose,
                    icon: const Icon(Icons.close, color: Colors.white),
                  ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFF374151)),
          Expanded(
            child: !has
                ? _message(Icons.image_outlined, 'Elige un documento para verlo.')
                : !image
                    ? _message(
                        Icons.insert_drive_file_outlined,
                        'Este archivo no es una imagen.',
                        action: FilledButton(
                          onPressed: _openExternal,
                          child: const Text('Abrir archivo'),
                        ),
                      )
                    : FutureBuilder<String>(
                        key: ValueKey(path),
                        future: _url,
                        builder: (context, snap) {
                          if (snap.hasError) {
                            return _message(Icons.broken_image_outlined,
                                'No fue posible mostrar la imagen.');
                          }
                          if (!snap.hasData) {
                            return const Center(
                              child: CircularProgressIndicator(
                                color: Colors.white,
                              ),
                            );
                          }
                          return ClipRect(
                            child: InteractiveViewer(
                              transformationController: _zoom,
                              minScale: 1,
                              maxScale: 5,
                              child: Center(
                                child: Image.network(
                                  snap.data!,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, __, ___) => _message(
                                    Icons.broken_image_outlined,
                                    'No fue posible mostrar la imagen.',
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
