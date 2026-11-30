import 'package:material_ui/material_ui.dart';

import '../core/api/api_exception.dart';
import '../core/utils/constants.dart';
import '../core/utils/formatters.dart';
import '../core/utils/json_utils.dart';
import '../core/widgets/common_widgets.dart';
import '../core/widgets/home_app_bar.dart';
import '../models/models.dart';
import '../services/admin_service.dart';

class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: HomeAppBar(
          title: '管理端',
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: '用户与权限'),
              Tab(text: '格式模板'),
              Tab(text: '统计报表'),
              Tab(text: '审计日志'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [_UsersTab(), _TemplatesTab(), _StatsTab(), _AuditTab()],
        ),
      ),
    );
  }
}

class _UsersTab extends StatefulWidget {
  const _UsersTab();

  @override
  State<_UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<_UsersTab> {
  final _service = AdminService();
  final _search = TextEditingController();
  List<UserAdmin> _users = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await _service.users(keyword: _search.text.trim());
      if (!mounted) return;
      setState(() => _users = page.records);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = '加载失败：$error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _changeRole(UserAdmin user, String role) async {
    try {
      await _service.updateRole(user.id, role);
      if (!mounted) return;
      showSnack(context, '角色已更新');
      _load();
    } on ApiException catch (error) {
      if (mounted) showSnack(context, error.message);
    }
  }

  Future<void> _toggleEnabled(UserAdmin user, bool value) async {
    try {
      await _service.updateEnabled(user.id, value);
      _load();
    } on ApiException catch (error) {
      if (mounted) showSnack(context, error.message);
    }
  }

