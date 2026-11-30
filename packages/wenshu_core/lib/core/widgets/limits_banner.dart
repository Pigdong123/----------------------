import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';

/// 页眉轻量并发/排队提示：空闲不占位，不暴露队列红线分母。
class LimitsBanner extends StatelessWidget {
  final SystemLimits? limits;

  const LimitsBanner({super.key, this.limits});

  @override
  Widget build(BuildContext context) {
    final data = limits;
    final active = data != null && (data.running > 0 || data.queued > 0);
    final scheme = Theme.of(context).colorScheme;
    final ratio = data == null || data.roleLimit <= 0
        ? null
        : (data.running / data.roleLimit).clamp(0.0, 1.0);
    final busyQueue =
        data != null &&
        data.redline > 0 &&
        data.queued >= (data.redline * 0.8).ceil();

    final label = data == null
        ? ''
        : data.running > 0 && data.queued > 0
        ? '转换中 ${data.running} · 排队 ${data.queued}'
        : data.running > 0
        ? '转换中 ${data.running}'
        : '排队 ${data.queued}';

    return AnimatedSize(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      child: active
          ? Container(
              key: const Key('limits-banner-active'),
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Icon(
                        data.running > 0
                            ? Icons.sync
                            : Icons.hourglass_bottom,
                        size: 14,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          label,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ),
                      if (busyQueue)
                        Text(
                          '排队较多，可切换离线端',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: scheme.error),
                        ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      minHeight: 2,
                      value: data.running > 0 ? ratio : 0,
                    ),
                  ),
                ],
              ),
            )
          : const SizedBox.shrink(),
    );
  }
}
