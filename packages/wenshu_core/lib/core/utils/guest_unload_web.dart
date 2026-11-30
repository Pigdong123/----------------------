// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;

/// 标签页关闭/刷新时用 sendBeacon 尽力标记游客待注销。
/// 服务端 10 分钟内可被同一令牌恢复；不阻塞页面关闭。
void installGuestUnload(
  String? Function() token,
  String Function() baseUrl,
) {
  html.window.addEventListener('beforeunload', (event) {
    final value = token();
    if (value == null || value.isEmpty) return;
    final url = '${baseUrl()}/auth/guest/logout?token=${Uri.encodeQueryComponent(value)}';
    try {
      html.window.navigator.sendBeacon(url, '');
    } catch (_) {
      // best effort，不做兜底阻塞
    }
  });
}
