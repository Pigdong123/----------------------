import 'package:material_ui/material_ui.dart';

class PendingWorkspaceController {
  static final ValueNotifier<int> count = ValueNotifier<int>(0);
  static VoidCallback? addFile;
  static VoidCallback? clear;

  static void register({
    required VoidCallback onAddFile,
    required VoidCallback onClear,
  }) {
    addFile = onAddFile;
    clear = onClear;
    count.value = 0;
  }

  static void update(int value) {
    if (count.value != value) count.value = value;
  }

  static void unregister() {
    addFile = null;
    clear = null;
    count.value = 0;
  }
}