  Future<void> _editQuota(UserAdmin user) async {
    final daily = TextEditingController(text: user.quota.toString());
    final storageMb = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('调整 ${user.username} 的配额'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: daily,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: '每日转换次数'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: storageMb,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: '存储上限（MB，留空不修改）',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (result == true) {
      try {
        final mb = int.tryParse(storageMb.text.trim());
        await _service.updateQuota(
          user.id,
          dailyLimit: int.tryParse(daily.text.trim()),
          storageLimit: mb == null ? null : mb * 1024 * 1024,
        );
        if (!mounted) return;
        showSnack(context, '配额已更新');
        _load();
      } on ApiException catch (error) {
        if (mounted) showSnack(context, error.message);
      }
    }
    daily.dispose();
    storageMb.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _load(),
            decoration: InputDecoration(
              labelText: '按用户名搜索',
              suffixIcon: IconButton(
                onPressed: _load,
                icon: const Icon(Icons.search),
              ),
            ),
          ),
        ),
        Expanded(
          child: _loading
              ? const LoadingView()
              : _error != null
              ? ErrorView(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _users.length,
                    itemBuilder: (context, index) {
                      final user = _users[index];
                      return Card(
                        elevation: 0,
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          user.username,
                                          style: Theme.of(
                                            context,
                                          ).textTheme.titleSmall,
                                        ),
                                        Text(
                                          'ID ${user.id} · 每日配额 ${user.quota}',
                                          style: Theme.of(
                                            context,
                                          ).textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Switch(
                                    value: user.enabledBool,
                                    onChanged: (value) =>
                                        _toggleEnabled(user, value),
                                  ),
                                ],
                              ),
                              Row(
                                children: [
                                  const Text('角色'),
                                  const Spacer(),
                                  DropdownButton<String>(
                                    value: roleLabels.containsKey(user.role)
                                        ? user.role
                                        : 'STUDENT',
                                    underline: const SizedBox.shrink(),
                                    items: roleLabels.entries
                                        .map(
                                          (entry) => DropdownMenuItem(
                                            value: entry.key,
                                            child: Text(entry.value),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (value) {
                                      if (value != null && value != user.role) {
                                        _changeRole(user, value);
                                      }
                                    },
                                  ),
                                ],
                              ),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton.icon(
                                  onPressed: () => _editQuota(user),
                                  icon: const Icon(Icons.tune, size: 18),
                                  label: const Text('调整配额'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

class _TemplatesTab extends StatefulWidget {
  const _TemplatesTab();

  @override
  State<_TemplatesTab> createState() => _TemplatesTabState();
}

class _TemplatesTabState extends State<_TemplatesTab> {
  final _service = AdminService();
  List<FormatTemplate> _templates = [];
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
      final templates = await _service.templates();
      if (!mounted) return;
      setState(() => _templates = templates);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = '加载失败：$error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _add() async {
    final source = TextEditingController();
    final target = TextEditingController();
    var engine = 'LIBREOFFICE';
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('新增格式模板'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: source,
                decoration: const InputDecoration(labelText: '源格式，如 docx'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: target,
                decoration: const InputDecoration(labelText: '目标格式，如 pdf'),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: engine,
                decoration: const InputDecoration(labelText: '转换引擎'),
                items: const [
                  'FFMPEG',
                  'LIBREOFFICE',
                  'PANDOC',
                  'IMAGEMAGICK',
                ]
                    .map(
                      (item) =>
                          DropdownMenuItem(value: item, child: Text(item)),
                    )
                    .toList(),
                onChanged: (value) => setDialogState(
                  () => engine = value ?? 'LIBREOFFICE',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
    if (saved == true) {
      try {
        await _service.createTemplate({
          'sourceExt': source.text.trim(),
          'targetExt': target.text.trim(),
          'engine': engine,
          'enabled': true,
        });
        if (!mounted) return;
        showSnack(context, '模板已新增');
        _load();
      } on ApiException catch (error) {
        if (mounted) showSnack(context, error.message);
      }
    }
    source.dispose();
    target.dispose();
  }

  Future<void> _toggle(FormatTemplate template, bool value) async {
    try {
      await _service.toggleTemplate(template.id, value);
      _load();
    } on ApiException catch (error) {
      if (mounted) showSnack(context, error.message);
    }
  }

  Future<void> _delete(FormatTemplate template) async {
    try {
      await _service.deleteTemplate(template.id);
      if (!mounted) return;
      showSnack(context, '模板已删除');
      _load();
    } on ApiException catch (error) {
      if (mounted) showSnack(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingView();
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const Expanded(child: Text('仅启用并存在的模板可被转换为任务')),
              FilledButton.icon(
                onPressed: _add,
                icon: const Icon(Icons.add),
                label: const Text('新增'),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              itemCount: _templates.length,
              itemBuilder: (context, index) {
                final template = _templates[index];
                return Card(
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(
                      '${template.sourceExt} → ${template.targetExt}',
                    ),
                    subtitle: Text(template.engine),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Switch(
                          value: template.enabledBool,
                          onChanged: (value) => _toggle(template, value),
                        ),
                        IconButton(
                          onPressed: () => _delete(template),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _StatsTab extends StatefulWidget {
  const _StatsTab();

  @override
  State<_StatsTab> createState() => _StatsTabState();
}

class _StatsTabState extends State<_StatsTab> {
  final _service = AdminService();
  Map<String, dynamic> _overview = {};
  List<Map<String, dynamic>> _formats = [];
  List<Map<String, dynamic>> _statuses = [];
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
      final overview = await _service.statsOverview();
      final formats = await _service.statsByFormat(7);
      final statuses = await _service.statsByStatus();
      if (!mounted) return;
      setState(() {
        _overview = overview;
        _formats = formats;
        _statuses = statuses;
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = '加载失败：$error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingView();
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SectionCard(
            title: '近 7 天概览',
            child: Column(
              children: [
                InfoRow(
                  label: '任务数',
                  value: asString(_overview['tasksLast7d'], '0'),
                ),
                InfoRow(
                  label: '排队数',
                  value: asString(_overview['queuedCount'], '0'),
                ),
                InfoRow(
                  label: '存储已用',
                  value: formatBytes(asInt(_overview['storageUsedBytes'])),
                ),
                InfoRow(
                  label: '存储可用',
                  value: formatBytes(asInt(_overview['storageAvailableBytes'])),
                ),
              ],
            ),
          ),
          SectionCard(
            title: '按格式统计',
            child: Column(
              children: _formats.isEmpty
                  ? [const Text('暂无数据')]
                  : _formats
                        .map(
                          (item) => InfoRow(
                            label: asString(item['targetFormat'], '-'),
                            value: asString(item['count'], '0'),
                          ),
                        )
                        .toList(),
            ),
          ),
          SectionCard(
            title: '按状态统计',
            child: Column(
              children: _statuses.isEmpty
                  ? [const Text('暂无数据')]
                  : _statuses
                        .map(
                          (item) => InfoRow(
                            label:
                                taskStatusLabels[asString(item['status'])] ??
                                asString(item['status'], '-'),
                            value: asString(item['count'], '0'),
                          ),
                        )
                        .toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _AuditTab extends StatefulWidget {
  const _AuditTab();

  @override
  State<_AuditTab> createState() => _AuditTabState();
}

class _AuditTabState extends State<_AuditTab> {
  final _service = AdminService();
  List<AuditLogEntry> _logs = [];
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
      final page = await _service.audit(pageNum: 1, pageSize: 100);
      if (!mounted) return;
      setState(() => _logs = page.records);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = '加载失败：$error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingView();
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _logs.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final log = _logs[index];
          return Card(
            elevation: 0,
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.receipt_long_outlined),
              title: Text(log.action),
              subtitle: Text(
                '${log.target} · 用户 ${log.userId ?? '-'} · ${log.ip}\n'
                '${formatDateTime(log.createdAt)}',
              ),
              isThreeLine: true,
            ),
          );
        },
      ),
    );
  }
}
