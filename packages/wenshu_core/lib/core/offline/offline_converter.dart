import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'image_engine.dart';

class OfflineConversionResult {
  final String outputPath;
  final String targetExt;
  const OfflineConversionResult(this.outputPath, this.targetExt);
}

class OfflineUnsupportedException implements Exception {
  final String message;
  const OfflineUnsupportedException(this.message);
  @override
  String toString() => message;
}

/// 离线转换门面：
/// - 图片：纯 Dart 引擎，Android / Windows 全平台离线可用；
/// - 音视频：桌面端随包附带 ffmpeg 时离线可用（Windows 整合包）；
///   Android 未内置 ffmpeg，音视频离线暂不支持，自动回退联网。
class OfflineConverter {
  final ImageOfflineEngine imageEngine = ImageOfflineEngine();

  static const Set<String> ffmpegSources = {
    'flac',
    'wav',
    'm4a',
    'mp3',
    'ogg',
    'mov',
    'mkv',
    'avi',
    'mp4',
    'm4s',
    'hevc',
  };

  static const Set<String> ffmpegTargets = {
    'mp3',
    'wav',
    'flac',
    'ogg',
    'm4a',
    'mp4',
    'mkv',
    'avi',
    'mov',
  };

  bool get isDesktop =>
      !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

  Future<String?> resolveFfmpeg() async {
    if (!isDesktop) return null;
    final exeName = Platform.isWindows ? 'ffmpeg.exe' : 'ffmpeg';
    final exeDir = File(Platform.resolvedExecutable).parent.path;
    final sep = Platform.pathSeparator;
    final candidates = [
      '$exeDir${sep}engines$sep$exeName',
      '$exeDir$sep$exeName',
    ];
    for (final path in candidates) {
      if (File(path).existsSync()) return path;
    }
    try {
      final finder = Platform.isWindows ? 'where' : 'which';
      final result = await Process.run(finder, [exeName]);
      if (result.exitCode == 0) {
        final line = (result.stdout as String).trim().split('\n').first.trim();
        if (line.isNotEmpty) return line;
      }
    } catch (_) {}
    return null;
  }

  Future<bool> get ffmpegAvailable async => (await resolveFfmpeg()) != null;

  bool canConvertOffline(String sourceExt, String targetExt) {
    final s = sourceExt.toLowerCase();
    final t = targetExt.toLowerCase();
    if (imageEngine.canConvert(s, t)) return true;
    return isDesktop && ffmpegSources.contains(s) && ffmpegTargets.contains(t);
  }

  Future<OfflineConversionResult> convert({
    required String sourcePath,
    required String targetExt,
    Map<String, dynamic> params = const {},
  }) async {
    final source = File(sourcePath);
    if (!source.existsSync()) {
      throw const OfflineUnsupportedException('源文件不存在');
    }
    final sourceExt = _extOf(sourcePath);
    final target = targetExt.toLowerCase();
    final outputPath = _outputPath(sourcePath, target);

    if (imageEngine.canConvert(sourceExt, target)) {
      final bytes = await source.readAsBytes();
      final quality = params['quality'] is num
          ? (params['quality'] as num).toInt()
          : 80;
      final encoded = imageEngine.convert(
        bytes,
        sourceExt,
        target,
        quality: quality,
      );
      await File(outputPath).writeAsBytes(encoded);
      return OfflineConversionResult(outputPath, target);
    }

    final ffmpeg = await resolveFfmpeg();
    if (ffmpeg != null && ffmpegTargets.contains(target)) {
      await _runFfmpeg(ffmpeg, sourcePath, outputPath, target, params);
      return OfflineConversionResult(outputPath, target);
    }

    throw OfflineUnsupportedException(
      '当前平台不支持 $sourceExt → $target 的离线转换，请联网使用服务端转换',
    );
  }

  Future<void> _runFfmpeg(
    String ffmpeg,
    String src,
    String out,
    String target,
    Map<String, dynamic> params,
  ) async {
    final process = await Process.start(
      ffmpeg,
      _ffmpegArgs(src, out, target, params),
    );
    // 持续读走输出，避免管道缓冲写满导致子进程阻塞
    final stdoutDone = process.stdout.drain<void>();
    final stderrText = process.stderr.transform(utf8.decoder).join();
    final exit = await process.exitCode.timeout(
      const Duration(minutes: 10),
      onTimeout: () {
        process.kill();
        throw const OfflineUnsupportedException('离线转换超时（>10 分钟）');
      },
    );
    await stdoutDone;
    final err = await stderrText;
    if (exit != 0) {
      final detail = err.length > 300 ? err.substring(0, 300) : err;
      throw OfflineUnsupportedException('ffmpeg 转换失败(exit=$exit): $detail');
    }
  }

  List<String> _ffmpegArgs(
    String src,
    String out,
    String target,
    Map<String, dynamic> params,
  ) {
    final base = ['-hide_banner', '-loglevel', 'error', '-i', src, '-y'];
    switch (target) {
      case 'mp3':
        return [
          ...base,
          '-vn',
          '-b:a',
          (params['bitrate'] ?? '192k').toString(),
          out,
        ];
      case 'wav':
      case 'flac':
        return [...base, '-vn', out];
      case 'ogg':
        return [...base, '-vn', '-c:a', 'libvorbis', out];
      case 'm4a':
        return [...base, '-vn', '-c:a', 'aac', out];
      case 'mp4':
      case 'mkv':
        return [...base, '-c:v', 'libx264', '-c:a', 'aac', out];
      default:
        return [...base, out];
    }
  }

  String _extOf(String path) {
    final dot = path.lastIndexOf('.');
    return dot < 0 ? '' : path.substring(dot + 1).toLowerCase();
  }

  String _outputPath(String sourcePath, String target) {
    final sep = sourcePath.contains('\\') ? '\\' : '/';
    final dot = sourcePath.lastIndexOf('.');
    final slash = sourcePath.lastIndexOf(sep);
    final stem = dot > slash ? sourcePath.substring(0, dot) : sourcePath;
    return '$stem.$target';
  }
}
