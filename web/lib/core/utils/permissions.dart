import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

class AppPermissions {
  static Future<void> ensureAndroidPermissions() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    try {
      await Permission.notification.request();
      await Permission.storage.request();
      await Permission.photos.request();
      await Permission.audio.request();
    } catch (_) {
      // 权限申请失败不阻断主流程，文件选择使用系统 SAF 仍可工作
    }
  }
}
