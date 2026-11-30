import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:wenshu_core/core/offline/image_engine.dart';
import 'package:wenshu_core/core/offline/offline_converter.dart';

void main() {
  final engine = ImageOfflineEngine();

  Uint8List samplePng() {
    final image = img.Image(width: 8, height: 8);
    img.fill(image, color: img.ColorRgb8(200, 30, 30));
    return img.encodePng(image);
  }

  test('png -> webp 离线编码结果可解码且尺寸一致', () {
    final out = engine.convert(samplePng(), 'png', 'webp', quality: 80);
    final decoded = img.decodeImage(out);
    expect(decoded, isNotNull);
    expect(decoded!.width, 8);
    expect(decoded.height, 8);
  });

  test('png -> jpg 离线编码结果可解码', () {
    final out = engine.convert(samplePng(), 'png', 'jpg', quality: 90);
    expect(img.decodeImage(out), isNotNull);
  });

  test('不支持的目标格式抛出异常', () {
    expect(
      () => engine.convert(samplePng(), 'png', 'mp3'),
      throwsA(isA<OfflineDecodeException>()),
    );
  });

  test('门面正确识别图片离线能力', () {
    final converter = OfflineConverter();
    expect(converter.canConvertOffline('png', 'webp'), isTrue);
    expect(converter.canConvertOffline('jpeg', 'png'), isTrue);
    expect(converter.imageEngine.canConvert('png', 'mp3'), isFalse);
  });
}