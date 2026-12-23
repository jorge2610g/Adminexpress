import 'dart:async';

import 'package:flutter/material.dart';

import 'core/app_update_web.dart' if (dart.library.io) 'core/app_update_io.dart' as app;
import 'core/supabase_client.dart';

class AppRelease {
  final int build;
  final String version, path, sha256, notes;
  final int size;
  const AppRelease({required this.build, required this.version, required this.path, required this.sha256, required this.size, this.notes = ''});

  static AppRelease? parse(Object? value) {
    if (value is! Map) return null;
    final build = value['build'], path = value['path'], sha = value['sha256'];
    if (build is! num || path is! String || sha is! String) return null;
    return AppRelease(
      build: build.toInt(),
      version: '${value['version'] ?? ''}',
      path: path,
      sha256: sha,
      size: (value['size_bytes'] as num?)?.toInt() ?? 0,
      notes: '${value['notes'] ?? ''}'.trim(),
    );
  }

  String get sizeLabel => size > 0 ? '${(size / 1048576).round()} MB' : '';
}

/// Actualizaciones de Express Admin fuera de Google Play: busca la última versión publicada,
/// la descarga y abre el instalador de Android. En la web no hace nada.
class AdminUpdater extends ChangeNotifier {
  AdminUpdater({
    bool? supported,
    Future<int> Function()? installedBuild,
    Future<Object?> Function()? fetchLatest,
    Future<String> Function(AppRelease, void Function(double))? download,
    Future<void> Function(String)? install,
  })  : supported = supported ?? app.appUpdateSupported,
        _installedBuild = installedBuild ?? app.installedAppBuild,
        _fetchLatest = fetchLatest ?? (() => supabase.rpc('admin_app_latest_v1')),
        _download = download ?? _downloadSigned,
        _install = install ?? app.installApp;

  static Future<String> _downloadSigned(AppRelease release, void Function(double) onProgress) async {
    final url = await supabase.storage.from('admin-app').createSignedUrl(release.path, 3600);
    return app.downloadApp(Uri.parse(url), sha256: release.sha256, size: release.size, onProgress: onProgress);
  }

  final bool supported;
  final Future<int> Function() _installedBuild;
  final Future<Object?> Function() _fetchLatest;
  final Future<String> Function(AppRelease, void Function(double)) _download;
  final Future<void> Function(String) _install;

  AppRelease? available;
  bool checking = false, downloading = false;
  double progress = 0;
  String? error;

  /// Versión para la que ya se abrió la ventana: se ofrece sola una vez por sesión.
  int askedBuild = 0;

  /// Devuelve false si no se pudo consultar.
  Future<bool> check() async {
    if (!supported || checking || downloading) return true;
    checking = true;
    notifyListeners();
    var ok = true;
    try {
      final latest = AppRelease.parse(await _fetchLatest());
      final installed = await _installedBuild();
      available = latest != null && installed > 0 && latest.build > installed ? latest : null;
    } catch (_) {
      ok = false;
    }
    checking = false;
    notifyListeners();
    return ok;
  }

  Future<void> update() async {
    final release = available;
    if (release == null || downloading) return;
    downloading = true;
    progress = 0;
    error = null;
    notifyListeners();
    try {
      final path = await _download(release, (value) {
        // Solo avisa cuando cambia el número que se ve.
        final changed = (value * 100).floor() != (progress * 100).floor();
        progress = value;
        if (changed) notifyListeners();
      });
      await _install(path);
    } catch (_) {
      error = 'No se pudo descargar la actualización. Revisa tu conexión e intenta de nuevo.';
    }
    downloading = false;
    notifyListeners();
  }
}

final adminUpdater = AdminUpdater();

Future<void> showAdminUpdateDialog(BuildContext context, [AdminUpdater? updater]) => showDialog<void>(
      context: context,
      builder: (_) => _UpdateDialog(updater ?? adminUpdater),
    );

