/// La web se actualiza sola al recargar: aquí no hay nada que descargar.
const bool appUpdateSupported = false;

Future<int> installedAppBuild() async => 0;

Future<String> downloadApp(Uri url, {required String sha256, required int size, required void Function(double) onProgress}) =>
    throw UnsupportedError('Solo en la app Android');

Future<void> installApp(String path) async {}
