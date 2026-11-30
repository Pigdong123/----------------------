// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;

import 'package:file_picker/file_picker.dart';
import 'package:file_picker_web/file_picker_web.dart';
import 'package:flutter/foundation.dart';

import 'download_result.dart';

/// 浏览器下载：显式要求 file_picker 弹出浏览器"另存为"对话框
/// （Chromium 系基于 File System Access API），让用户自己选保存位置与文件名。
/// 浏览器不支持、或拿不到用户手势时回退为普通下载，
/// 并明确告知"位置取决于浏览器下载设置"，避免误导。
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
      webOptions: const FilePickerWebOptions(
        saveMode: WebSaveFileMode.dialog,
      ),
    );
    if (uri == null) {
      // 用户点了取消
      debugPrint('[download] dialog cancelled by user');
      return const DownloadResult.cancelled();
    }
    debugPrint('[download] dialog saved as ${uri.path}');
    return DownloadResult.saved(uri.path.isEmpty ? filename : uri.path);
  } catch (e) {
    // 浏览器不支持 save picker，或调用未带用户手势：退化为普通下载
    debugPrint('[download] dialog unavailable, fallback to anchor: $e');
    _downloadWithAnchor(bytes, filename, mimeType);
    return const DownloadResult.handedToBrowser();
  }
}

void _downloadWithAnchor(Uint8List bytes, String filename, String mimeType) {
  final blob = html.Blob(<Object>[bytes], mimeType);
  final url = html.Url.createObjectUrlFromBlob(blob);
  final anchor = html.AnchorElement(href: url)
    ..download = filename
    ..style.display = 'none';
  html.document.body?.children.add(anchor);
  anchor.click();
  anchor.remove();
  html.Url.revokeObjectUrl(url);
}
