// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter
import 'dart:async';
import 'dart:html' as html;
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
  final void Function(bool active) onActive;
  final void Function(List<WebDroppedFile> files) onFiles;
  final List<StreamSubscription<html.Event>> _subscriptions = [];
  bool _disposed = false;

  WebFileDropController({
    required this.onActive,
    required this.onFiles,
  }) {
    _subscriptions.add(
      html.document.onDragEnter.listen((event) {
        event.preventDefault();
        if (!_disposed) onActive(true);
      }),
    );
    _subscriptions.add(
      html.document.onDragOver.listen((event) {
        event.preventDefault();
        if (!_disposed) onActive(true);
      }),
    );
    _subscriptions.add(
      html.document.onDragLeave.listen((event) {
        if (!_disposed) onActive(false);
      }),
    );
    _subscriptions.add(
      html.document.onDrop.listen((event) async {
        event.preventDefault();
        if (_disposed) return;
        onActive(false);
        final data = event.dataTransfer;
        final files = data.files;
        if (files == null || files.isEmpty) return;
        final dropped = <WebDroppedFile>[];
        for (var i = 0; i < files.length; i++) {
          final file = files[i];
          final bytes = await _read(file);
          if (bytes != null) {
            dropped.add(
              WebDroppedFile(name: file.name, size: file.size, bytes: bytes),
            );
          }
        }
        if (!_disposed && dropped.isNotEmpty) onFiles(dropped);
      }),
    );
  }

  Future<Uint8List?> _read(html.File file) {
    final completer = Completer<Uint8List?>();
    final reader = html.FileReader();
    reader.onLoad.listen((_) {
      if (completer.isCompleted) return;
      final result = reader.result;
      if (result is ByteBuffer) {
        completer.complete(result.asUint8List());
      } else if (result is Uint8List) {
        completer.complete(result);
      } else {
        completer.complete(null);
      }
    });
    reader.onError.listen((_) {
      if (!completer.isCompleted) completer.complete(null);
    });
    reader.readAsArrayBuffer(file);
    return completer.future;
  }

  void dispose() {
    _disposed = true;
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _subscriptions.clear();
  }
}
