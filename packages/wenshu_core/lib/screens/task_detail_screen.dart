import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/api/api_exception.dart';
import '../core/utils/download_helper.dart';
import '../core/utils/formatters.dart';
import '../core/widgets/common_widgets.dart';
import '../core/widgets/home_app_bar.dart';
import '../models/models.dart';
import '../services/feedback_service.dart';
import '../services/task_service.dart';

class TaskDetailScreen extends StatefulWidget {
  final int taskId;

  const TaskDetailScreen({super.key, required this.taskId});

  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen> {
  final _taskService = TaskService();
  final _feedbackService = FeedbackService();
  final _comment = TextEditingController();

  ConvertTask? _task;
  bool _loading = true;
  bool _downloading = false;
  bool _submittingFeedback = false;
  String? _error;
  int _rating = 5;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) {
      final task = _task;
      if (mounted && task != null && !task.isTerminal) _load(silent: true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _comment.dispose();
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
      final task = await _taskService.detail(widget.taskId);
      if (!mounted) return;
      setState(() => _task = task);
    } on ApiException catch (error) {
      if (mounted && !silent) setState(() => _error = error.message);
    } catch (error) {
      if (mounted && !silent) setState(() => _error = '加载失败：$error');
    } finally {
      if (mounted && !silent) setState(() => _loading = false);
    }
  }

  Future<void> _download() async {
    final task = _task;
    if (task == null) return;
    setState(() => _downloading = true);
    try {
      final bytes = await _taskService.download(task.id);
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
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _retry() async {
    try {
      await _taskService.retry(widget.taskId);
      if (mounted) showSnack(context, '已重新排队');
      _load(silent: true);
    } on ApiException catch (error) {
      if (mounted) showSnack(context, error.message);
    }
  }

  Future<void> _cancel() async {
    try {
      await _taskService.cancel(widget.taskId);
      if (mounted) showSnack(context, '已取消任务');
      _load(silent: true);
    } on ApiException catch (error) {
      if (mounted) showSnack(context, error.message);
    }
  }

  Future<void> _submitFeedback() async {
    setState(() => _submittingFeedback = true);
    try {
      await _feedbackService.submit(
        taskId: widget.taskId,
        rating: _rating,
        comment: _comment.text.trim(),
      );
      if (!mounted) return;
      _comment.clear();
      showSnack(context, '反馈已提交，感谢你的评价');
    } on ApiException catch (error) {
      if (mounted) showSnack(context, error.message);
    } catch (error) {
      if (mounted) showSnack(context, '提交失败：$error');
    } finally {
      if (mounted) setState(() => _submittingFeedback = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const HomeAppBar(title: '任务详情'),
      body: _loading
          ? const LoadingView()
          : _error != null
          ? ErrorView(message: _error!, onRetry: _load)
          : _buildBody(_task!),
    );
  }

  Widget _buildBody(ConvertTask task) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SectionCard(
          title: '任务 #${task.id}',
          actions: [StatusBadge(status: task.status)],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InfoRow(label: '源文件', value: task.sourceFileName),
              InfoRow(label: '目标格式', value: task.targetFormat.toUpperCase()),
              InfoRow(label: '创建时间', value: formatDateTime(task.createdAt)),
              InfoRow(label: '完成时间', value: formatDateTime(task.finishedAt)),
              InfoRow(label: '重试次数', value: task.retryCount.toString()),
              InfoRow(
                label: '转换参数',
                value: task.params?.toString() ?? '-',
              ),
            ],
          ),
        ),
        if (task.errorMsg != null && task.errorMsg!.isNotEmpty)
          SectionCard(
            title: '失败原因',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(task.errorMsg!),
                if (task.diagnosis != null && task.diagnosis!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'AI 诊断：${task.diagnosis}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        Row(
          children: [
            if (task.canDownload)
              Expanded(
                child: FilledButton.icon(
                  onPressed: _downloading ? null : _download,
                  icon: _downloading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.download),
                  label: Text(_downloading ? '下载中…' : '下载结果'),
                ),
              ),
            if (task.status == 'FAILED') ...[
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: _retry,
                  icon: const Icon(Icons.refresh),
                  label: const Text('重试'),
                ),
              ),
            ],
            if (task.status == 'QUEUED') ...[
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _cancel,
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('取消'),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: '反馈与评分',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: List.generate(5, (index) {
                  final value = index + 1;
                  return IconButton(
                    onPressed: () => setState(() => _rating = value),
                    icon: Icon(
                      value <= _rating ? Icons.star : Icons.star_border,
                      color: const Color(0xFFF9A825),
                    ),
                  );
                }),
              ),
              TextField(
                controller: _comment,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: '评语（可选）',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.tonal(
                  onPressed: _submittingFeedback ? null : _submitFeedback,
                  child: Text(_submittingFeedback ? '提交中…' : '提交反馈'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
