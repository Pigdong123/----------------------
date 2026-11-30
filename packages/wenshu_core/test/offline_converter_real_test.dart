import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:wenshu_core/core/offline/offline_converter.dart';

img.Image _gradient(int width, int height) {
  final image = img.Image(width: width, height: height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      image.setPixelRgb(
        x,
        y,
        x * 255 ~/ width,
        y * 255 ~/ height,
        (x + y) % 256,
      );
    }
  }
  return image;
}

void main() {
  late Directory workDir;
  late bool persistEvidence;

  setUpAll(() async {
    final raw = Platform.environment['B_P4_EVIDENCE_DIR']?.trim();
    persistEvidence = raw != null && raw.isNotEmpty;
    workDir = persistEvidence
        ? (Directory(raw!)..createSync(recursive: true))
        : await Directory.systemTemp.createTemp('b_p4_offline_');
  });

  tearDownAll(() async {
    if (!persistEvidence && workDir.existsSync()) {
      await workDir.delete(recursive: true);
    }
  });

  test('PNG -> WEBP 真实落盘后可解码', () async {
    final source = _gradient(160, 120);
    final sourcePath =
        '${workDir.path}${Platform.pathSeparator}b-p4-png-source.png';
    await File(sourcePath).writeAsBytes(img.encodePng(source));

    final result = await OfflineConverter().convert(
      sourcePath: sourcePath,
      targetExt: 'webp',
      params: {'quality': 82},
    );
    final bytes = await File(result.outputPath).readAsBytes();
    final decoded = img.decodeImage(bytes);

    expect(File(result.outputPath).existsSync(), isTrue);
    expect(decoded, isNotNull);
    expect(decoded!.width, 160);
    expect(decoded.height, 120);
    debugPrint('B_P4_PNG_WEBP=${result.outputPath} bytes=${bytes.length}');
  });

  test('JPG -> PNG 真实落盘后可解码', () async {
    final source = _gradient(120, 80);
    final sourcePath =
        '${workDir.path}${Platform.pathSeparator}b-p4-jpg-source.jpg';
    await File(sourcePath).writeAsBytes(img.encodeJpg(source, quality: 90));

    final result = await OfflineConverter().convert(
      sourcePath: sourcePath,
      targetExt: 'png',
    );
    final bytes = await File(result.outputPath).readAsBytes();
    final decoded = img.decodeImage(bytes);

    expect(File(result.outputPath).existsSync(), isTrue);
    expect(decoded, isNotNull);
    expect(decoded!.width, 120);
    expect(decoded.height, 80);
    debugPrint('B_P4_JPG_PNG=${result.outputPath} bytes=${bytes.length}');
  });

  test('WAV -> MP3 真实落盘后 ffprobe 可读取', () async {
    final converter = OfflineConverter();
    final ffmpeg = await converter.resolveFfmpeg();
    expect(ffmpeg, isNotNull, reason: 'Windows 实测机应能解析 ffmpeg');

    final wavPath =
        '${workDir.path}${Platform.pathSeparator}b-p4-wav-source.wav';
    final generated = await Process.run(ffmpeg!, [
      '-hide_banner',
      '-loglevel',
      'error',
      '-f',
      'lavfi',
      '-i',
      'sine=frequency=440:duration=1',
      '-c:a',
      'pcm_s16le',
      '-y',
      wavPath,
    ]);
    expect(generated.exitCode, 0, reason: generated.stderr.toString());
    expect(File(wavPath).existsSync(), isTrue);

    final result = await converter.convert(
      sourcePath: wavPath,
      targetExt: 'mp3',
      params: {'bitrate': '128k'},
    );
    final bytes = await File(result.outputPath).readAsBytes();
    expect(bytes.length, greaterThan(1000));

    final ffprobePath = Platform.isWindows
        ? '${File(ffmpeg).parent.path}${Platform.pathSeparator}ffprobe.exe'
        : 'ffprobe';
    final probe = await Process.run(ffprobePath, [
      '-v',
      'error',
      '-show_entries',
      'format=format_name,duration',
      '-of',
      'json',
      result.outputPath,
    ]);
    expect(probe.exitCode, 0, reason: probe.stderr.toString());
    expect(probe.stdout.toString().toLowerCase(), contains('mp3'));
    debugPrint(
      'B_P4_WAV_MP3=${result.outputPath} bytes=${bytes.length} '
      'ffprobe=${probe.stdout.toString().replaceAll('\n', ' ')}',
    );
  }, skip: Platform.isWindows ? false : 'Windows 本机 ffmpeg 实测项；Linux CI 跳过');
}
