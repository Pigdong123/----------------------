import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/api/api_exception.dart';
import '../core/utils/download_helper.dart';
import '../core/utils/formatters.dart';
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
  final _service = TaskService();
  Timer? _timer;
  List<ConvertTask> _tasks = [];
  bool _loading = false;
  String? _error;
  String? _status;
  int? _busyTaskId;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (mounted && !_loading) _load(silent: true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final page = await _service.list(
        pageNum: 1,
        pageSize: 50,
        status: _status,
      );
      if (!mounted) return;
      setState(() => _tasks = page.records);
    } on ApiException catch (error) {
      if (mounted && !silent) setState(() => _error = error.message);
    } catch (error) {
      if (mounted && !silent) setState(() => _error = '加载失败：$error');
    } finally {
      if (mounted && !silent) setState(() => _loading = false);
    }
  }

  Future<void> _download(ConvertTask task) async {
    setState(() => _busyTaskId = task.id);
    try {
      final bytes = await _service.download(task.id);
      final filename = 'result_${task.id}.${task.targetFormat}';
      final path = await saveDownload(
        bytes,
        filename,
        'application/octet-stream',
      );
      if (!mounted) return;
      showSnack(context, path == null ? '已开始下载 $filename' : '已保存到 $path');
      _load(silent: true);
    } on ApiException catch (error) {
      if (mounted) showSnack(context, error.message);
    } catch (error) {
      if (mounted) showSnack(context, '下载失败：$error');
    } finally {
      if (mounted) setState(() => _busyTaskId = null);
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
                  child: _tasks.isEmpty
                      ? ListView(
                          children: const [
                            SizedBox(height: 120),
                            EmptyView(
                              message: '还没有转换任务，先去上传一个文件吧',
                              icon: Icons.task_alt,
                            ),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                          itemCount: _tasks.length,
                          itemBuilder: (context, index) =>
                              _taskCard(_tasks[index]),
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
        onSelected: (_) {
          setState(() => _status = status);
          _load();
        },
      ),
    );
  }

  Widget _taskCard(ConvertTask task) {
    final busy = _busyTaskId == task.id;
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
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
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${task.sourceFileName} → ${task.targetFormat.toUpperCase()}',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  StatusBadge(status: task.status),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '任务 #${task.id} · ${formatDateTime(task.createdAt)}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              if (task.errorMsg != null && task.errorMsg!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  task.errorMsg!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ],
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (task.status == 'QUEUED')
                    TextButton(
                      onPressed: busy ? null : () => _cancel(task),
                      child: const Text('取消'),
                    ),
                  if (task.status == 'FAILED')
                    TextButton(
                      onPressed: busy ? null : () => _retry(task),
                      child: const Text('重试'),
                    ),
                  if (task.canDownload)
                    TextButton.icon(
                      onPressed: busy ? null : () => _download(task),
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
}
