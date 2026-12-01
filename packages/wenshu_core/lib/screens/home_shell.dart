import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/layout/home_layout.dart';
import '../core/platform/app_environment.dart';
import '../core/state/app_scope.dart';
import '../core/state/home_controller.dart';
import '../core/state/home_route.dart';
import '../core/state/pending_workspace_controller.dart';
import '../core/utils/constants.dart';
import '../core/utils/permissions.dart';
import '../core/widgets/home_app_bar.dart';
import '../core/widgets/limits_banner.dart';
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

  void _openNotifications() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const NotificationsScreen()),
    );
  }

  Widget _envRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 94,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }

  void _showEnvironmentInfo() {
    final size = MediaQuery.sizeOf(context);
    final env = loadAppEnvironment(width: size.width, height: size.height);
    final mode = homeLayoutModeForWidth(size.width);
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('环境信息'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _envRow('浏览器', env.browser),
                _envRow('引擎', env.engine),
                _envRow('平台', env.platform),
                _envRow('Web', env.isWeb ? '是' : '否'),
                _envRow(
                  'Web 视口',
                  '${env.viewportWidth.round()} × ${env.viewportHeight.round()}',
                ),
                _envRow(
                  'Flutter 视口',
                  '${size.width.round()} × ${size.height.round()}',
                ),
                _envRow('像素比', env.devicePixelRatio.toStringAsFixed(2)),
                _envRow('布局', homeLayoutLabel(mode)),
                const SizedBox(height: 8),
                Text(
                  'User Agent',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  env.userAgent,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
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

  @override
  Widget build(BuildContext context) {
    final mode = homeLayoutModeForWidth(MediaQuery.sizeOf(context).width);
    final wide = mode == HomeLayoutMode.rail;
    final body = Column(
      children: [
        ValueListenableBuilder<int>(
          valueListenable: PendingWorkspaceController.count,
          builder: (context, pendingCount, _) {
            if (_index == 0 && pendingCount > 0) {
              return const SizedBox.shrink();
            }
            return LimitsBanner(limits: _limits);
          },
        ),
        Expanded(child: IndexedStack(index: _index, children: _pages)),
      ],
    );

    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(kToolbarHeight),
        child: ValueListenableBuilder<int>(
        valueListenable: PendingWorkspaceController.count,
        builder: (context, pendingCount, _) {
          final pendingActive = _index == 0 && pendingCount > 0;
          return AppBar(
            automaticallyImplyLeading: false,
            leadingWidth: pendingActive
                ? 0
                : (homeEntryVisible(_index) ? 92 : 0),
            leading: pendingActive
                ? null
                : (homeEntryVisible(_index)
                      ? const HomeEntryButton(compact: true)
                      : null),
            title: pendingActive
                ? null
                : Text(
                    _index == 0
                        ? '$appName · ${_titles[_index]}'
                        : _titles[_index],
                  ),
            actions: pendingActive
                ? [
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Text(
                          '$pendingCount 个',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: '添加文件',
                      onPressed: PendingWorkspaceController.addFile,
                      icon: const Icon(Icons.add),
                    ),
                    IconButton(
                      tooltip: '清空',
                      onPressed: PendingWorkspaceController.clear,
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ]
                : [
                    IconButton(
                      tooltip: '环境信息',
                      onPressed: _showEnvironmentInfo,
                      icon: const Icon(Icons.info_outline, size: 20),
                    ),
                    IconButton(
                      tooltip: '通知',
                      onPressed: _openNotifications,
                      icon: const Icon(Icons.notifications_outlined),
                    ),
                  ],
          );
        },
        ),
      ),
      body: Row(
        children: [
          SizedBox(
            width: wide ? 80 : 0,
            child: wide
                ? NavigationRail(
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
                  )
                : null,
          ),
          if (wide) const VerticalDivider(width: 1) else const SizedBox.shrink(),
          Expanded(child: body),
        ],
      ),
      bottomNavigationBar: wide
          ? null
          : ValueListenableBuilder<bool>(
              valueListenable: PendingWorkspaceController.multiSelect,
              builder: (context, multiSelect, _) {
                if (multiSelect) return const SizedBox.shrink();
                return NavigationBar(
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
                );
              },
            ),
    );
  }
}
