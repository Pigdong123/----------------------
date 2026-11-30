import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:open_filex/open_filex.dart';

import '../core/offline/image_engine.dart';
import '../core/offline/offline_converter.dart';
import '../core/offline/offline_tool.dart';
import '../core/utils/constants.dart';
import '../core/widgets/common_widgets.dart';
import '../core/widgets/home_app_bar.dart';

class OfflineScreen extends StatefulWidget {
  final bool pushed;

  const OfflineScreen({super.key, this.pushed = false});

  @override
  State<OfflineScreen> createState() => _OfflineScreenState();
}

class _OfflineScreenState extends State<OfflineScreen> {
  final _converter = OfflineConverter();

  late OfflinePlatform _platform;
  late OfflineToolCatalog _catalog;
  bool _detecting = false;
  bool _ffmpegReady = false;
  bool _busy = false;
  String? _fileName;
  String? _filePath;
  String? _target;
  String? _error;
  String? _output;

  @override
  void initState() {
    super.initState();
    _platform = OfflineToolCatalog.detectPlatform();
    _catalog = OfflineToolCatalog.resolve(platform: _platform);
    _detecting = _platform.isDesktop;
    if (_platform.isDesktop) {
      _detectFfmpeg();
    }
  }

  Future<void> _detectFfmpeg() async {
    final path = _platform.isDesktop ? await _converter.resolveFfmpeg() : null;
    if (!mounted) return;
    setState(() {
      _ffmpegReady = path != null;
      _catalog = OfflineToolCatalog.resolve(
        platform: _platform,
        ffmpegPath: path,
      );
      _detecting = false;
    });
  }

  Future<void> _refreshCapabilities() async {
    if (_detecting) return;
    setState(() => _detecting = true);
    final platform = OfflineToolCatalog.detectPlatform();
    final path = platform.isDesktop ? await _converter.resolveFfmpeg() : null;
    if (!mounted) return;
    setState(() {
      _platform = platform;
      _ffmpegReady = path != null;
      _catalog = OfflineToolCatalog.resolve(
        platform: platform,
        ffmpegPath: path,
      );
      _detecting = false;
    });
  }

  List<String> get _targets {
    final ext = extOf(_fileName);
    if (ImageOfflineEngine.supportedSources.contains(ext)) {
      return ImageOfflineEngine.supportedTargets.toList()..sort();
    }
    if (_ffmpegReady && OfflineConverter.ffmpegSources.contains(ext)) {
      return OfflineConverter.ffmpegTargets.toList()..sort();
    }
    return const [];
  }

  Future<void> _pick() async {
    if (kIsWeb) {
      showSnack(context, '离线转换仅在 Android / Windows 客户端可用');
      return;
    }
    setState(() {
      _error = null;
      _output = null;
    });
    final file = await FilePicker.pickFile(
      dialogTitle: '选择要离线转换的文件',
      type: FileType.custom,
      allowedExtensions: [
        ...ImageOfflineEngine.supportedSources,
        ...OfflineConverter.ffmpegSources,
      ],
    );
    if (file == null || file.path == null) return;
    setState(() {
      _fileName = file.name;
      _filePath = file.path;
      _target = null;
      _output = null;
    });
  }

  Future<void> _convert() async {
    final path = _filePath;
    final target = _target;
    if (path == null || target == null) return;
    setState(() {
      _busy = true;
      _error = null;
      _output = null;
    });
    try {
      final result = await _converter.convert(
        sourcePath: path,
        targetExt: target,
      );
      if (!mounted) return;
      setState(() => _output = result.outputPath);
      showSnack(context, '离线转换完成');
    } on OfflineUnsupportedException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on OfflineDecodeException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = '离线转换失败：$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String get _conversionHint {
    if (kIsWeb) {
      return 'Web 端离线页仅展示工具能力，不提供本地文件选择；请使用“上传转换”。';
    }
    if (_platform == OfflinePlatform.android) {
      return '图片转换纯本地完成，无需联网；Android 未内置 ffmpeg，音视频请使用“上传转换”。';
    }
    if (_platform == OfflinePlatform.windows) {
      return _ffmpegReady
          ? '图片转换纯本地完成；已检测到 ffmpeg，音视频也可离线转换。'
          : '图片转换纯本地完成；音视频需本机可用的 ffmpeg，安装后可重新检测。';
    }
    return '图片转换纯本地完成，无需联网；音视频依赖本机 ffmpeg。';
  }

