import 'package:material_ui/material_ui.dart';

import '../state/home_controller.dart';

/// 全局“文枢”返回首页入口：文字/Logo + 悬停下划线 + Semantics。
class HomeEntryButton extends StatefulWidget {
  final bool compact;
  final VoidCallback? onTap;

  const HomeEntryButton({super.key, this.compact = false, this.onTap});

  @override
  State<HomeEntryButton> createState() => _HomeEntryButtonState();
}

class _HomeEntryButtonState extends State<HomeEntryButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Semantics(
      button: true,
      label: '返回首页',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: TextButton.icon(
          onPressed: widget.onTap ?? () => HomeController.goHome(context),
          style: TextButton.styleFrom(
            foregroundColor: color,
            padding: widget.compact
                ? const EdgeInsets.symmetric(horizontal: 8)
                : const EdgeInsets.symmetric(horizontal: 12),
            minimumSize: const Size(0, 40),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          icon: Icon(Icons.auto_stories, size: widget.compact ? 18 : 20),
          label: Text(
            '文枢',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: widget.compact ? 13 : 15,
              color: _hovered ? color.withValues(alpha: 0.72) : color,
              decoration: _hovered ? TextDecoration.underline : null,
              decorationColor: color,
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
