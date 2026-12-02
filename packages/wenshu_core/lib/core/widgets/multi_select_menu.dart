import 'package:material_ui/material_ui.dart';

/// 文件篮多选菜单：聚合已选数量、全选/取消全选、目标格式、批量删除、设置与退出。
class MultiSelectMenu extends StatelessWidget {
  const MultiSelectMenu({
    super.key,
    required this.selectedCount,
    required this.allSelected,
    required this.targetBlockReason,
    required this.onClearSelection,
    required this.onToggleAll,
    required this.onExit,
    required this.onChooseTarget,
    required this.onDelete,
    required this.onSettings,
  });

  final int selectedCount;
  final bool allSelected;

  /// 非空时“目标格式”禁用并展示原因。
  final String? targetBlockReason;
  final VoidCallback onClearSelection;
  final VoidCallback onToggleAll;
  final VoidCallback onExit;
  final VoidCallback onChooseTarget;
  final VoidCallback onDelete;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final foreground = scheme.onInverseSurface;
    return Material(
      color: scheme.inverseSurface,
      elevation: 12,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    '已选 $selectedCount 项',
                    style: TextStyle(
                      color: foreground,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  TextButton(
                    onPressed: selectedCount == 0 ? null : onClearSelection,
                    style: TextButton.styleFrom(foregroundColor: foreground),
                    child: const Text('取消选择'),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: onToggleAll,
                    style: TextButton.styleFrom(foregroundColor: foreground),
                    child: Text(allSelected ? '取消全选' : '全选'),
                  ),
                  IconButton(
                    tooltip: '退出多选',
                    onPressed: onExit,
                    color: foreground,
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: targetBlockReason == null
                        ? onChooseTarget
                        : null,
                    style: FilledButton.styleFrom(
                      disabledBackgroundColor: foreground.withValues(
                        alpha: 0.14,
                      ),
                      disabledForegroundColor: foreground.withValues(
                        alpha: 0.75,
                      ),
                    ),
                    icon: const Icon(Icons.checklist),
                    label: const Text('目标格式'),
                  ),
                  FilledButton.icon(
                    onPressed: selectedCount == 0 ? null : onDelete,
                    style: FilledButton.styleFrom(
                      backgroundColor: scheme.error,
                      foregroundColor: scheme.onError,
                    ),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('批量删除'),
                  ),
                  OutlinedButton.icon(
                    onPressed: onSettings,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: foreground,
                      side: BorderSide(
                        color: foreground.withValues(alpha: 0.5),
                      ),
                    ),
                    icon: const Icon(Icons.tune),
                    label: const Text('设置'),
                  ),
                ],
              ),
              if (targetBlockReason != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    targetBlockReason!,
                    style: TextStyle(
                      color: scheme.errorContainer,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
