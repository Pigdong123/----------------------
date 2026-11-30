import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api/api_exception.dart';
import '../core/utils/constants.dart';
import '../core/utils/formatters.dart';
import '../core/utils/json_utils.dart';
import '../core/utils/permissions.dart';
import '../core/widgets/common_widgets.dart';
import '../core/widgets/format_grid.dart';
import '../models/models.dart';
import '../services/file_service.dart';
import '../services/format_catalog_service.dart';
import '../services/task_service.dart';
import 'downloads_screen.dart';
import 'offline_screen.dart';
import 'task_detail_screen.dart';

class UploadScreen extends StatefulWidget {
  final FormatCatalogService? formatService;

  const UploadScreen({super.key, this.formatService});

  @override
  State<UploadScreen> createState() => _UploadScreenState();
}

class _UploadScreenState extends State<UploadScreen> {
  final _fileService = FileService();
  final _taskService = TaskService();
  late final FormatCatalogService _formatService;
  final _scrollController = ScrollController();
  final _formatKey = GlobalKey();

  FormatCatalog? _catalog;
  bool _formatsLoading = true;
  bool _formatsExpanded = false;
  String? _formatsError;

  bool _picking = false;
  bool _uploading = false;
  bool _creating = false;
  bool _batchBusy = false;
  double? _progress;
  String? _error;
  String? _fileName;
  String? _filePath;
  Uint8List? _bytes;
  int _fileSize = 0;
  UploadResponse? _upload;
  String? _target;
  Map<String, dynamic> _params = {};
  ConvertTask? _created;

