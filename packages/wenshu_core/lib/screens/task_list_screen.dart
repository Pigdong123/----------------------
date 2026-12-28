import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/api/api_exception.dart';
import '../core/utils/download_helper.dart';
import '../core/utils/formatters.dart';
import '../core/utils/task_grouping.dart';
import '../core/widgets/common_widgets.dart';
import '../models/models.dart';
import '../services/task_service.dart';
import 'task_detail_screen.dart';

class TaskListScreen extends StatefulWidget {
  const TaskListScreen({super.key});

  @override
  State<TaskListScreen> createState() => _TaskListScreenState();
}

class _TaskListScreenState extends State<TaskListScreen> {
  static const int _pageSize = 50;

  final _service = TaskService();
  final _expansion = TaskExpansionState();
  Timer? _timer;
  List<ConvertTask> _tasks = [];
  int _loadedPages = 1;
  int _total = 0;
  int _requestGeneration = 0;
  bool _requestInFlight = false;
  bool _loading = false;
  bool _loadingMore = false;
  String? _error;
  String? _status;
  int? _busyTaskId;
  int? _busyBatchId;

  bool get _hasMore => _tasks.length < _total;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (mounted && !_requestInFlight && !_loadingMore) {
        _load(silent: true);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// 重新拉取已加载的所有页（1.._loadedPages），避免轮询/下拉刷新把后续页丢掉。
  Future<void> _load({bool silent = false}) async {
    if (silent && (_requestInFlight || _loadingMore)) return;
    final generation = ++_requestGeneration;
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    _requestInFlight = true;
    try {
      final pages = _loadedPages < 1 ? 1 : _loadedPages;
      final fetched = <ConvertTask>[];
      var total = _total;
      for (var pageNum = 1; pageNum <= pages; pageNum++) {
        final page = await _service.list(
          pageNum: pageNum,
          pageSize: _pageSize,
          status: _status,
        );
        if (!mounted || generation != _requestGeneration) return;
        fetched.addAll(page.records);
        total = page.total;
        if (page.records.length < _pageSize && pageNum < pages) {
          break;
        }
      }
      if (!mounted || generation != _requestGeneration) return;
      final merged = mergeTaskPages(const [], fetched);
      final effectivePages = merged.isEmpty
          ? 1
          : ((merged.length + _pageSize - 1) ~/ _pageSize);
      setState(() {
        _tasks = merged;
        _total = total;
        _loadedPages = effectivePages;
      });
    } on ApiException catch (error) {
      if (mounted && !silent && generation == _requestGeneration) {
        setState(() => _error = error.message);
      }
    } catch (error) {
      if (mounted && !silent && generation == _requestGeneration) {
        setState(() => _error = '加载失败：$error');
      }
    } finally {
      if (generation == _requestGeneration) {
        _requestInFlight = false;
        if (mounted && !silent) setState(() => _loading = false);
      }
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _loading || _requestInFlight || !_hasMore) return;
    final generation = _requestGeneration;
    setState(() => _loadingMore = true);
    try {
      final page = await _service.list(
        pageNum: _loadedPages + 1,
        pageSize: _pageSize,
        status: _status,
      );
      if (!mounted || generation != _requestGeneration) return;
      setState(() {
        _tasks = mergeTaskPages(_tasks, page.records);
        _total = page.total;
        _loadedPages = _loadedPages + 1;
      });
    } on ApiException catch (error) {
      if (mounted) showSnack(context, '加载更多失败：${error.message}');
    } catch (error) {
      if (mounted) showSnack(context, '加载更多失败：$error');
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  void _changeFilter(String? status) {
    if (_status == status) return;
    setState(() {
      _status = status;
      _tasks = [];
      _total = 0;
      _loadedPages = 1;
    });
    _load();
  }

  Future<void> _download(ConvertTask task) async {
    if (_busyTaskId != null || _busyBatchId != null) return;
    setState(() => _busyTaskId = task.id);
    try {
      final bytes = await _service.download(task.id);
      final filename = 'result_${task.id}.${task.targetFormat}';
      final result = await saveDownload(
        bytes,
        filename,
        'application/octet-stream',
      );
      if (!mounted) return;
      showSnack(context, result.message);
      _load(silent: true);
    } on ApiException catch (error) {
      if (mounted) showSnack(context, error.message);
    } catch (error) {
      if (mounted) showSnack(context, '下载失败：$error');
    } finally {
      if (mounted) setState(() => _busyTaskId = null);
    }
  }

  Future<void> _downloadArchive(TaskBatchGroup group) async {
    final batchId = group.batchId;
    if (batchId == null || _busyBatchId != null || _busyTaskId != null) return;
    setState(() => _busyBatchId = batchId);
    try {
      final bytes = await _service.downloadBatchArchive(batchId);
      final result = await saveDownload(
        bytes,
        archiveFileName(group),
        'application/zip',
      );
      if (!mounted) return;
      showSnack(context, result.message);
    } on ApiException catch (error) {
      if (mounted) showSnack(context, error.message);
    } catch (error) {
      if (mounted) showSnack(context, 'ZIP 下载失败：$error');
    } finally {
      if (mounted) setState(() => _busyBatchId = null);
    }
  }

  Future<void> _cancel(ConvertTask task) async {
    try {
      await _service.cancel(task.id);
      if (mounted) showSnack(context, '已取消任务 #${task.id}');
      _load(silent: true);
    } on ApiException catch (error) {
      if (mounted) showSnack(context, error.message);
    }
  }

  Future<void> _retry(ConvertTask task) async {
    try {
      await _service.retry(task.id);
      if (mounted) showSnack(context, '任务 #${task.id} 已重新排队');
      _load(silent: true);
    } on ApiException catch (error) {
      if (mounted) showSnack(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final groups = groupTasks(_tasks);
    return Column(
      children: [
        SizedBox(
          height: 56,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            children: [
              _filterChip('全部', null),
              _filterChip('排队中', 'QUEUED'),
              _filterChip('转换中', 'CONVERTING'),
              _filterChip('质检中', 'QC'),
              _filterChip('成功', 'SUCCESS'),
              _filterChip('失败', 'FAILED'),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const LoadingView()
              : _error != null
              ? ErrorView(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: groups.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: const [
                            SizedBox(height: 120),
                            EmptyView(
                              message: '还没有转换任务，先去上传一个文件吧',
                              icon: Icons.task_alt,
                            ),
                          ],
                        )
                      : ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                          itemCount: groups.length + 1,
                          itemBuilder: (context, index) => index == groups.length
                              ? _footer()
                              : _batchCard(groups[index]),
                        ),
                ),
        ),
      ],
    );
  }

  Widget _filterChip(String label, String? status) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: _status == status,
        onSelected: (_) => _changeFilter(status),
      ),
    );
  }

  Widget _batchCard(TaskBatchGroup group) {
    final expanded = _expansion.isBatchExpanded(group.key);
    final zipBusy = _busyBatchId == group.batchId;
    final subtitleParts = <String>[
      if (_status != null) '筛选结果',
      '已加载 ${group.tasks.length} 项',
    ];
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () =>
                setState(() => _expansion.toggleBatch(group.key)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 6, 10),
              child: Row(
                children: [
                  Icon(expanded ? Icons.expand_less : Icons.expand_more),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          group.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitleParts.join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (group.canDownloadArchive)
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 36),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: zipBusy
                          ? null
                          : () => _downloadArchive(group),
                      icon: zipBusy
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.folder_zip_outlined, size: 18),
                      label: Text(zipBusy ? '打包中…' : '下载 ZIP'),
                    ),
                ],
              ),
            ),
          ),
          if (expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              child: Column(
                children: [
                  for (final formatGroup in group.formatGroups)
                    _formatSection(group, formatGroup),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _formatSection(TaskBatchGroup batch, TaskFormatGroup group) {
    final expanded = _expansion.isFormatExpanded(batch.key, group.format);
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => setState(
              () => _expansion.toggleFormat(batch.key, group.format),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                children: [
                  const Icon(Icons.file_present_outlined, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${group.format.toUpperCase()} · 已加载 ${group.tasks.length} 项',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                  Icon(
                    expanded ? Icons.expand_less : Icons.expand_more,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
          if (expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: Column(
                children: [for (final task in group.tasks) _taskCard(task)],
              ),
            ),
        ],
      ),
    );
  }

  Widget _taskCard(ConvertTask task) {
    final busy = _busyTaskId == task.id;
    final actionsDisabled = busy || _busyBatchId != null;
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(top: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => TaskDetailScreen(taskId: task.id),
            ),
          );
          _load(silent: true);
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${task.sourceFileName} → ${task.targetFormat.toUpperCase()}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusBadge(status: task.status),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '任务 #${task.id} · ${formatDateTime(task.createdAt)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (task.errorMsg != null && task.errorMsg!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  task.errorMsg!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
              const SizedBox(height: 4),
              Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                runSpacing: 0,
                children: [
                  if (task.status == 'QUEUED')
                    TextButton(
                      onPressed: actionsDisabled ? null : () => _cancel(task),
                      child: const Text('取消'),
                    ),
                  if (task.status == 'FAILED')
                    TextButton(
                      onPressed: actionsDisabled ? null : () => _retry(task),
                      child: const Text('重试'),
                    ),
                  if (task.canDownload)
                    TextButton.icon(
                      onPressed: actionsDisabled ? null : () => _download(task),
                      icon: busy
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.download, size: 18),
                      label: const Text('下载'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _footer() {
    final theme = Theme.of(context);
    if (_tasks.isEmpty) return const SizedBox(height: 24);
    if (_hasMore) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(0, 4, 0, 24),
        child: Column(
          children: [
            Text(
              '已加载 ${_tasks.length} / 共 $_total 项',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _loadingMore ? null : _loadMore,
              icon: _loadingMore
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.expand_more),
              label: Text(_loadingMore ? '加载中…' : '加载更多'),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 4, 0, 24),
      child: Center(
        child: Text(
          '已加载全部 ${_tasks.length} 项',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
