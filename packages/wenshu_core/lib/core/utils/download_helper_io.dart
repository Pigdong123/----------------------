import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import 'download_result.dart';

/// 桌面 / Android 下载：弹出系统"另存为"对话框，由用户选择保存位置与文件名。
/// 若平台不支持对话框，则回退到"下载目录"直接落盘（并回传真实路径）。
Future<DownloadResult> saveDownload(
  Uint8List bytes,
  String filename,
  String mimeType,
) async {
  try {
    final uri = await FilePicker.saveFile(
      dialogTitle: '选择保存位置',
      fileName: filename,
      bytes: bytes,
      mimeType: mimeType,
    );
    if (uri == null) {
      return const DownloadResult.cancelled();
    }
    final location = uri.scheme == 'file' ? uri.toFilePath() : uri.toString();
    await _tryOpen(location);
    return DownloadResult.saved(location);
  } catch (_) {
    // 没有可用文件管理器（或插件异常）时，退回旧行为：写入下载目录
    final path = await _writeToDownloads(bytes, filename);
    await _tryOpen(path);
    return DownloadResult.saved(path);
  }
}

Future<String> _writeToDownloads(Uint8List bytes, String filename) async {
  Directory directory;
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    directory =
        await getExternalStorageDirectory() ??
        await getApplicationDocumentsDirectory();
  } else {
    directory =
        await getDownloadsDirectory() ??
        await getApplicationDocumentsDirectory();
  }
  final file = File('${directory.path}${Platform.pathSeparator}$filename');
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}

Future<void> _tryOpen(String path) async {
  try {
    await OpenFilex.open(path);
  } catch (_) {
    // 打开失败不影响保存结果
  }
}
