import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/state/app_scope.dart';
import '../core/state/home_controller.dart';
import '../core/state/home_route.dart';
import '../core/utils/constants.dart';
import '../core/utils/permissions.dart';
import '../core/widgets/home_app_bar.dart';
import '../models/models.dart';
import '../services/system_service.dart';
import 'files_screen.dart';
import 'notifications_screen.dart';
import 'offline_screen.dart';
import 'profile_screen.dart';
import 'task_list_screen.dart';
import 'upload_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _index = 0;
  SystemLimits? _limits;
  Timer? _limitsTimer;
  final SystemService _systemService = SystemService();

  static const _titles = ['首页', '转换任务', '我的文件', '离线工具', '我的'];
  static const _pages = [
    UploadScreen(),
    TaskListScreen(),
    FilesScreen(),
    OfflineScreen(),
    ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    final hash = homeRouteFragment();
    _index = homeTabFromFragment(
      hash.isNotEmpty
          ? hash
          : WidgetsBinding.instance.platformDispatcher.defaultRouteName,
    );
    HomeController.tabIndex.value = _index;
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppPermissions.ensureAndroidPermissions();
      if (_index > 0) persistHomeRoute(_index);
    });
    _loadLimits();
    _limitsTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      _loadLimits();
    });
    HomeController.tabIndex.addListener(_onHomeTabChanged);
  }

  @override
  void dispose() {
    HomeController.tabIndex.removeListener(_onHomeTabChanged);
    _limitsTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onHomeTabChanged() {
    final target = HomeController.tabIndex.value;
    if (mounted && target != _index) {
      setState(() => _index = target);
      persistHomeRoute(target);
    }
  }

  void _selectTab(int value) {
    HomeController.tabIndex.value = value;
    setState(() => _index = value);
    persistHomeRoute(value);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.detached) {
      try {
        final session = AppScope.read(context);
        if (session.isGuest) {
          session.logout();
        }
      } catch (_) {
        // 应用退出阶段上下文可能已失效，Web 端由 sendBeacon 兜底
      }
    }
  }

  Future<void> _loadLimits() async {
    try {
      final limits = await _systemService.limits();
      if (mounted) setState(() => _limits = limits);
    } catch (_) {
      // 限制信息失败不阻断主流程
    }
  }

  Widget _limitsBar() {
    final limits = _limits;
    if (limits == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: scheme.surfaceContainerHighest,
      child: Row(
        children: [
          Icon(Icons.speed, size: 18, color: scheme.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '并发 ${limits.running}/${limits.roleLimit} · 排队 ${limits.queued}/${limits.redline}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          if (limits.queued >= limits.redline)
            Text(
              '可切离线端',
              style: TextStyle(color: scheme.error, fontSize: 12),
            ),
        ],
      ),
    );
  }

  void _openNotifications() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const NotificationsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final body = Column(
      children: [
        _limitsBar(),
        Expanded(child: IndexedStack(index: _index, children: _pages)),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        leadingWidth: _index == 0 ? 0 : 92,
        leading: _index == 0
            ? null
            : const HomeEntryButton(compact: true),
        title: Text(_index == 0 ? '$appName · ${_titles[_index]}' : _titles[_index]),
        actions: [
          IconButton(
            tooltip: '通知',
            onPressed: _openNotifications,
            icon: const Icon(Icons.notifications_outlined),
          ),
        ],
      ),
      body: wide
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: _index,
                  onDestinationSelected: _selectTab,
                  labelType: NavigationRailLabelType.all,
                  destinations: const [
                    NavigationRailDestination(
                      icon: Icon(Icons.home_outlined),
                      selectedIcon: Icon(Icons.home),
                      label: Text('首页'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.list_alt_outlined),
                      selectedIcon: Icon(Icons.list_alt),
                      label: Text('任务'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.folder_outlined),
                      selectedIcon: Icon(Icons.folder),
                      label: Text('文件'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.bolt_outlined),
                      selectedIcon: Icon(Icons.bolt),
                      label: Text('离线'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.person_outline),
                      selectedIcon: Icon(Icons.person),
                      label: Text('我的'),
                    ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: body),
              ],
            )
          : body,
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: _selectTab,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home),
                  label: '首页',
                ),
                NavigationDestination(
                  icon: Icon(Icons.list_alt_outlined),
                  selectedIcon: Icon(Icons.list_alt),
                  label: '任务',
                ),
                NavigationDestination(
                  icon: Icon(Icons.folder_outlined),
                  selectedIcon: Icon(Icons.folder),
                  label: '文件',
                ),
                NavigationDestination(
                  icon: Icon(Icons.bolt_outlined),
                  selectedIcon: Icon(Icons.bolt),
                  label: '离线',
                ),
                NavigationDestination(
                  icon: Icon(Icons.person_outline),
                  selectedIcon: Icon(Icons.person),
                  label: '我的',
                ),
              ],
            ),
    );
  }
}
