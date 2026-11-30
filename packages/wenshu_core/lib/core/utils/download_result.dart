/// 下载结果：区分"已保存 / 已交给浏览器 / 用户取消"，便于界面给出准确提示。
class DownloadResult {
  /// 保存位置（file://、content:// 或浏览器返回的 URI）。
  final String? path;

  /// 用户在选择保存位置时点了取消。
  final bool cancelled;

  /// 浏览器不支持"另存为"对话框，已回退为普通下载（位置由浏览器设置决定）。
  final bool handedToBrowser;

  const DownloadResult({
    this.path,
    this.cancelled = false,
    this.handedToBrowser = false,
  });

  const DownloadResult.saved(this.path)
    : cancelled = false,
      handedToBrowser = false;

  const DownloadResult.cancelled()
    : path = null,
      cancelled = true,
      handedToBrowser = false;

  const DownloadResult.handedToBrowser()
    : path = null,
      cancelled = false,
      handedToBrowser = true;

  /// 给界面用的提示文案。
  String get message {
    if (cancelled) return '已取消保存';
    if (handedToBrowser) return '已交给浏览器下载（位置取决于浏览器下载设置）';
    final location = path;
    if (location == null || location.isEmpty) return '已保存';
    return '已保存到 $location';
  }
}
