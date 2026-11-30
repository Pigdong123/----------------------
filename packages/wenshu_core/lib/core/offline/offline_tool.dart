import 'dart:io';

import 'package:flutter/foundation.dart';

import 'image_engine.dart';
import 'offline_converter.dart';

enum OfflinePlatform {
  web('Web'),
  android('Android'),
  windows('Windows'),
  macos('macOS'),
  linux('Linux'),
  unknown('未知平台');

  const OfflinePlatform(this.label);

  final String label;

  bool get isDesktop =>
      this == OfflinePlatform.windows ||
      this == OfflinePlatform.macos ||
      this == OfflinePlatform.linux;
}

enum OfflineToolStatus {
  available('可用'),
  needsDownload('需下载'),
  unavailable('不可用');

  const OfflineToolStatus(this.label);

  final String label;
}

class OfflineTool {
  final String id;
  final String name;
  final String description;
  final Set<String> sourceFormats;
  final Set<String> targetFormats;
  final OfflineToolStatus status;
  final String platformLabel;
  final String statusDetail;
  final String? setupHint;

  OfflineTool({
    required this.id,
    required this.name,
    required this.description,
    required Set<String> sourceFormats,
    required Set<String> targetFormats,
    required this.status,
    required this.platformLabel,
    required this.statusDetail,
    this.setupHint,
  }) : sourceFormats = Set.unmodifiable(sourceFormats),
       targetFormats = Set.unmodifiable(targetFormats);

  bool get isAvailable => status == OfflineToolStatus.available;

  bool canConvert(String sourceExt, String targetExt) =>
      sourceFormats.contains(sourceExt.toLowerCase()) &&
      targetFormats.contains(targetExt.toLowerCase());

  String get sourceFormatLabel => _formatList(sourceFormats);

  String get targetFormatLabel => _formatList(targetFormats);

  static String _formatList(Set<String> formats) {
    final sorted = formats.map((format) => format.toUpperCase()).toList()
      ..sort();
    return sorted.join(' / ');
  }
}

class OfflineToolCatalog {
  static const String imageToolId = 'image';
  static const String ffmpegToolId = 'ffmpeg';

  final OfflinePlatform platform;
  final List<OfflineTool> tools;

  OfflineToolCatalog._(this.platform, List<OfflineTool> tools)
    : tools = List.unmodifiable(tools);

  OfflineTool? toolById(String id) {
    for (final tool in tools) {
      if (tool.id == id) return tool;
    }
    return null;
  }

  static OfflineToolCatalog resolve({
    required OfflinePlatform platform,
    String? ffmpegPath,
  }) {
    final image = _imageTool(platform);
    final ffmpeg = _ffmpegTool(platform, ffmpegPath);
    return OfflineToolCatalog._(platform, [image, ffmpeg]);
  }

  static OfflineTool _imageTool(OfflinePlatform platform) {
    final status = switch (platform) {
      OfflinePlatform.web => OfflineToolStatus.unavailable,
      OfflinePlatform.unknown => OfflineToolStatus.unavailable,
      _ => OfflineToolStatus.available,
    };
    final detail = switch (platform) {
      OfflinePlatform.web => '当前离线页不提供 Web 文件选择；请使用“上传转换”（服务端引擎）。',
      OfflinePlatform.android => '纯 Dart 图片引擎，已随 Android 客户端内置，无需联网。',
      OfflinePlatform.windows => '纯 Dart 图片引擎，已随 Windows 客户端内置，无需联网。',
      OfflinePlatform.macos ||
      OfflinePlatform.linux => '纯 Dart 图片引擎，已随桌面客户端内置，无需联网。',
      OfflinePlatform.unknown => '当前平台未识别，未启用本地图片引擎。',
    };
    return OfflineTool(
      id: imageToolId,
      name: '图片格式转换',
      description: '常见图片格式互转，纯 Dart 解码/编码，不依赖外部程序。',
      sourceFormats: ImageOfflineEngine.supportedSources,
      targetFormats: ImageOfflineEngine.supportedTargets,
      status: status,
      platformLabel: platform.label,
      statusDetail: detail,
    );
  }

