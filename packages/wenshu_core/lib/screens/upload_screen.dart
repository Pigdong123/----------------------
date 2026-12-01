import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api/api_exception.dart';
import '../core/state/app_route_observer.dart';
import '../core/state/app_scope.dart';
import '../core/state/format_preferences_controller.dart';
import '../core/state/home_controller.dart';
import '../core/state/pending_workspace_controller.dart';
import '../core/utils/constants.dart';
import '../core/utils/formatters.dart';
import '../core/utils/permissions.dart';
import '../core/web/web_file_drop.dart';
import '../core/widgets/common_widgets.dart';
import '../core/widgets/file_basket_style.dart';
import '../core/widgets/format_grid.dart';
import '../core/widgets/format_preferences_dialog.dart';
import '../models/models.dart';
import '../services/file_service.dart';
import '../services/format_catalog_service.dart';
import '../services/task_service.dart';
import 'offline_screen.dart';

class UploadScreen extends StatefulWidget {
  final FormatCatalogService? formatService;
  final FileService? fileService;
  final TaskService? taskService;

  const UploadScreen({
    super.key,
    this.formatService,
    this.fileService,
    this.taskService,
  });

  @override
  State<UploadScreen> createState() => _UploadScreenState();
}

class _PendingFile {
  final String id;
  final String name;
  final String ext;
  final int size;
  final String category;
  final String? path;
  final Uint8List? bytes;

  String status;
  String? error;
  String? target;
  int? fileId;
  List<String> targets;
  bool selected = false;
  bool duplicate = false;

  _PendingFile({
    required this.id,
    required this.name,
    required this.ext,
    required this.size,
    required this.category,
    required this.path,
    required this.bytes,
    required this.status,
    required this.targets,
  });

  bool get invalid => category == 'invalid';
  bool get canSelect => !invalid;
  bool get uploaded => status == 'uploaded' || status == 'created';
  bool get needsTarget => status == 'uploaded' && target == null;
}

class _UploadScreenState extends State<UploadScreen> with RouteAware {
  late final FileService _fileService;
  late final TaskService _taskService;
  late final FormatCatalogService _formatService;
  late final WebFileDropController _webDrop;
  final _scrollController = ScrollController();
  final _formatKey = GlobalKey();

  bool _dragActive = false;
  bool _uploadHovered = false;
  bool _suppressScrollExpand = false;
  bool _picking = false;
  bool _startingBatch = false;
  bool _multiSelectMode = false;
  bool _basketVisible = false;
  bool _highlightMissingTargets = false;
  final Set<String> _collapsedCategories = {'invalid'};
  String? _hoveredId;

  FormatCatalog? _catalog;
  bool _formatsLoading = true;
  bool _formatsExpanded = false;
  String? _formatsError;
  String? _error;
  String? _batchTarget;
  final List<_PendingFile> _pending = [];
  final Set<String> _selected = {};

  @override
  void initState() {
    super.initState();
    _fileService = widget.fileService ?? FileService();
    _taskService = widget.taskService ?? TaskService();
    _formatService = widget.formatService ?? FormatCatalogService();
    _webDrop = WebFileDropController(
      onActive: _onDragActive,
      onFiles: _onDroppedFiles,
    );
    _scrollController.addListener(_onHomeScroll);
    HomeController.tabIndex.addListener(_onHomeTabChanged);
    FormatPreferencesController.instance.addListener(_onPreferencesChanged);
    PendingWorkspaceController.register(
      onAddFile: () {
        _pickFiles();
      },
      onClear: _clearPending,
    );
    _syncPendingWorkspace();
    _loadFormats();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    FormatPreferencesController.instance.load(
      isGuest: AppScope.maybeRead(context)?.isGuest ?? true,
    );
    final route = ModalRoute.of(context);
    if (route is PageRoute) {
      appRouteObserver.subscribe(this, route);
    }
  }

  @override
  void didPushNext() {
    _collapseFormats();
    _hideEmptyBasketOnReenter();
  }

