import 'dart:async';
import 'dart:convert';

import 'file_download_app.dart';

void adminDownloadTextFile(
  String fileName,
  String content, {
  String mimeType = 'text/csv;charset=utf-8',
}) =>
    unawaited(shareAppFile(fileName, utf8.encode(content), mimeType.split(';').first));
