import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../state/app_scope.dart';
import '../state/format_preferences_controller.dart';

Future<void> showFormatPreferencesDialog(BuildContext context) async {
  final session = AppScope.maybeRead(context);
  final isGuest = session?.isGuest ?? true;
  final controller = FormatPreferencesController.instance;
  await controller.load(isGuest: isGuest);
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('同格式设置'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: AnimatedBuilder(
          animation: controller,
          builder: (context, _) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isGuest
                      ? '游客设置只在当前会话生效，不保存；登录后可保存到账号。'
                      : '设置保存到账号，用于判断批量目标格式是否可用。',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                for (final entry in formatEquivalenceGroups.entries)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(formatPreferenceGroupLabels[entry.key]!),
                    value: controller.value.enabledForGroup(entry.key),
                    onChanged: (value) async {
                      await controller.toggle(
                        entry.key,
                        value,
                        isGuest: isGuest,
                      );
                    },
                  ),
                if (controller.error != null)
                  Text(
                    controller.error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('关闭'),
        ),
      ],
    ),
  );
}