  Widget _toolCatalogSection(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SectionCard(
      title: '可用离线工具',
      actions: [
        if (_detecting)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: scheme.primary,
              ),
            ),
          )
        else
          TextButton.icon(
            onPressed: _refreshCapabilities,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('重新检测'),
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '状态口径：可用 / 需下载 / 不可用；仅展示离线引擎真实支持的能力，'
            '需下载项会给出安装路径，本页不提供在线下载按钮。',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < _catalog.tools.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _OfflineToolCard(
              tool: _catalog.tools[i],
              detecting:
                  _detecting &&
                  _catalog.tools[i].id == OfflineToolCatalog.ffmpegToolId,
            ),
          ],
          const SizedBox(height: 12),
          Text(
            '平台差异：Web 仅服务端转换；Android 图片可离线、音视频需联网；'
            'Windows 图片可离线、音视频需本机 ffmpeg。',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final targets = _targets;
    final content = ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _toolCatalogSection(context),
        SectionCard(
          title: '离线转换',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _conversionHint,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _busy || kIsWeb ? null : _pick,
                icon: Icon(
                  kIsWeb ? Icons.desktop_access_disabled : Icons.folder_open,
                ),
                label: Text(kIsWeb ? 'Web 端不可选择文件' : (_fileName ?? '选择文件')),
              ),
            ],
          ),
        ),
        if (_fileName != null)
          SectionCard(
            title: '转换设置',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (targets.isEmpty)
                  Text(
                    '该格式暂不支持离线转换，请联网使用“上传转换”。',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  )
                else
                  DropdownButtonFormField<String>(
                    key: ValueKey('offline-$_fileName'),
                    initialValue: targets.contains(_target) ? _target : null,
                    decoration: const InputDecoration(labelText: '目标格式'),
                    items: targets
                        .map(
                          (f) => DropdownMenuItem(
                            value: f,
                            child: Text(f.toUpperCase()),
                          ),
                        )
                        .toList(),
                    onChanged: (value) => setState(() => _target = value),
                  ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _busy || _target == null ? null : _convert,
                  icon: _busy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.bolt),
                  label: Text(_busy ? '转换中…' : '开始离线转换'),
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
        if (_output != null)
          SectionCard(
            title: '转换结果',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SelectableText(_output!),
                const SizedBox(height: 8),
                FilledButton.tonalIcon(
                  onPressed: () => OpenFilex.open(_output!),
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('打开文件'),
                ),
              ],
            ),
          ),
      ],
    );
    return widget.pushed
        ? Scaffold(
            appBar: const HomeAppBar(title: '离线转换'),
            body: content,
          )
        : content;
  }
}

class _OfflineToolCard extends StatelessWidget {
  final OfflineTool tool;
  final bool detecting;

  const _OfflineToolCard({required this.tool, required this.detecting});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                tool.id == OfflineToolCatalog.imageToolId
                    ? Icons.image_outlined
                    : Icons.movie_outlined,
                size: 22,
                color: scheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tool.name,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '平台：${tool.platformLabel}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _ToolStatusBadge(status: tool.status, detecting: detecting),
            ],
          ),
          const SizedBox(height: 10),
          Text(tool.description, style: theme.textTheme.bodySmall),
          const SizedBox(height: 6),
          Text(
            '源格式：${tool.sourceFormatLabel}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 2),
          Text(
            '目标格式：${tool.targetFormatLabel}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 6),
          Text(
            tool.statusDetail,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          if (tool.setupHint != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: SelectableText(
                tool.setupHint!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ToolStatusBadge extends StatelessWidget {
  final OfflineToolStatus status;
  final bool detecting;

  const _ToolStatusBadge({required this.status, required this.detecting});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = detecting
        ? scheme.primary
        : switch (status) {
            OfflineToolStatus.available => const Color(0xFF2E7D32),
            OfflineToolStatus.needsDownload => const Color(0xFFEF6C00),
            OfflineToolStatus.unavailable => const Color(0xFF757575),
          };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        detecting ? '检测中…' : status.label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
