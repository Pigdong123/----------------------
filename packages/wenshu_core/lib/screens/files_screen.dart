import 'package:material_ui/material_ui.dart';

import '../core/api/api_exception.dart';
import '../core/utils/formatters.dart';
import '../core/widgets/common_widgets.dart';
import '../models/models.dart';
import '../services/file_service.dart';

class FilesScreen extends StatefulWidget {
  const FilesScreen({super.key});

  @override
  State<FilesScreen> createState() => _FilesScreenState();
}

class _FilesScreenState extends State<FilesScreen> {
  final _service = FileService();
  List<FileRecord> _files = [];
  bool _loading = false;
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
      setState(() => _files = page.records);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = '加载失败：$error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _delete(FileRecord file) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除文件'),
        content: Text('确定删除「${file.originalName}」吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _service.delete(file.id);
      if (mounted) showSnack(context, '已删除');
      _load();
    } on ApiException catch (error) {
      if (mounted) showSnack(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingView();
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    return RefreshIndicator(
      onRefresh: _load,
      child: _files.isEmpty
          ? ListView(
              children: const [
                SizedBox(height: 120),
                EmptyView(message: '还没有上传过文件', icon: Icons.folder_open),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _files.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final file = _files[index];
                return Card(
                  elevation: 0,
                  margin: EdgeInsets.zero,
                  child: ListTile(
                    leading: CircleAvatar(
                      child: Text(
                        file.ext.isEmpty
                            ? '?'
                            : file.ext.substring(0, 1).toUpperCase(),
                      ),
                    ),
                    title: Text(file.originalName),
                    subtitle: Text(
                      '${formatBytes(file.size)} · ${file.status} · '
                      '过期于 ${formatDateTime(file.expireAt)}',
                    ),
                    trailing: IconButton(
                      tooltip: '删除',
                      onPressed: () => _delete(file),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
