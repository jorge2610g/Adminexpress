import 'dart:io';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

const _channel = MethodChannel('express/update');

final bool appUpdateSupported = Platform.isAndroid;

/// Build instalado de verdad, según Android.
Future<int> installedAppBuild() async => await _channel.invokeMethod<int>('installedBuild') ?? 0;

Future<bool> _matches(File file, String sha256) async =>
    await file.exists() && '${await crypto.sha256.bind(file.openRead()).first}' == sha256;

/// Descarga el APK y comprueba su huella. Si ya estaba bajado, no lo baja otra vez.
Future<String> downloadApp(Uri url, {required String sha256, required int size, required void Function(double) onProgress}) async {
  final folder = Directory('${(await getTemporaryDirectory()).path}/actualizacion');
  final file = File('${folder.path}/$sha256.apk');
  if (await _matches(file, sha256)) return file.path;
  if (await folder.exists()) await folder.delete(recursive: true);
  await folder.create(recursive: true);
  final client = http.Client();
  final sink = file.openWrite();
  try {
    final response = await client.send(http.Request('GET', url)).timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) throw HttpException('Descarga ${response.statusCode}');
    var received = 0;
    await for (final bytes in response.stream.timeout(const Duration(seconds: 45))) {
      sink.add(bytes);
      received += bytes.length;
      onProgress(size > 0 ? (received / size).clamp(0, 1).toDouble() : 0);
    }
    await sink.flush();
  } finally {
    await sink.close();
    client.close();
  }
  if (!await _matches(file, sha256)) {
    await file.delete();
    throw const FormatException('La descarga llegó incompleta');
  }
  return file.path;
}

Future<void> installApp(String path) => _channel.invokeMethod<void>('install', path);
