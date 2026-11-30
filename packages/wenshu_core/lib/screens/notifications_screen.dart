import 'package:material_ui/material_ui.dart';

import '../core/api/api_exception.dart';
import '../core/utils/constants.dart';
import '../core/utils/formatters.dart';
import '../core/widgets/common_widgets.dart';
import '../core/widgets/home_app_bar.dart';
import '../models/models.dart';
import '../services/notification_service.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _service = NotificationService();
  List<AppNotification> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await _service.list(pageNum: 1, pageSize: 50);
      if (!mounted) return;
      setState(() => _items = page.records);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = '加载失败：$error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _markAllRead() async {
    try {
      await _service.markAllRead();
      if (!mounted) return;
      showSnack(context, '已全部标记为已读');
      _load();
    } on ApiException catch (error) {
      if (mounted) showSnack(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: HomeAppBar(
        title: '通知',
        actions: [
          TextButton(onPressed: _markAllRead, child: const Text('全部已读')),
        ],
      ),
      body: _loading
          ? const LoadingView()
          : _error != null
          ? ErrorView(message: _error!, onRetry: _load)
          : RefreshIndicator(
              onRefresh: _load,
              child: _items.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(height: 120),
                        EmptyView(
                          message: '暂无通知',
                          icon: Icons.notifications_none,
                        ),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: _items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final item = _items[index];
                        return Card(
                          elevation: 0,
                          margin: EdgeInsets.zero,
                          child: ListTile(
                            leading: Icon(
                              item.type == 'TASK_SUCCESS'
                                  ? Icons.check_circle_outline
                                  : item.type == 'TASK_FAILED'
                                  ? Icons.error_outline
                                  : Icons.notifications_outlined,
                              color: item.type == 'TASK_SUCCESS'
                                  ? const Color(0xFF43A047)
                                  : item.type == 'TASK_FAILED'
                                  ? const Color(0xFFE53935)
                                  : null,
                            ),
                            title: Text(
                              notificationTypeLabels[item.type] ?? item.type,
                              style: TextStyle(
                                fontWeight: item.isRead
                                    ? FontWeight.normal
                                    : FontWeight.w600,
                              ),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 4),
                                Text(item.content),
                                const SizedBox(height: 4),
                                Text(
                                  formatDateTime(item.createdAt),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                            trailing: item.isRead
                                ? null
                                : const Icon(
                                    Icons.circle,
                                    size: 10,
                                    color: Color(0xFF1E88E5),
                                  ),
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}
