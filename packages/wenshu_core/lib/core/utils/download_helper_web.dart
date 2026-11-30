// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import 'download_result.dart';

/// 浏览器下载：优先调 file_picker 的 saveFile —— Web 上它会走浏览器"另存为"
/// （Chromium 系基于 File System Access API），让用户自己选保存位置与文件名。
/// 若浏览器不支持/被拦截，则回退到普通下载（位置由浏览器下载设置决定），
/// 并把这一事实告诉界面，避免提示"已保存到 xxx"误导用户。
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
    return DownloadResult.saved(uri.toString());
  } catch (_) {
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
