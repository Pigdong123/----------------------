import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// 纯 Dart 图片离线引擎：无需任何原生二进制，Android / Windows / 桌面均可用。
class ImageOfflineEngine {
  static const Set<String> supportedSources = {
    'png', 'jpg', 'jpeg', 'webp', 'bmp', 'tiff', 'gif',
  };

  static const Set<String> supportedTargets = {
    'png', 'jpg', 'jpeg', 'webp', 'bmp', 'tiff', 'gif',
  };

  bool canConvert(String sourceExt, String targetExt) =>
      supportedSources.contains(sourceExt) &&
      supportedTargets.contains(targetExt);

  /// 将 [bytes] 从 [sourceExt] 解码并编码为 [targetExt]，返回编码后的字节。
  Uint8List convert(
    Uint8List bytes,
    String sourceExt,
    String targetExt, {
    int quality = 80,
  }) {
    final image = img.decodeImage(bytes);
    if (image == null) {
      throw const OfflineDecodeException('无法解码图片，文件可能已损坏或格式不受支持');
    }
    switch (targetExt) {
      case 'png':
        return img.encodePng(image);
      case 'jpg':
      case 'jpeg':
        return img.encodeJpg(image, quality: quality);
      case 'webp':
        return img.encodeWebP(image, quality: quality, lossless: false);
      case 'bmp':
        return img.encodeBmp(image);
      case 'tiff':
        return img.encodeTiff(image);
      case 'gif':
        return img.encodeGif(image);
      default:
        throw OfflineDecodeException('不支持的目标图片格式：$targetExt');
    }
  }
}

class OfflineDecodeException implements Exception {
  final String message;
  const OfflineDecodeException(this.message);
  @override
  String toString() => message;
}