class _UpdateDialog extends StatelessWidget {
  final AdminUpdater updater;
  const _UpdateDialog(this.updater);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: updater,
        builder: (context, _) {
          final release = updater.available;
          if (release == null) {
            return AlertDialog(
              title: const Text('Estás al día'),
              content: const Text('Ya tienes la última versión de Express Admin.'),
              actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar'))],
            );
          }
          return AlertDialog(
            icon: const Icon(Icons.system_update_rounded, size: 34, color: Color(0xFF2563EB)),
            title: const Text('Actualización disponible', textAlign: TextAlign.center),
            content: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(['Express Admin ${release.version}', if (release.sizeLabel.isNotEmpty) release.sizeLabel].join(' · '),
                    textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800)),
                if (release.notes.isNotEmpty) ...[const SizedBox(height: 10), Text(release.notes)],
                const SizedBox(height: 12),
                if (updater.downloading) ...[
                  LinearProgressIndicator(value: updater.progress > 0 ? updater.progress : null, minHeight: 8, borderRadius: BorderRadius.circular(8)),
                  const SizedBox(height: 6),
                  Text('Descargando… ${(updater.progress * 100).floor()} %', textAlign: TextAlign.center),
                ] else
                  Text(
                    updater.error ?? 'Se descarga aquí mismo. Si Android lo pide, permite instalar apps desde Express Admin y toca «Instalar».',
                    style: TextStyle(fontSize: 13, color: updater.error == null ? const Color(0xFF667085) : const Color(0xFFB42318)),
                  ),
              ]),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: Text(updater.downloading ? 'Ocultar' : 'Más tarde')),
              FilledButton(onPressed: updater.downloading ? null : updater.update, child: const Text('Actualizar')),
            ],
          );
        },
      );
}

/// Franja sobre el panel mientras haya una versión nueva. También busca al abrir, al volver a la app y cada media hora.
class AdminUpdateBanner extends StatefulWidget {
  final AdminUpdater? updater;
  const AdminUpdateBanner({super.key, this.updater});

  @override
  State<AdminUpdateBanner> createState() => _AdminUpdateBannerState();
}

class _AdminUpdateBannerState extends State<AdminUpdateBanner> with WidgetsBindingObserver {
  Timer? _timer;
  AdminUpdater get updater => widget.updater ?? adminUpdater;

  @override
  void initState() {
    super.initState();
    if (!updater.supported) return;
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(minutes: 30), (_) => _check());
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    await updater.check();
    final release = updater.available;
    if (!mounted || release == null || updater.askedBuild == release.build) return;
    updater.askedBuild = release.build;
    await showAdminUpdateDialog(context, updater);
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: updater,
        builder: (context, _) {
          final release = updater.available;
          if (release == null) return const SizedBox.shrink();
          return Material(
            color: const Color(0xFF2563EB),
            child: InkWell(
              onTap: () => showAdminUpdateDialog(context, updater),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                child: Row(children: [
                  const Icon(Icons.system_update_rounded, color: Colors.white, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      updater.downloading ? 'Descargando la versión ${release.version}… ${(updater.progress * 100).floor()} %' : 'Hay una actualización disponible: ${release.version}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                  ),
                  if (!updater.downloading)
                    const Text('Actualizar', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13, decoration: TextDecoration.underline, decorationColor: Colors.white)),
                ]),
              ),
            ),
          );
        },
      );
}

/// Botón del menú: «Buscar actualización», o «Actualizar a …» si ya hay una.
class AdminUpdateMenuTile extends StatelessWidget {
  final AdminUpdater? updater;
  const AdminUpdateMenuTile({super.key, this.updater});

  @override
  Widget build(BuildContext context) {
    final u = updater ?? adminUpdater;
    if (!u.supported) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: u,
      builder: (context, _) {
        final release = u.available;
        return Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: ListTile(
            dense: true,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            tileColor: release == null ? null : const Color(0xFF2563EB),
            leading: Icon(Icons.system_update_rounded, size: 18, color: release == null ? const Color(0xFF94A3B8) : Colors.white),
            title: Text(
              u.checking ? 'Buscando…' : release == null ? 'Buscar actualización' : 'Actualizar a ${release.version}',
              style: TextStyle(color: release == null ? const Color(0xFFD9E2EF) : Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
            ),
            onTap: u.checking
                ? null
                : () async {
                    final ok = u.available != null || await u.check();
                    if (!context.mounted) return;
                    if (ok) {
                      await showAdminUpdateDialog(context, u);
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('No se pudo buscar la actualización. Intenta de nuevo.')));
                    }
                  },
          ),
        );
      },
    );
  }
}
