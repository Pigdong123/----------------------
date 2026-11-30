import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/utils/constants.dart';
import '../core/widgets/common_widgets.dart';
import '../core/widgets/home_app_bar.dart';

/// P1-B 应用内下载页：平台卡片 + 状态说明；URL 未配置时绝不渲染外链。
class DownloadsScreen extends StatelessWidget {
  final String? platform;

  const DownloadsScreen({super.key, this.platform});

  bool get _configured => downloadsReleasesUrl.trim().isNotEmpty;

  Future<void> _open(BuildContext context) async {
    final uri = Uri.tryParse(downloadsReleasesUrl.trim());
    if (uri == null) {
      showSnack(context, '下载地址配置无效');
      return;
    }
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && context.mounted) {
        showSnack(context, '无法打开下载页，请稍后重试');
      }
    } catch (_) {
      if (context.mounted) {
        showSnack(context, '无法打开下载页，请检查网络');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: const HomeAppBar(title: '下载离线端'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Windows / Android 离线端',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            _configured
                ? '当前构建已配置发布页，请选择平台获取最新安装包。'
                : '当前构建尚未配置发布页；安装包尚未发布，配置 DOWNLOADS_RELEASES_URL 后此处会出现下载按钮。',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          _platformCard(
            context,
            id: 'windows',
            title: 'Windows 安装包',
            icon: Icons.desktop_windows_outlined,
          ),
          const SizedBox(height: 12),
          _platformCard(
            context,
            id: 'android',
            title: 'Android APK',
            icon: Icons.android_outlined,
          ),
          const SizedBox(height: 16),
          Card(
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('发布说明', style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 6),
                  Text(
                    _configured
                        ? '下载按钮跳转到已配置的 GitHub Releases 发布页。'
                        : '不会显示占位死链；安装包发布并配置 URL 后，按钮才会出现。',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _platformCard(
    BuildContext context, {
    required String id,
    required String title,
    required IconData icon,
  }) {
    final selected = platform == id;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      color: selected ? scheme.primaryContainer : null,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(icon, size: 32),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 4),
                  Text(
                    _configured ? '前往发布页获取最新安装包' : '安装包尚未发布',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (_configured)
              FilledButton.tonal(
                onPressed: () => _open(context),
                child: const Text('前往下载'),
              )
            else
              Chip(
                label: const Text('尚未发布'),
                visualDensity: VisualDensity.compact,
                side: BorderSide(color: scheme.outlineVariant),
              ),
          ],
        ),
      ),
    );
  }
}
