import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:open_filex/open_filex.dart';

import '../core/offline/image_engine.dart';
import '../core/offline/offline_converter.dart';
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
  static const _avSources = {
    'flac', 'wav', 'm4a', 'mp3', 'ogg', 'mov', 'mkv', 'avi', 'mp4', 'm4s', 'hevc',
  };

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
    _detectFfmpeg();
  }

  Future<void> _detectFfmpeg() async {
    final ready = await _converter.ffmpegAvailable;
    if (mounted) setState(() => _ffmpegReady = ready);
  }

  List<String> get _targets {
    final ext = extOf(_fileName);
    if (ImageOfflineEngine.supportedSources.contains(ext)) {
      return ImageOfflineEngine.supportedTargets.toList()..sort();
    }
    if (_ffmpegReady && _avSources.contains(ext)) {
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
        ..._avSources,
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
      final result = await _converter.convert(sourcePath: path, targetExt: target);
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

  @override
  Widget build(BuildContext context) {
    final targets = _targets;
    final content = ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SectionCard(
          title: '离线转换',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '图片转换纯本地完成，无需联网；音视频转换需 Windows 整合包内置 ffmpeg。',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  const Chip(
                    avatar: Icon(Icons.image_outlined, size: 18),
                    label: Text('图片离线：可用'),
                  ),
                  Chip(
                    avatar: Icon(
                      _ffmpegReady ? Icons.audiotrack_outlined : Icons.cloud_off_outlined,
                      size: 18,
                    ),
                    label: Text(_ffmpegReady ? '音视频离线：可用' : '音视频离线：需 ffmpeg'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _busy ? null : _pick,
                icon: const Icon(Icons.folder_open),
                label: Text(_fileName ?? '选择文件'),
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
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  )
                else
                  DropdownButtonFormField<String>(
                    key: ValueKey('offline-$_fileName'),
                    initialValue: targets.contains(_target) ? _target : null,
                    decoration: const InputDecoration(labelText: '目标格式'),
                    items: targets
                        .map((f) => DropdownMenuItem(value: f, child: Text(f.toUpperCase())))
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
                style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer),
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