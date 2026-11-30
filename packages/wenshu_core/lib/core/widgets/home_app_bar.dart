import 'package:material_ui/material_ui.dart';

import '../state/home_controller.dart';

/// 全局“文枢”返回首页入口：文字/Logo + 悬停反馈 + Tooltip。
class HomeEntryButton extends StatelessWidget {
  final bool compact;
  final VoidCallback? onTap;

  const HomeEntryButton({super.key, this.compact = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Tooltip(
      message: '返回首页',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: TextButton.icon(
          onPressed: onTap ?? () => HomeController.goHome(context),
          style: TextButton.styleFrom(
            foregroundColor: color,
            padding: compact
                ? const EdgeInsets.symmetric(horizontal: 8)
                : const EdgeInsets.symmetric(horizontal: 12),
            minimumSize: const Size(0, 40),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          icon: Icon(Icons.auto_stories, size: compact ? 18 : 20),
          label: Text(
            '文枢',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: compact ? 13 : 15,
            ),
          ),
        ),
      ),
    );
  }
}

/// 推入页统一 AppBar：保留 BackButton，同时提供文枢首页入口。
class HomeAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final List<Widget>? actions;
  final PreferredSizeWidget? bottom;
  final bool showBack;

  const HomeAppBar({
    super.key,
    required this.title,
    this.actions,
    this.bottom,
    this.showBack = true,
  });

  @override
  Size get preferredSize =>
      Size.fromHeight(kToolbarHeight + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    return AppBar(
      leadingWidth: showBack ? 148 : 92,
      leading: showBack
          ? const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                BackButton(),
                HomeEntryButton(compact: true),
              ],
            )
          : const HomeEntryButton(compact: true),
      title: Text(title),
      actions: actions,
      bottom: bottom,
    );
  }
}
