import 'package:flutter_test/flutter_test.dart';
import 'package:wenshu_core/core/offline/image_engine.dart';
import 'package:wenshu_core/core/offline/offline_converter.dart';
import 'package:wenshu_core/core/offline/offline_tool.dart';

void main() {
  group('OfflineToolCatalog 平台能力矩阵', () {
    test('Web：图片与音视频均不可用，且明确指向服务端转换', () {
      final catalog = OfflineToolCatalog.resolve(platform: OfflinePlatform.web);
      final image = catalog.toolById(OfflineToolCatalog.imageToolId)!;
      final ffmpeg = catalog.toolById(OfflineToolCatalog.ffmpegToolId)!;

      expect(image.status, OfflineToolStatus.unavailable);
      expect(image.statusDetail, contains('上传转换'));
      expect(ffmpeg.status, OfflineToolStatus.unavailable);
      expect(ffmpeg.statusDetail, contains('上传转换'));
      expect(ffmpeg.setupHint, isNull);
    });

    test('Android：图片可用，音视频因未内置 ffmpeg 不可用', () {
      final catalog = OfflineToolCatalog.resolve(
        platform: OfflinePlatform.android,
      );
      final image = catalog.toolById(OfflineToolCatalog.imageToolId)!;
      final ffmpeg = catalog.toolById(OfflineToolCatalog.ffmpegToolId)!;

      expect(image.status, OfflineToolStatus.available);
      expect(image.statusDetail, contains('纯 Dart'));
      expect(ffmpeg.status, OfflineToolStatus.unavailable);
      expect(ffmpeg.statusDetail, contains('未内置 ffmpeg'));
      expect(ffmpeg.setupHint, isNull);
    });

    test('Windows：图片可用；缺少 ffmpeg 时音视频为需下载并给出真实路径', () {
      final catalog = OfflineToolCatalog.resolve(
        platform: OfflinePlatform.windows,
      );
      final image = catalog.toolById(OfflineToolCatalog.imageToolId)!;
      final ffmpeg = catalog.toolById(OfflineToolCatalog.ffmpegToolId)!;

      expect(image.status, OfflineToolStatus.available);
      expect(ffmpeg.status, OfflineToolStatus.needsDownload);
      expect(ffmpeg.status.label, '需下载');
      expect(ffmpeg.setupHint, contains(r'engines\ffmpeg.exe'));
      expect(ffmpeg.setupHint, contains('不提供在线下载'));
    });

    test('Windows：探测到 ffmpeg 后音视频可用并展示实际路径', () {
      const path = r'C:\wenshu\engines\ffmpeg.exe';
      final catalog = OfflineToolCatalog.resolve(
        platform: OfflinePlatform.windows,
        ffmpegPath: path,
      );
      final ffmpeg = catalog.toolById(OfflineToolCatalog.ffmpegToolId)!;

      expect(ffmpeg.status, OfflineToolStatus.available);
      expect(ffmpeg.statusDetail, contains('已检测到 ffmpeg'));
      expect(ffmpeg.setupHint, contains(path));
    });

    test('Linux/macOS：ffmpeg 映射与 Windows 的可用性规则一致', () {
      for (final platform in [OfflinePlatform.linux, OfflinePlatform.macos]) {
        final missing = OfflineToolCatalog.resolve(platform: platform);
        final ready = OfflineToolCatalog.resolve(
          platform: platform,
          ffmpegPath: '/usr/bin/ffmpeg',
        );
        expect(
          missing.toolById(OfflineToolCatalog.imageToolId)!.status,
          OfflineToolStatus.available,
        );
        expect(
          missing.toolById(OfflineToolCatalog.ffmpegToolId)!.status,
          OfflineToolStatus.needsDownload,
        );
        expect(
          ready.toolById(OfflineToolCatalog.ffmpegToolId)!.status,
          OfflineToolStatus.available,
        );
      }
    });

    test('未知平台不虚标任何本地能力', () {
      final catalog = OfflineToolCatalog.resolve(
        platform: OfflinePlatform.unknown,
      );
      expect(
        catalog.tools.every(
          (tool) => tool.status == OfflineToolStatus.unavailable,
        ),
        isTrue,
      );
    });
  });

  group('OfflineTool 能力来源与边界', () {
    test('图片工具格式集合与 ImageOfflineEngine 常量一致', () {
      final catalog = OfflineToolCatalog.resolve(
        platform: OfflinePlatform.windows,
      );
      final image = catalog.toolById(OfflineToolCatalog.imageToolId)!;

      expect(
        image.sourceFormats,
        containsAll(ImageOfflineEngine.supportedSources),
      );
      expect(
        image.targetFormats,
        containsAll(ImageOfflineEngine.supportedTargets),
      );
      expect(
        image.sourceFormats.length,
        ImageOfflineEngine.supportedSources.length,
      );
      expect(
        image.targetFormats.length,
        ImageOfflineEngine.supportedTargets.length,
      );
      expect(image.canConvert('png', 'webp'), isTrue);
      expect(image.canConvert('png', 'mp3'), isFalse);
    });

    test('音视频工具格式集合与 OfflineConverter 常量一致', () {
      final catalog = OfflineToolCatalog.resolve(
        platform: OfflinePlatform.windows,
        ffmpegPath: r'C:\ffmpeg.exe',
      );
      final ffmpeg = catalog.toolById(OfflineToolCatalog.ffmpegToolId)!;

      expect(ffmpeg.sourceFormats, containsAll(OfflineConverter.ffmpegSources));
      expect(ffmpeg.targetFormats, containsAll(OfflineConverter.ffmpegTargets));
      expect(ffmpeg.canConvert('wav', 'mp3'), isTrue);
      expect(ffmpeg.canConvert('wav', 'pdf'), isFalse);
    });

    test('工具列表不包含未实现的 Office/PDF 能力', () {
      final catalog = OfflineToolCatalog.resolve(
        platform: OfflinePlatform.windows,
        ffmpegPath: r'C:\ffmpeg.exe',
      );
      final names = catalog.tools
          .map((tool) => tool.name)
          .join(' ')
          .toLowerCase();
      expect(names, isNot(contains('office')));
      expect(names, isNot(contains('pdf')));
      expect(catalog.tools.length, 2);
    });

    test('canConvertOffline 同时校验源格式和目标格式', () {
      final converter = OfflineConverter();
      expect(converter.canConvertOffline('png', 'webp'), isTrue);
      expect(converter.canConvertOffline('docx', 'pdf'), isFalse);
    });

    test('当前主机能识别为已知平台', () {
      expect(
        OfflineToolCatalog.detectPlatform(),
        isNot(OfflinePlatform.unknown),
      );
    });
  });
}
