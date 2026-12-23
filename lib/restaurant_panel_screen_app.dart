import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import 'restaurant_panel_links.dart';

/// En el teléfono el panel del restaurante se abre dentro de la app, sin salir al navegador.
const restaurantPanelInsideApp = true;

Widget restaurantPanelScreen({required String url, required String name}) =>
    _RestaurantPanelScreen(url: url, name: name);

/// El mismo portal que usa el restaurante, con todas sus pantallas y ajustes, a pantalla
/// completa. No es una copia: lo que cambia en el portal cambia también aquí.
class _RestaurantPanelScreen extends StatefulWidget {
  const _RestaurantPanelScreen({required this.url, required this.name});
  final String url;
  final String name;

  @override
  State<_RestaurantPanelScreen> createState() => _RestaurantPanelScreenState();
}

class _RestaurantPanelScreenState extends State<_RestaurantPanelScreen> {
  final _web = WebViewController();
  int _progress = 0;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    // El acceso temporal no queda guardado en el teléfono al cerrar.
    _web.clearLocalStorage();
    super.dispose();
  }

  Future<void> _start() async {
    await _web.setJavaScriptMode(JavaScriptMode.unrestricted);
    await _web.setBackgroundColor(Colors.white);
    await _web.setNavigationDelegate(NavigationDelegate(
      onProgress: (value) {
        if (mounted) setState(() => _progress = value);
      },
      onWebResourceError: (error) {
        if (error.isForMainFrame == true && mounted) {
          setState(() => _failed = true);
        }
      },
      onNavigationRequest: _onNavigation,
    ));
    final platform = _web.platform;
    if (platform is AndroidWebViewController) {
      await platform.setMediaPlaybackRequiresUserGesture(false);
      await platform.setOnShowFileSelector(_pickImage);
    }
    // Sin sesión de otro local: si el acceso falla se ve la pantalla de entrada, nunca
    // el restaurante anterior.
    await _web.clearLocalStorage();
    await _web.loadRequest(Uri.parse(widget.url));
  }

  Future<NavigationDecision> _onNavigation(NavigationRequest request) async {
    if (!request.isMainFrame) return NavigationDecision.navigate;
    switch (restaurantPanelLink(request.url)) {
      case RestaurantPanelLink.inside:
        return NavigationDecision.navigate;
      case RestaurantPanelLink.backToAdmin:
        if (mounted) Navigator.of(context).pop();
        return NavigationDecision.prevent;
      case RestaurantPanelLink.outside:
        try {
          await launchUrl(Uri.parse(request.url),
              mode: LaunchMode.externalApplication);
        } catch (_) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text('No hay una app para abrir este enlace.')));
          }
        }
        return NavigationDecision.prevent;
    }
  }

  /// «Subir foto» dentro del portal: abre la galería del teléfono.
  Future<List<String>> _pickImage(FileSelectorParams params) async {
    final picker = ImagePicker();
    if (params.mode == FileSelectorMode.openMultiple) {
      final files = await picker.pickMultiImage();
      return [for (final file in files) Uri.file(file.path).toString()];
    }
    final file = await picker.pickImage(source: ImageSource.gallery);
    return file == null ? const [] : [Uri.file(file.path).toString()];
  }

  Future<void> _back() async {
    if (await _web.canGoBack()) {
      await _web.goBack();
    } else if (mounted) {
      Navigator.of(context).pop();
    }
  }

  void _reload() {
    setState(() => _failed = false);
    _web.reload();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: const Color(0xFF102A56),
          foregroundColor: Colors.white,
          toolbarHeight: 48,
          titleSpacing: 0,
          leading: IconButton(
            tooltip: 'Cerrar y volver al panel',
            icon: const Icon(Icons.close_rounded),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: Text(widget.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          actions: [
            IconButton(
              tooltip: 'Recargar',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _reload,
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(3),
            child: _progress < 100 && !_failed
                ? LinearProgressIndicator(value: _progress / 100, minHeight: 3)
                : const SizedBox(height: 3),
          ),
        ),
        body: SafeArea(
          top: false,
          child: _failed
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.wifi_off_rounded, size: 40),
                      const SizedBox(height: 12),
                      const Text('No se pudo abrir el panel. Revisa tu internet.',
                          textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                      FilledButton(
                          onPressed: _reload, child: const Text('Reintentar')),
                    ]),
                  ),
                )
              : WebViewWidget(controller: _web),
        ),
      ),
    );
  }
}
