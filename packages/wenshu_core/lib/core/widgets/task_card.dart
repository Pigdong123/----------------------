import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../utils/constants.dart';
import '../utils/formatters.dart';

/// 任务状态图标：与状态文本同色，位于任务卡左侧。
IconData taskStatusIcon(String status) => switch (status) {
      'QUEUED' => Icons.schedule_outlined,
      'CONVERTING' => Icons.autorenew_outlined,
      'QC' => Icons.fact_check_outlined,
      'SUCCESS' => Icons.check_circle_outlined,
      'DOWNLOADED' => Icons.download_done_outlined,
      'FAILED' => Icons.error_outline,
      'EXPIRED' => Icons.timer_off_outlined,
      'CANCELLED' => Icons.cancel_outlined,
      _ => Icons.help_outline,
    };

/// 任务页紧凑全宽任务卡：
/// 状态图标在左，文件名/任务号在中间，状态文本靠右，下载按钮紧邻状态文本右侧。
class TaskCard extends StatelessWidget {
  final ConvertTask task;
  final bool busy;
  final bool actionsDisabled;
  final VoidCallback onTap;
  final VoidCallback? onCancel;
  final VoidCallback? onRetry;
  final VoidCallback? onDownload;

  const TaskCard({
    super.key,
    required this.task,
    required this.onTap,
    this.busy = false,
    this.actionsDisabled = false,
    this.onCancel,
    this.onRetry,
    this.onDownload,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final statusColor = taskStatusColors[task.status] ?? const Color(0xFF757575);
    final statusLabel = taskStatusLabels[task.status] ?? task.status;
    final error = task.errorMsg?.trim();
    return SizedBox(
      key: ValueKey('task-card-${task.id}'),
      width: double.infinity,
      child: Material(
        color: scheme.surface,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(
                      taskStatusIcon(task.status),
                      key: ValueKey('task-status-icon-${task.id}'),
                      size: 18,
                      color: statusColor,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${task.sourceFileName} → ${task.targetFormat.toUpperCase()}',
                            key: ValueKey('task-title-${task.id}'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            '任务 #${task.id} · ${formatDateTime(task.createdAt)}',
                            key: ValueKey('task-meta-${task.id}'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 11,
                              height: 1.1,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (task.status == 'QUEUED')
                      _CompactTextButton(
                        key: ValueKey('task-cancel-${task.id}'),
                        label: '取消',
                        onPressed: actionsDisabled ? null : onCancel,
                      ),
                    if (task.status == 'FAILED')
                      _CompactTextButton(
                        key: ValueKey('task-retry-${task.id}'),
                        label: '重试',
                        onPressed: actionsDisabled ? null : onRetry,
                      ),
                    Text(
                      statusLabel,
                      key: ValueKey('task-status-text-${task.id}'),
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (task.canDownload) ...[
                      const SizedBox(width: 2),
                      TextButton.icon(
                        key: ValueKey('task-download-${task.id}'),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          minimumSize: const Size(0, 28),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: (actionsDisabled || busy)
                            ? null
                            : onDownload,
                        icon: busy
                            ? const SizedBox(
                                width: 12,
                                height: 12,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.download, size: 16),
                        label: const Text(
                          '下载',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ],
                ),
                if (error != null && error.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(left: 24, top: 2),
                    child: Text(
                      error,
                      key: ValueKey('task-error-${task.id}'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 11,
                        height: 1.15,
                        color: scheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CompactTextButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;

  const _CompactTextButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return TextButton(
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        minimumSize: const Size(0, 28),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
      ),
      onPressed: onPressed,
      child: Text(label, style: const TextStyle(fontSize: 12)),
    );
  }
}
