import 'dart:typed_data';

class WebDroppedFile {
  final String name;
  final int size;
  final Uint8List bytes;

  const WebDroppedFile({
    required this.name,
    required this.size,
    required this.bytes,
  });
}

class WebFileDropController {
  WebFileDropController({
    required void Function(bool active) onActive,
    required void Function(List<WebDroppedFile> files) onFiles,
  });

  void dispose() {}
}