  @override
  void initState() {
    super.initState();
    _formatService = widget.formatService ?? FormatCatalogService();
    _scrollController.addListener(_onHomeScroll);
    _loadFormats();
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onHomeScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onHomeScroll() {
    if (_formatsExpanded || !_scrollController.hasClients) return;
    if (_scrollController.offset > 24) {
      setState(() => _formatsExpanded = true);
    }
  }

  void _expandFormats({bool scrollTo = false}) {
    if (!_formatsExpanded) {
      setState(() => _formatsExpanded = true);
    }
    if (scrollTo) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _formatKey.currentContext;
        if (target != null) {
          Scrollable.ensureVisible(
            target,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
          );
        }
      });
    }
  }

  Future<void> _loadFormats() async {
    setState(() {
      _formatsLoading = true;
      _formatsError = null;
    });
    try {
      final catalog = await _formatService.fetch();
      if (mounted) setState(() => _catalog = catalog);
    } catch (_) {
      if (mounted) setState(() => _formatsError = '格式目录加载失败');
    } finally {
      if (mounted) setState(() => _formatsLoading = false);
    }
  }

  Future<void> _pickFile() async {
    await AppPermissions.ensureAndroidPermissions();
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final file = await FilePicker.pickFile(
        dialogTitle: '选择课程资源',
        type: FileType.custom,
        allowedExtensions: allowedExtensions,
      );
      if (file == null) return;
      final size = file.lengthSync() ?? await file.length() ?? 0;
      if (size > maxUploadBytes) {
        setState(() => _error = '文件超过 200MB 限制');
        return;
      }
      final path = file.path;
      final bytes = path == null ? await file.readAsBytes() : null;
      setState(() {
        _fileName = file.name;
        _filePath = path;
        _bytes = bytes;
        _fileSize = size;
        _upload = null;
        _created = null;
        _progress = null;
      });
      await _uploadFile();
    } catch (error) {
      if (mounted) setState(() => _error = '选择文件失败：$error');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _uploadFile() async {
    if (_fileName == null) return;
    setState(() {
      _uploading = true;
      _progress = 0;
      _error = null;
    });
    try {
      final response = await _fileService.upload(
        name: _fileName!,
        path: _filePath,
        bytes: _bytes,
        onProgress: (sent, total) {
          if (!mounted || total <= 0) return;
          setState(() => _progress = sent / total);
        },
      );
      if (!mounted) return;
      final targets = response.recommendedFormats.isNotEmpty
          ? response.recommendedFormats
          : (targetFormatsByExt[response.ext] ?? const <String>[]);
      setState(() {
        _upload = response;
        _target = targets.isNotEmpty ? targets.first : null;
        _params = defaultParamsFor(_target);
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = '上传失败：$error');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _createTask() async {
    final upload = _upload;
    final target = _target;
    if (upload == null || target == null) return;
    setState(() {
      _creating = true;
      _error = null;
    });
    try {
      final task = await _taskService.create(
        sourceFileId: upload.fileId,
        targetFormat: target,
        params: Map<String, dynamic>.from(_params),
      );
      if (!mounted) return;
      setState(() => _created = task);
      showSnack(context, '任务 #${task.id} 已创建');
    } on ApiException catch (error) {
      if (error.code == 1012) {
        await _showQueueFull(error.message);
      } else if (mounted) {
        setState(() => _error = error.message);
      }
    } catch (error) {
      if (mounted) setState(() => _error = '创建任务失败：$error');
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _showQueueFull(String message) async {
    if (!mounted) return;
    final choice = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('队列繁忙'),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
            child: Text(message),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialogContext, 'windows'),
            child: const ListTile(
              leading: Icon(Icons.desktop_windows_outlined),
              title: Text('Windows 下载'),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialogContext, 'android'),
            child: const ListTile(
              leading: Icon(Icons.android_outlined),
              title: Text('Android 下载'),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialogContext, 'offline'),
            child: const ListTile(
              leading: Icon(Icons.offline_bolt_outlined),
              title: Text('去离线页'),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialogContext, 'close'),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Text('知道了'),
            ),
          ),
        ],
      ),
    );
    if (!mounted || choice == null || choice == 'close') return;
    if (choice == 'offline') {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const OfflineScreen(pushed: true)),
      );
    } else {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => DownloadsScreen(platform: choice)),
      );
    }
  }

  Future<void> _pickBatch() async {
    await AppPermissions.ensureAndroidPermissions();
    setState(() {
      _batchBusy = true;
      _error = null;
    });
    try {
      final files = await FilePicker.pickFiles(
        dialogTitle: '批量选择课程资源',
        type: FileType.custom,
        allowedExtensions: allowedExtensions,
      );
      if (files.isEmpty) return;
      var ok = 0;
      var failed = 0;
      for (final file in files) {
        final size = file.lengthSync() ?? await file.length() ?? 0;
        if (size > maxUploadBytes) {
          failed++;
          continue;
        }
        final path = file.path;
        final bytes = path == null ? await file.readAsBytes() : null;
        try {
          final upload = await _fileService.upload(
            name: file.name,
            path: path,
            bytes: bytes,
          );
          final candidates = upload.recommendedFormats.isNotEmpty
              ? upload.recommendedFormats
              : (targetFormatsByExt[upload.ext] ?? const <String>[]);
          if (candidates.isEmpty) {
            failed++;
            continue;
          }
          await _taskService.create(
            sourceFileId: upload.fileId,
            targetFormat: candidates.first,
            params: defaultParamsFor(candidates.first),
          );
          ok++;
        } on ApiException catch (error) {
          if (error.code == 1012) {
            await _showQueueFull(error.message);
            break;
          }
          failed++;
        } catch (_) {
          failed++;
        }
      }
      if (mounted) {
        showSnack(context, '批量提交完成：成功 $ok，失败 $failed（按队列顺序执行）');
      }
    } catch (error) {
      if (mounted) setState(() => _error = '批量选择失败：$error');
    } finally {
      if (mounted) setState(() => _batchBusy = false);
    }
  }

  List<String> get _targets {
    final upload = _upload;
    if (upload == null) return const [];
    if (upload.recommendedFormats.isNotEmpty) return upload.recommendedFormats;
    return targetFormatsByExt[upload.ext] ?? const [];
  }

  Widget _homeBrand(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        children: [
          Icon(Icons.auto_stories, size: 56, color: scheme.primary),
          const SizedBox(height: 8),
          Text(
            '文枢',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '校园课程资源格式适配与转换',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _formatSection(BuildContext context) {
    final catalog = _catalog;
    return SectionCard(
      title: '支持的格式',
      actions: [
        if (catalog != null)
          Text(
            '共 ${catalog.total} 种',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
      ],
      child: _formatsLoading
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator()),
            )
          : _formatsError != null
          ? Column(
              children: [
                Text(
                  _formatsError!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: _loadFormats,
                  icon: const Icon(Icons.refresh),
                  label: const Text('重试'),
                ),
              ],
            )
          : FormatGrid(catalog: catalog ?? const FormatCatalog(
              total: 0,
              formats: [],
              grouped: {},
            )),
    );
  }

  Widget _formatHint(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        children: [
          Text(
            '向下滚动查看支持的格式',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          TextButton.icon(
            onPressed: () => _expandFormats(scrollTo: true),
            icon: const Icon(Icons.keyboard_arrow_down, size: 18),
            label: const Text('查看支持的格式'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final upload = _upload;
    final minHeight = MediaQuery.sizeOf(context).height + 96;
    return ListView(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: minHeight),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _homeBrand(context),
              SectionCard(
                title: '选择课程资源',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '支持课件、听力与图片：doc/docx/ppt/pptx、flac/wav/m4a、png/jpg/jpeg。',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _picking || _uploading ? null : _pickFile,
                          icon: const Icon(Icons.attach_file),
                          label: Text(_picking ? '正在打开文件选择器…' : '选择文件'),
                        ),
                        TextButton.icon(
                          onPressed: _picking || _uploading || _batchBusy
                              ? null
                              : _pickBatch,
                          icon: _batchBusy
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.library_add_outlined),
                          label: Text(
                            _batchBusy ? '批量提交中…' : '批量提交（顺序）',
                          ),
                        ),
                      ],
                    ),
                    if (_fileName != null) ...[
                      const SizedBox(height: 12),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.insert_drive_file_outlined),
                        title: Text(_fileName!),
                        subtitle: Text(formatBytes(_fileSize)),
                        trailing: _uploading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : (upload == null
                                  ? TextButton(
                                      onPressed: _pickFile,
                                      child: const Text('重新上传'),
                                    )
                                  : const Icon(
                                      Icons.check_circle,
                                      color: Color(0xFF43A047),
                                    )),
                      ),
                      if (_uploading) ...[
                        const SizedBox(height: 8),
                        LinearProgressIndicator(value: _progress),
                        const SizedBox(height: 4),
                        Text(
                          _progress == null
                              ? '上传中…'
                              : '上传 ${formatPercent(_progress)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ],
                ),
              ),
              if (upload != null)
                SectionCard(
                  title: '转换设置',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'AI 推荐：${upload.recommendedFormats.join('、')}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                          Text(
                            upload.remainingQuota < 0
                                ? '剩余配额 不限'
                                : '剩余配额 ${upload.remainingQuota}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        key: ValueKey('target-${_upload?.fileId}-$_target'),
                        initialValue: _targets.contains(_target)
                            ? _target
                            : null,
                        decoration: const InputDecoration(
                          labelText: '目标格式',
                          prefixIcon: Icon(Icons.swap_horiz),
                        ),
                        items: _targets
                            .map(
                              (format) => DropdownMenuItem(
                                value: format,
                                child: Text(format.toUpperCase()),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value == null) return;
                          setState(() {
                            _target = value;
                            _params = defaultParamsFor(value);
                          });
                        },
                      ),
                      const SizedBox(height: 8),
                      ..._buildParamFields(),
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        onPressed: _creating || _target == null
                            ? null
                            : _createTask,
                        icon: _creating
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.play_arrow),
                        label: Text(_creating ? '创建中…' : '创建转换任务'),
                      ),
                    ],
                  ),
                ),
              if (_error != null)
                Card(
                  elevation: 0,
                  color: Theme.of(context).colorScheme.errorContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                ),
              if (_created != null)
                SectionCard(
                  title: '任务已创建',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('任务 #${_created!.id}'),
                        subtitle: Text(
                          '${_created!.sourceFileName} → ${_created!.targetFormat.toUpperCase()}',
                        ),
                        trailing: StatusBadge(status: _created!.status),
                      ),
                      const SizedBox(height: 8),
                      FilledButton.tonal(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  TaskDetailScreen(taskId: _created!.id),
                            ),
                          );
                        },
                        child: const Text('查看任务详情'),
                      ),
                    ],
                  ),
                ),
              if (!_formatsExpanded)
                _formatHint(context)
              else
                KeyedSubtree(key: _formatKey, child: _formatSection(context)),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _buildParamFields() {
    final schema = paramSchemaFor(_target);
    if (schema.isEmpty) return const [];
    return schema.entries.map((entry) {
      final key = entry.key;
      final definition = entry.value;
      final label = asString(definition['label'], key);
      if (definition['type'] == 'enum') {
        final options = asList(definition['enum'])
            .map((item) => item.toString())
            .toList();
        final value = _params[key]?.toString() ?? asString(definition['default']);
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: DropdownButtonFormField<String>(
            key: ValueKey('param-$key-$_target'),
            initialValue: options.contains(value) ? value : null,
            decoration: InputDecoration(labelText: label),
            items: options
                .map(
                  (option) =>
                      DropdownMenuItem(value: option, child: Text(option)),
                )
                .toList(),
            onChanged: (value) {
              if (value != null) setState(() => _params[key] = value);
            },
          ),
        );
      }
      if (definition['type'] == 'integer') {
        final min = asDouble(definition['min'], 0);
        final max = asDouble(definition['max'], 100);
        final value =
            asInt(_params[key], asInt(definition['default'], 80))
                .toDouble()
                .clamp(min, max)
                .toDouble();
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$label：${value.round()}', style: Theme.of(context).textTheme.bodySmall),
              Slider(
                value: value,
                min: min,
                max: max,
                divisions: (max - min).round().clamp(1, 100),
                label: value.round().toString(),
                onChanged: (v) => setState(() => _params[key] = v.round()),
              ),
            ],
          ),
        );
      }
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TextFormField(
          initialValue: _params[key]?.toString(),
          decoration: InputDecoration(labelText: label),
          onChanged: (value) => _params[key] = value,
        ),
      );
    }).toList();
  }
}
