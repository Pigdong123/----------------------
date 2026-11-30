import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

Future<String?> saveDownload(
  Uint8List bytes,
  String filename,
  String mimeType,
) async {
  Directory directory;
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    directory =
        await getExternalStorageDirectory() ??
        await getApplicationDocumentsDirectory();
  } else {
    directory =
        await getDownloadsDirectory() ?? await getApplicationDocumentsDirectory();
  }
  final file = File('${directory.path}${Platform.pathSeparator}$filename');
  await file.writeAsBytes(bytes, flush: true);
  try {
    await OpenFilex.open(file.path);
  } catch (_) {
    // 打开失败不影响下载结果，路径会返回给界面提示
  }
  return file.path;
}
