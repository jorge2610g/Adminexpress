import 'dart:async';
import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

/// Abre el menú del teléfono para guardar o enviar el archivo.
Future<bool> shareAppFile(String fileName, Uint8List bytes, String mimeType, {String? title, String? text}) async {
  try {
    final result = await SharePlus.instance.share(ShareParams(
      files: [XFile.fromData(bytes, mimeType: mimeType)],
      fileNameOverrides: [fileName],
      subject: title,
      text: text,
    ));
    return result.status != ShareResultStatus.unavailable;
  } catch (_) {
    return false;
  }
}

void adminDownloadBytesFile(
  String fileName,
  Uint8List bytes, {
  String mimeType = 'application/octet-stream',
}) =>
    unawaited(shareAppFile(fileName, bytes, mimeType));

Future<bool> adminShareImage({
  required String fileName,
  required Uint8List bytes,
  required String title,
  required String text,
}) =>
    shareAppFile(fileName, bytes, 'image/png', title: title, text: text);

Future<bool> adminShareLink({required String title, required String url}) async {
  try {
    await SharePlus.instance.share(ShareParams(uri: Uri.parse(url), title: title));
    return true;
  } catch (_) {
    return false;
  }
}