  static OfflineTool _ffmpegTool(OfflinePlatform platform, String? ffmpegPath) {
    final resolvedPath = ffmpegPath?.trim();
    final hasFfmpeg = resolvedPath != null && resolvedPath.isNotEmpty;

    if (platform == OfflinePlatform.web) {
      return OfflineTool(
        id: ffmpegToolId,
        name: '音视频格式转换',
        description: '音视频转码，需要本机可执行的 ffmpeg。',
        sourceFormats: OfflineConverter.ffmpegSources,
        targetFormats: OfflineConverter.ffmpegTargets,
        status: OfflineToolStatus.unavailable,
        platformLabel: platform.label,
        statusDetail: 'Web 端不提供本地文件选择，也没有浏览器内 ffmpeg；请使用“上传转换”。',
      );
    }

    if (platform == OfflinePlatform.android) {
      return OfflineTool(
        id: ffmpegToolId,
        name: '音视频格式转换',
        description: '音视频转码，需要本机可执行的 ffmpeg。',
        sourceFormats: OfflineConverter.ffmpegSources,
        targetFormats: OfflineConverter.ffmpegTargets,
        status: OfflineToolStatus.unavailable,
        platformLabel: platform.label,
        statusDetail: 'Android 未内置 ffmpeg；当前版本音视频请联网使用服务端转换。',
      );
    }

    if (platform == OfflinePlatform.unknown) {
      return OfflineTool(
        id: ffmpegToolId,
        name: '音视频格式转换',
        description: '音视频转码，需要本机可执行的 ffmpeg。',
        sourceFormats: OfflineConverter.ffmpegSources,
        targetFormats: OfflineConverter.ffmpegTargets,
        status: OfflineToolStatus.unavailable,
        platformLabel: platform.label,
        statusDetail: '当前平台未识别，无法探测 ffmpeg。',
      );
    }

    if (hasFfmpeg) {
      return OfflineTool(
        id: ffmpegToolId,
        name: '音视频格式转换',
        description: '音视频转码，调用本机 ffmpeg 进程。',
        sourceFormats: OfflineConverter.ffmpegSources,
        targetFormats: OfflineConverter.ffmpegTargets,
        status: OfflineToolStatus.available,
        platformLabel: platform.label,
        statusDetail: '已检测到 ffmpeg，可本地执行音视频转码。',
        setupHint: 'ffmpeg：$resolvedPath',
      );
    }

    final setupHint = platform == OfflinePlatform.windows
        ? '需安装 ffmpeg：将 ffmpeg.exe 放入程序目录 engines\\ffmpeg.exe，'
              '或安装 ffmpeg 并加入 PATH，然后点击“重新检测”；本页不提供在线下载。'
        : '需安装 ffmpeg：安装 ffmpeg 并加入 PATH，然后点击“重新检测”；'
              '本页不提供在线下载。';
    return OfflineTool(
      id: ffmpegToolId,
      name: '音视频格式转换',
      description: '音视频转码，需要本机可执行的 ffmpeg。',
      sourceFormats: OfflineConverter.ffmpegSources,
      targetFormats: OfflineConverter.ffmpegTargets,
      status: OfflineToolStatus.needsDownload,
      platformLabel: platform.label,
      statusDetail: '当前未检测到 ffmpeg，音视频离线转换不可用。',
      setupHint: setupHint,
    );
  }

  static OfflinePlatform detectPlatform() {
    if (kIsWeb) return OfflinePlatform.web;
    if (Platform.isAndroid) return OfflinePlatform.android;
    if (Platform.isWindows) return OfflinePlatform.windows;
    if (Platform.isMacOS) return OfflinePlatform.macos;
    if (Platform.isLinux) return OfflinePlatform.linux;
    return OfflinePlatform.unknown;
  }
}
