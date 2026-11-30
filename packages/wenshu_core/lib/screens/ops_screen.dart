import 'package:material_ui/material_ui.dart';

import '../core/api/api_exception.dart';
import '../core/utils/formatters.dart';
import '../core/utils/json_utils.dart';
import '../core/widgets/common_widgets.dart';
import '../core/widgets/home_app_bar.dart';
import '../services/ops_service.dart';

class OpsScreen extends StatefulWidget {
  const OpsScreen({super.key});

  @override
  State<OpsScreen> createState() => _OpsScreenState();
}

class _OpsScreenState extends State<OpsScreen> {
  final _service = OpsService();
  Map<String, dynamic> _queue = {};
  Map<String, dynamic> _engines = {};
  Map<String, dynamic> _storage = {};
  Map<String, dynamic> _overview = {};
  bool _loading = true;
  bool _cleaning = false;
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
      final queue = await _service.queue();
      final engines = await _service.engines();
      final storage = await _service.storage();
      final overview = await _service.overview();
      if (!mounted) return;
      setState(() {
        _queue = queue;
        _engines = engines;
        _storage = storage;
        _overview = overview;
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = '加载失败：$error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _cleanup() async {
    setState(() => _cleaning = true);
    try {
      final result = await _service.cleanup();
      if (!mounted) return;
      showSnack(
        context,
        '清理完成：文件 ${asInt(result['expiredFiles'])} 个，'
        '任务 ${asInt(result['expiredTasks'])} 个',
      );
      _load();
    } on ApiException catch (error) {
      if (mounted) showSnack(context, error.message);
    } catch (error) {
      if (mounted) showSnack(context, '清理失败：$error');
    } finally {
      if (mounted) setState(() => _cleaning = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const HomeAppBar(title: '运维端'),
      body: _loading
          ? const LoadingView()
          : _error != null
          ? ErrorView(message: _error!, onRetry: _load)
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  SectionCard(
                    title: '队列监控',
                    actions: [
                      IconButton(
                        onPressed: _load,
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        InfoRow(
                          label: '排队任务',
                          value: asString(_queue['queuedCount'], '0'),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: asList(_queue['snapshot'])
                              .map(
                                (id) => Chip(
                                  label: Text('任务 ${id.toString()}'),
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ),
                  ),
                  SectionCard(
                    title: '转换引擎',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        InfoRow(
                          label: '整体状态',
                          value: asBool(_engines['healthy']) ? '正常' : '异常',
                        ),
                        const SizedBox(height: 8),
                        ...asList(_engines['engines']).map(
                          (item) => Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text('• ${item.toString()}'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SectionCard(
                    title: '存储空间',
                    child: Column(
                      children: [
                        InfoRow(
                          label: '已用',
                          value: formatBytes(asInt(_storage['usedBytes'])),
                        ),
                        InfoRow(
                          label: '可用',
                          value: formatBytes(asInt(_storage['availableBytes'])),
                        ),
                      ],
                    ),
                  ),
                  SectionCard(
                    title: '系统总览',
                    child: Column(
                      children: [
                        InfoRow(
                          label: '近 7 天任务',
                          value: asString(_overview['tasksLast7d'], '0'),
                        ),
                        InfoRow(
                          label: '当前排队',
                          value: asString(_overview['queuedCount'], '0'),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: _cleaning ? null : _cleanup,
                    icon: const Icon(Icons.cleaning_services_outlined),
                    label: Text(_cleaning ? '清理中…' : '手动清理过期文件'),
                  ),
                ],
              ),
            ),
    );
  }
}
