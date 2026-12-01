import 'package:material_ui/material_ui.dart';

import '../core/state/app_scope.dart';
import '../core/utils/constants.dart';
import '../core/widgets/common_widgets.dart';
import '../core/widgets/format_preferences_dialog.dart';
import '../services/notification_service.dart';
import 'admin_screen.dart';
import 'ai_screen.dart';
import 'login_screen.dart';
import 'notifications_screen.dart';
import 'ops_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  int _unread = 0;

  @override
  void initState() {
    super.initState();
    _loadUnread();
  }

  Future<void> _loadUnread() async {
    try {
      final count = await NotificationService().unreadCount();
      if (mounted) setState(() => _unread = count);
    } catch (_) {
      // 通知数量加载失败不影响个人页
    }
  }

  Future<void> _editServer() async {
    final session = AppScope.read(context);
    final controller = TextEditingController(text: session.baseUrl);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('服务器地址'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: 'http://localhost:8080/api',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result == null || result.isEmpty) return;
    await session.updateBaseUrl(result);
    if (!mounted) return;
    showSnack(context, '服务器地址已更新');
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('退出登录'),
        content: const Text('确定退出当前账号吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('退出'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await AppScope.read(context).logout();
  }

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    final user = session.user;
    if (user == null) return const SizedBox.shrink();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          elevation: 0,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  child: Text(
                    user.username.isEmpty
                        ? '?'
                        : user.username.substring(0, 1).toUpperCase(),
                    style: const TextStyle(fontSize: 20),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.username,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        roleLabels[user.role] ?? user.role,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(
                            context,
                          ).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        SectionCard(
          title: '账号',
          child: Column(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.dns_outlined),
                title: const Text('服务器地址'),
                subtitle: Text(session.baseUrl),
                trailing: const Icon(Icons.edit_outlined),
                onTap: _editServer,
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.tune),
                title: const Text('同格式设置'),
                subtitle: Text(
                  session.isGuest ? '游客仅当前会话生效' : '保存到账号',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showFormatPreferencesDialog(context),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.notifications_outlined),
                title: const Text('通知'),
                subtitle: Text(_unread > 0 ? '有 $_unread 条未读' : '暂无未读通知'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const NotificationsScreen(),
                    ),
                  );
                  _loadUnread();
                },
              ),
            ],
          ),
        ),
        SectionCard(
          title: '功能',
          child: Column(
            children: [
              if (session.isGuest)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.login_outlined),
                  title: const Text('登录 / 注册'),
                  subtitle: const Text('保存转换记录、使用 AI 助手（访客免登录使用基础功能）'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                  ),
                ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.smart_toy_outlined),
                title: const Text('AI 助手'),
                subtitle: const Text('格式推荐、异常诊断、智能客服'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AiScreen()),
                ),
              ),
              if (session.isAdmin)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.admin_panel_settings_outlined),
                  title: const Text('管理端'),
                  subtitle: const Text('用户、格式模板、统计、审计'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AdminScreen()),
                  ),
                ),
              if (session.isOps)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.monitor_heart_outlined),
                  title: const Text('运维端'),
                  subtitle: const Text('队列、引擎健康、存储与清理'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const OpsScreen()),
                  ),
                ),
            ],
          ),
        ),
        SectionCard(
          title: '关于',
          child: Column(
            children: [
              const InfoRow(label: '应用名称', value: appName),
              const InfoRow(label: '版本', value: appVersion),
              InfoRow(label: '账号 ID', value: user.id.toString()),
            ],
          ),
        ),
        const SizedBox(height: 8),
        FilledButton.tonalIcon(
          onPressed: _logout,
          icon: const Icon(Icons.logout),
          label: const Text('退出登录'),
        ),
      ],
    );
  }
}