  @override
  void didPopNext() {
    _collapseFormats();
    _hideEmptyBasketOnReenter();
  }

  void _onPreferencesChanged() {
    if (mounted) setState(() {});
  }

  void _hideEmptyBasketOnReenter() {
    if (_pending.isEmpty && _basketVisible) {
      setState(() => _basketVisible = false);
    }
  }

  @override
  void dispose() {
    appRouteObserver.unsubscribe(this);
    HomeController.tabIndex.removeListener(_onHomeTabChanged);
    FormatPreferencesController.instance.removeListener(_onPreferencesChanged);
    PendingWorkspaceController.unregister();
    _webDrop.dispose();
    _scrollController.removeListener(_onHomeScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onHomeTabChanged() {
    _collapseFormats();
    _hideEmptyBasketOnReenter();
  }

  void _syncPendingWorkspace() {
    PendingWorkspaceController.update(_pending.length);
  }

  void _clearPending() {
    setState(() {
      _pending.clear();
      _selected.clear();
      _multiSelectMode = false;
    });
    PendingWorkspaceController.multiSelect.value = false;
    _syncPendingWorkspace();
  }

  void _setMultiSelect(bool value) {
    setState(() {
      _multiSelectMode = value;
      if (!value) {
        _selected.clear();
        for (final item in _pending) {
          item.selected = false;
        }
      }
    });
    PendingWorkspaceController.multiSelect.value = value;
  }

  void _collapseFormats() {
    _suppressScrollExpand = true;
    if (_formatsExpanded) {
      setState(() => _formatsExpanded = false);
    }
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
    Future<void>.microtask(() {
      _suppressScrollExpand = false;
    });
  }

  void _onDragActive(bool active) {
    if (!mounted || HomeController.tabIndex.value != 0) return;
    if (_dragActive != active) setState(() => _dragActive = active);
  }

  Future<void> _onDroppedFiles(List<WebDroppedFile> files) async {
    if (!mounted || HomeController.tabIndex.value != 0 || files.isEmpty) return;
    await _addIncoming([
      for (final file in files)
        _IncomingFile(
          name: file.name,
          path: null,
          bytes: file.bytes,
          size: file.size,
        ),
    ]);
  }

  void _onHomeScroll() {
    if (_suppressScrollExpand ||
        _formatsExpanded ||
        !_scrollController.hasClients) {
      return;
    }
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
            duration: const Duration(milliseconds: 420),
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
      if (mounted) {
        setState(() {
          _catalog = catalog;
          for (final item in _pending) {
            if (!item.invalid) item.targets = _targetOptionsFor(item.ext);
          }
        });
      }
    } catch (_) {
      if (mounted) setState(() => _formatsError = '格式目录加载失败');
    } finally {
      if (mounted) setState(() => _formatsLoading = false);
    }
  }

  List<String> _targetOptionsFor(String ext) {
    final catalog = _catalog;
    if (catalog != null) {
      final values = <String>{};
      for (final option in catalog.formats) {
        if (option.sourceExt.toLowerCase() == ext && option.available) {
          values.add(option.targetExt.toLowerCase());
        }
      }
      if (values.isNotEmpty) return values.toList()..sort();
    }
    return List<String>.from(targetFormatsByExt[ext] ?? const <String>[]);
  }

  Future<void> _pickFiles() async {
    await AppPermissions.ensureAndroidPermissions();
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final files = await FilePicker.pickFiles(
        dialogTitle: '选择课程资源（可多选）',
        type: FileType.custom,
        allowedExtensions: allowedExtensions,
      );
      final incoming = <_IncomingFile>[];
      for (final file in files) {
        final size = file.lengthSync() ?? await file.length() ?? 0;
        final path = file.path;
        final bytes = path == null ? await file.readAsBytes() : null;
        incoming.add(
          _IncomingFile(
            name: file.name,
            path: path,
            bytes: bytes,
            size: size,
          ),
        );
      }
      await _addIncoming(incoming);
    } catch (error) {
      if (mounted) setState(() => _error = '选择文件失败：$error');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _addIncoming(List<_IncomingFile> incoming) async {
    if (!mounted || incoming.isEmpty) return;
    final session = AppScope.maybeRead(context);
    final guest = session?.isGuest ?? true;
    final maxFiles = guest ? guestBatchMaxFiles : 0;
    final maxTotal = guest ? guestBatchMaxTotalBytes : memberBatchMaxTotalBytes;
    var currentCount = _pending.where((item) => !item.invalid).length;
    var currentBytes = _pending
        .where((item) => !item.invalid)
        .fold<int>(0, (sum, item) => sum + item.size);
    final additions = <_PendingFile>[];
    final knownNames = <String>{
      for (final item in _pending) item.name.toLowerCase(),
    };
    final stamp = DateTime.now().microsecondsSinceEpoch;
    var index = 0;

    for (final file in incoming) {
      index++;
      final ext = extOf(file.name);
      final category = pendingCategoryForExt(ext);
      final normalizedName = file.name.toLowerCase();
      final duplicate = knownNames.contains(normalizedName);
      knownNames.add(normalizedName);
      final item = _PendingFile(
        id: '$stamp-$index',
        name: file.name,
        ext: ext,
        size: file.size,
        category: category,
        path: file.path,
        bytes: file.bytes,
        status: 'uploading',
        targets: category == 'invalid' ? const [] : _targetOptionsFor(ext),
      )..duplicate = duplicate;

      if (category == 'invalid') {
        item
          ..status = 'invalid'
          ..error = '不支持的格式';
      } else if (file.size > maxUploadBytes) {
        item
          ..status = 'failed'
          ..error = '文件超过 200MB';
      } else if (guest && currentCount >= maxFiles) {
        item
          ..status = 'failed'
          ..error = '访客单次最多 $maxFiles 个文件';
      } else if (currentBytes + file.size > maxTotal) {
        item
          ..status = 'failed'
          ..error = '文件总大小超过 ${maxTotal ~/ (1024 * 1024)}MB';
      } else {
        currentCount++;
        currentBytes += file.size;
      }
      additions.add(item);
    }

    if (!mounted) return;
    setState(() {
      _pending.addAll(additions);
      if (additions.isNotEmpty) _basketVisible = true;
      _error = null;
    });
    _syncPendingWorkspace();

    for (final item in additions.where((item) => item.status == 'uploading')) {
      await _uploadPending(item);
    }
  }

  Future<void> _uploadPending(_PendingFile item) async {
    try {
      final response = await _fileService.upload(
        name: item.name,
        path: item.path,
        bytes: item.bytes,
      );
      if (!mounted) return;
      setState(() {
        item
          ..fileId = response.fileId
          ..targets = _targetOptionsFor(response.ext)
          ..status = 'uploaded';
        if (item.targets.isEmpty) {
          item.error = '没有可用目标格式';
        }
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        item
          ..status = 'failed'
          ..error = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        item
          ..status = 'failed'
          ..error = '上传失败：$error';
      });
    }
  }

  void _setTarget(_PendingFile item, String? target) {
    setState(() {
      item.target = target;
      item.error = null;
      _error = null;
      if (_pending
          .where((entry) => entry.status == 'uploaded')
          .every((entry) => entry.target != null)) {
        _highlightMissingTargets = false;
      }
    });
  }

  void _toggleSelected(_PendingFile item) {
    setState(() {
      if (_selected.contains(item.id)) {
        _selected.remove(item.id);
        item.selected = false;
      } else {
        _selected.add(item.id);
        item.selected = true;
      }
    });
  }

  List<_PendingFile> get _selectedItems =>
      _pending.where((item) => _selected.contains(item.id)).toList();

  List<_PendingFile> get _selectedConvertible => _selectedItems
      .where(
        (item) =>
            item.status == 'uploaded' &&
            item.fileId != null &&
            item.targets.isNotEmpty,
      )
      .toList();

  String? get _batchTargetBlockReason {
    final selected = _selectedItems;
    if (selected.isEmpty) return '请选择文件';
    if (selected.length != _selectedConvertible.length) {
      return '选中项包含不可转换文件，批量目标不可用';
    }
    if (_commonTargets.isEmpty) return '选中项没有共同有效目标格式';
    return null;
  }

  List<String> get _commonTargets {
    final selected = _selectedConvertible;
    if (selected.isEmpty) return const [];
    final values = selected
        .map((item) => item.targets.toSet())
        .reduce((a, b) => a.intersection(b));
    return values.toList()..sort();
  }

  Future<void> _chooseBatchTarget() async {
    final reason = _batchTargetBlockReason;
    if (reason != null) {
      showSnack(context, reason);
      return;
    }
    final target = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('批量目标格式'),
        children: [
          for (final value in _commonTargets)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogContext, value),
              child: Text(value.toUpperCase()),
            ),
        ],
      ),
    );
    if (target == null || !mounted) return;
    _batchTarget = target;
    _applyBatchTarget();
  }

  void _applyBatchTarget() {
    final target = _batchTarget;
    if (target == null || _selected.isEmpty) return;
    var applied = 0;
    var skipped = 0;
    setState(() {
      for (final item in _selectedItems) {
        if (item.targets.contains(target)) {
          item.target = target;
          item.error = null;
          applied++;
        } else {
          item.error = '目标格式不可用：${target.toUpperCase()}';
          skipped++;
        }
      }
      _batchTarget = null;
    });
    showSnack(context, '批量赋值：成功 $applied，跳过 $skipped');
  }

  Future<void> _batchDelete() async {
    final selected = _selectedItems;
    if (selected.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('批量删除文件篮项'),
        content: Text('确定删除 ${selected.length} 个文件篮项？不会删除已创建的后端任务。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _pending.removeWhere((item) => _selected.contains(item.id));
      _selected.clear();
      if (_pending.isEmpty) _multiSelectMode = false;
    });
    PendingWorkspaceController.multiSelect.value = _multiSelectMode;
    _syncPendingWorkspace();
  }

  void _clearSelection() {
    setState(() {
      _selected.clear();
      for (final item in _pending) {
        item.selected = false;
      }
    });
  }

  void _toggleSelectAll() {
    final all = _pending.isNotEmpty && _selected.length == _pending.length;
    setState(() {
      if (all) {
        _selected.clear();
        for (final item in _pending) {
          item.selected = false;
        }
      } else {
        for (final item in _pending) {
          _selected.add(item.id);
          item.selected = true;
        }
      }
    });
  }

  void _removePending(_PendingFile item) {
    setState(() {
      _pending.removeWhere((entry) => entry.id == item.id);
      _selected.remove(item.id);
    });
    _syncPendingWorkspace();
  }

  Future<void> _startBatch() async {
    final uploaded = _pending
        .where((item) => item.status == 'uploaded' && item.fileId != null)
        .toList();
    final missing = uploaded.where((item) => item.target == null).toList();
    if (missing.isNotEmpty) {
      setState(() {
        _highlightMissingTargets = true;
        _error = '请先为所有有效文件选择目标格式（${missing.length} 项未选）';
      });
      return;
    }
    if (uploaded.isEmpty) {
      setState(() => _error = '没有可转换的有效文件');
      return;
    }

    setState(() {
      _startingBatch = true;
      _error = null;
    });
    try {
      final result = await _taskService.createBatch(
        items: [
          for (final item in uploaded)
            {
              'clientItemId': item.id,
              'sourceFileId': item.fileId,
              'targetFormat': item.target,
              'params': defaultParamsFor(item.target),
            },
        ],
      );
      if (!mounted) return;
      final byId = {for (final item in result.items) item.clientItemId: item};
      var queueFull = false;
      setState(() {
        for (final item in uploaded) {
          final outcome = byId[item.id];
          if (outcome == null) continue;
          if (outcome.success) {
            item
              ..status = 'created'
              ..error = outcome.taskId == null ? null : '任务 #${outcome.taskId}';
          } else {
            item
              ..status = 'failed'
              ..error = outcome.message ?? '创建失败';
            if (outcome.errorCode == 1012) queueFull = true;
          }
        }
        _selected.clear();
        for (final item in _pending) {
          item.selected = false;
        }
      });
      showSnack(
        context,
        result.batchId == null
            ? '批次未创建：${result.created} 成功 / ${result.failed} 失败'
            : '批次 #${result.batchId}：${result.created} 成功 / ${result.failed} 失败',
      );
      if (queueFull) _showQueueFull('部分任务因队列繁忙未创建');
    } on ApiException catch (error) {
      if (error.code == 1012) {
        await _showQueueFull(error.message);
      } else if (mounted) {
        setState(() => _error = error.message);
      }
    } catch (error) {
      if (mounted) setState(() => _error = '创建批次失败：$error');
    } finally {
      if (mounted) setState(() => _startingBatch = false);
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
    if (!mounted || choice != 'offline') return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const OfflineScreen(pushed: true)),
    );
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
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: _loadFormats,
                  icon: const Icon(Icons.refresh),
                  label: const Text('重试'),
                ),
              ],
            )
          : FormatGrid(
              catalog: catalog ??
                  const FormatCatalog(total: 0, formats: [], grouped: {}),
            ),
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

  Widget _formatDisclosure(BuildContext context) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 480),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        layoutBuilder: (currentChild, previousChildren) => Stack(
          alignment: Alignment.topCenter,
          children: [
            ...previousChildren,
            ?currentChild,
          ],
        ),
        child: _formatsExpanded
            ? KeyedSubtree(
                key: const ValueKey('formats-expanded'),
                child: _formatSection(context),
              )
            : KeyedSubtree(
                key: const ValueKey('formats-collapsed'),
                child: _formatHint(context),
              ),
      ),
    );
  }

  Widget _emptyHero(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final highlighted = _dragActive || _uploadHovered;
    return MouseRegion(
      cursor: SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _uploadHovered = true),
      onExit: (_) => setState(() => _uploadHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: _dragActive
              ? scheme.primaryContainer.withValues(alpha: 0.7)
              : highlighted
              ? scheme.surfaceContainerHigh
              : scheme.surfaceContainerHighest.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: highlighted ? scheme.primary : scheme.outlineVariant,
            width: highlighted ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(
              _dragActive
                  ? Icons.file_download_outlined
                  : Icons.cloud_upload_outlined,
              size: 48,
              color: highlighted ? scheme.primary : scheme.onSurfaceVariant,
            ),
            const SizedBox(height: 10),
            Text(
              _dragActive ? '松开即可加入文件篮' : '拖拽文件到此处，或选择文件',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '支持多文件；先进入文件篮，再选择目标格式。',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _picking ? null : _pickFiles,
              icon: const Icon(Icons.attach_file),
              label: Text(_picking ? '正在选择…' : '选择文件'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pendingSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _dropBar(context),
        const SizedBox(height: 8),
        _fileBasket(context),
        const SizedBox(height: 8),
        _pendingControls(context),
      ],
    );
  }

  Widget _dropBar(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final highlighted = _dragActive || _uploadHovered;
    return MouseRegion(
      cursor: SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _uploadHovered = true),
      onExit: (_) => setState(() => _uploadHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: _dragActive
              ? scheme.primaryContainer.withValues(alpha: 0.65)
              : highlighted
              ? scheme.surfaceContainerHigh
              : scheme.surfaceContainerHighest.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: highlighted ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        child: Row(
          children: [
            Icon(
              _dragActive
                  ? Icons.file_download_outlined
                  : Icons.drag_indicator,
              color: highlighted ? scheme.primary : scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _dragActive
                    ? '松开即可加入文件篮'
                    : '拖拽文件到此处，或选择文件',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: _picking ? null : _pickFiles,
              icon: const Icon(Icons.attach_file, size: 18),
              label: Text(_picking ? '选择中…' : '选择文件'),
            ),
          ],
        ),
      ),
    );
  }

  List<({String key, String label, List<_PendingFile> items, bool invalid})>
      _basketGroups() {
    final prefs = FormatPreferencesController.instance.value;
    final map = <String, List<_PendingFile>>{};
    final labels = <String, String>{};
    final invalid = <_PendingFile>[];
    for (final item in _pending) {
      if (item.invalid) {
        invalid.add(item);
        continue;
      }
      String? groupKey;
      for (final entry in formatEquivalenceGroups.entries) {
        if (prefs.enabledForGroup(entry.key) &&
            entry.value.contains(item.ext)) {
          groupKey = 'group:${entry.key}';
          labels[groupKey] = entry.value.map((e) => e.toUpperCase()).join('/');
          break;
        }
      }
      final key = groupKey ?? 'ext:${item.ext}';
      labels.putIfAbsent(key, () => item.ext.toUpperCase());
      map.putIfAbsent(key, () => []).add(item);
    }
    final orderedKeys = <String>[];
    for (final entry in formatEquivalenceGroups.entries) {
      final key = 'group:${entry.key}';
      if (map.containsKey(key)) orderedKeys.add(key);
    }
    final extKeys = map.keys.where((key) => key.startsWith('ext:')).toList()
      ..sort();
    orderedKeys.addAll(extKeys);
    final result = [
      for (final key in orderedKeys)
        (key: key, label: labels[key] ?? key, items: map[key]!, invalid: false),
      if (invalid.isNotEmpty)
        (
          key: 'invalid',
          label: '非法格式',
          items: invalid,
          invalid: true,
        ),
    ];
    return result;
  }

  Widget _fileBasket(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final groups = _basketGroups();
    return Container(
      key: const Key('file-basket'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.primary, width: 2),
        color: scheme.surface.withValues(alpha: 0.72),
      ),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.inventory_2_outlined, size: 18, color: scheme.primary),
              const SizedBox(width: 6),
              Text(
                '文件篮',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '${_pending.length} 个',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              if (_pending.isNotEmpty)
                TextButton(
                  onPressed: () => _setMultiSelect(!_multiSelectMode),
                  child: Text(_multiSelectMode ? '退出多选' : '多选'),
                ),
              if (_pending.isNotEmpty)
                TextButton(
                  onPressed: _clearPending,
                  child: const Text('清空'),
                ),
            ],
          ),
          if (_pending.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                '文件会先进入文件篮；选择目标格式后再开始转换。',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          for (final group in groups)
            _pendingGroup(
              context,
              group.key,
              group.label,
              group.items,
              group.invalid,
            ),
        ],
      ),
    );
  }

  Widget _pendingControls(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final guest = AppScope.maybeRead(context)?.isGuest ?? true;
    final uploaded = _pending
        .where((item) => item.status == 'uploaded' && item.fileId != null)
        .toList();
    final missing = uploaded.where((item) => item.target == null).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          guest
              ? '访客单次最多 100 个、总 200MB；单文件 ≤200MB'
              : '登录用户不限数量、总 500MB；单文件 ≤200MB',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        if (missing > 0)
          Text(
            '$missing 个有效文件尚未选择目标格式',
            style: TextStyle(color: scheme.error),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(_error!, style: TextStyle(color: scheme.error)),
          ),
        if (_pending.isNotEmpty) ...[
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _startingBatch ? null : _startBatch,
            icon: _startingBatch
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.play_arrow),
            label: Text(_startingBatch ? '创建批次中…' : '开始转换'),
          ),
        ],
      ],
    );
  }

  Widget _multiMenu(BuildContext context) {
    return AnimatedBuilder(
      animation: FormatPreferencesController.instance,
      builder: (context, _) {
        final scheme = Theme.of(context).colorScheme;
        final reason = _batchTargetBlockReason;
        final allSelected =
            _pending.isNotEmpty && _selected.length == _pending.length;
        final foreground = scheme.onInverseSurface;
        return Material(
          color: scheme.inverseSurface,
          elevation: 12,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text(
                        '已选 ${_selected.length} 项',
                        style: TextStyle(
                          color: foreground,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      TextButton(
                        onPressed: _selected.isEmpty ? null : _clearSelection,
                        style: TextButton.styleFrom(foregroundColor: foreground),
                        child: const Text('取消选择'),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: _toggleSelectAll,
                        style: TextButton.styleFrom(foregroundColor: foreground),
                        child: Text(allSelected ? '取消全选' : '全选'),
                      ),
                      IconButton(
                        tooltip: '退出多选',
                        onPressed: () => _setMultiSelect(false),
                        color: foreground,
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: reason == null ? _chooseBatchTarget : null,
                        style: FilledButton.styleFrom(
                          disabledBackgroundColor:
                              foreground.withValues(alpha: 0.14),
                          disabledForegroundColor:
                              foreground.withValues(alpha: 0.75),
                        ),
                        icon: const Icon(Icons.checklist),
                        label: const Text('目标格式'),
                      ),
                      FilledButton.icon(
                        onPressed: _selected.isEmpty ? null : _batchDelete,
                        style: FilledButton.styleFrom(
                          backgroundColor: scheme.error,
                          foregroundColor: scheme.onError,
                        ),
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('批量删除'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => showFormatPreferencesDialog(context),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: foreground,
                          side: BorderSide(color: foreground.withValues(alpha: 0.5)),
                        ),
                        icon: const Icon(Icons.tune),
                        label: const Text('设置'),
                      ),
                    ],
                  ),
                  if (reason != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        reason,
                        style: TextStyle(
                          color: scheme.errorContainer,
                          fontSize: 12,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _pendingGroup(
    BuildContext context,
    String groupKey,
    String groupLabel,
    List<_PendingFile> items,
    bool invalid,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final collapsed = _collapsedCategories.contains(groupKey);
    final color = FileBasketStyle.groupColor(groupKey);
    final allSelected =
        items.isNotEmpty && items.every((item) => _selected.contains(item.id));
    return Container(
      key: ValueKey('file-basket-category-$groupKey'),
      margin: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() {
              if (collapsed) {
                _collapsedCategories.remove(groupKey);
              } else {
                _collapsedCategories.add(groupKey);
              }
            }),
            child: Container(
              constraints: const BoxConstraints(minHeight: 42),
              padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
              decoration: BoxDecoration(
                color: FileBasketStyle.bandColor(groupKey, scheme),
                border: Border(
                  bottom: BorderSide(color: color.withValues(alpha: 0.22)),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    invalid ? Icons.block_outlined : Icons.label_outline,
                    size: 18,
                    color: color,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '$groupLabel · ${items.length}',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _toggleGroupSelection(groupKey, items),
                    child: Text(allSelected ? '取消此格式' : '全选此格式'),
                  ),
                  IconButton(
                    tooltip: collapsed ? '展开分组' : '折叠分组',
                    onPressed: () => setState(() {
                      if (collapsed) {
                        _collapsedCategories.remove(groupKey);
                      } else {
                        _collapsedCategories.add(groupKey);
                      }
                    }),
                    icon: Icon(
                      collapsed ? Icons.expand_more : Icons.expand_less,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (!collapsed)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 4, 6),
              child: Column(
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: scheme.outlineVariant),
                    _pendingTile(context, items[i]),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  void _toggleGroupSelection(String groupKey, List<_PendingFile> items) {
    if (!_multiSelectMode) {
      _setMultiSelect(true);
    }
    final allSelected =
        items.isNotEmpty && items.every((item) => _selected.contains(item.id));
    setState(() {
      if (allSelected) {
        for (final item in items) {
          _selected.remove(item.id);
          item.selected = false;
        }
      } else {
        for (final item in items) {
          _selected.add(item.id);
          item.selected = true;
        }
      }
    });
  }

  Widget _pendingTile(BuildContext context, _PendingFile item) {
    final scheme = Theme.of(context).colorScheme;
    final targetOptions = item.targets;
    final missing = item.needsTarget && _highlightMissingTargets;
    final selected = _selected.contains(item.id);
    final hovering = _hoveredId == item.id;
    final activeColor = missing
        ? scheme.error
        : selected
        ? scheme.primary
        : hovering
        ? scheme.outline
        : Colors.transparent;
    return MouseRegion(
      onEnter: (_) => setState(() => _hoveredId = item.id),
      onExit: (_) => setState(() {
        if (_hoveredId == item.id) _hoveredId = null;
      }),
      child: Container(
      padding: const EdgeInsets.fromLTRB(6, 5, 2, 5),
      decoration: BoxDecoration(
        color: selected ? scheme.primary.withValues(alpha: 0.06) : null,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: activeColor,
          width: (missing || selected || hovering) ? 1.2 : 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_multiSelectMode)
            Checkbox(
              value: _selected.contains(item.id),
              onChanged: (_) => _toggleSelected(item),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 2),
                Text(
                  '${formatBytes(item.size)} · ${pendingCategoryLabel(item.category)} · ${_statusLabel(item)}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: item.error != null ? scheme.error : scheme.onSurfaceVariant,
                  ),
                ),
                if (item.duplicate)
                  Text(
                    '重复文件名；仍会保留并可分别转换',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.tertiary,
                    ),
                  ),
                if (item.error != null)
                  Text(
                    item.error!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.error,
                    ),
                  ),
                if (item.canSelect && targetOptions.isNotEmpty)
                  DropdownButton<String>(
                    value: item.target,
                    hint: const Text('选择目标格式'),
                    isExpanded: true,
                    items: targetOptions
                        .map(
                          (value) => DropdownMenuItem(
                            value: value,
                            child: Text(value.toUpperCase()),
                          ),
                        )
                        .toList(),
                    onChanged: (value) => _setTarget(item, value),
                  )
                else if (item.canSelect && item.uploaded)
                  Text(
                    '没有可用目标格式',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.error,
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: '移出文件篮',
            onPressed: () => _removePending(item),
            icon: const Icon(Icons.close, size: 18),
          ),
        ],
      ),
      ),
    );
  }

  String _statusLabel(_PendingFile item) {
    switch (item.status) {
      case 'uploading':
        return '上传中';
      case 'uploaded':
        return item.target == null ? '待选择目标格式' : '待转换';
      case 'created':
        return '已创建';
      case 'invalid':
        return '非法格式';
      case 'failed':
        return '失败';
      default:
        return item.status;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_pending.isNotEmpty) {
      final content = CustomScrollView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, _multiSelectMode ? 154 : 16),
            sliver: SliverFillRemaining(
              hasScrollBody: false,
              child: _pendingSection(context),
            ),
          ),
        ],
      );
      if (!_multiSelectMode) return content;
      return Stack(
        children: [
          content,
          Positioned(left: 0, right: 0, bottom: 0, child: _multiMenu(context)),
        ],
      );
    }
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
              _basketVisible ? _pendingSection(context) : _emptyHero(context),
              const SizedBox(height: 12),
              KeyedSubtree(key: _formatKey, child: _formatDisclosure(context)),
            ],
          ),
        ),
      ],
    );
  }
}

class _IncomingFile {
  final String name;
  final String? path;
  final Uint8List? bytes;
  final int size;

  const _IncomingFile({
    required this.name,
    required this.path,
    required this.bytes,
    required this.size,
  });
}
