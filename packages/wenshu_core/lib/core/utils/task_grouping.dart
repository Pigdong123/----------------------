import '../../models/models.dart';
import 'file_basket_order.dart';

/// 历史/未分批任务的固定分组 key 与展示文案。
const String historyBatchKey = '__history__';
const String historyBatchTitle = '未分批 / 历史任务';

class TaskFormatGroup {
  final String format;
  final List<ConvertTask> tasks;
  final DateTime? latestAt;

  const TaskFormatGroup({
    required this.format,
    required this.tasks,
    this.latestAt,
  });
}

class TaskBatchGroup {
  final int? batchId;
  final String title;
  final List<TaskFormatGroup> formatGroups;
  final List<ConvertTask> tasks;
  final DateTime? latestAt;

  const TaskBatchGroup({
    required this.batchId,
    required this.title,
    required this.formatGroups,
    required this.tasks,
    this.latestAt,
  });

  String get key => batchId == null ? historyBatchKey : 'batch_$batchId';

  bool get isHistory => batchId == null;

  bool get hasDownloadable => tasks.any((task) => task.canDownload);

  /// 只有真实批次（有 batchId）且有可下载产物时才提供 ZIP 入口。
  bool get canDownloadArchive => batchId != null && hasDownloadable;
}

DateTime? _parseTime(String? value) {
  if (value == null || value.trim().isEmpty) return null;
  return DateTime.tryParse(value.trim());
}

/// 任务稳定倒序：最新时间在前；时间相同按 id 倒序；无时间视为最旧。
int compareTaskDesc(ConvertTask a, ConvertTask b) {
  final timeA = _parseTime(a.createdAt);
  final timeB = _parseTime(b.createdAt);
  if (timeA != null && timeB != null) {
    final byTime = timeB.compareTo(timeA);
    if (byTime != 0) return byTime;
  } else if (timeA != null) {
    return -1;
  } else if (timeB != null) {
    return 1;
  }
  return b.id.compareTo(a.id);
}

/// 按任务 id 去重并保持稳定倒序；同 id 以后出现的记录为准（轮询刷新状态）。
List<ConvertTask> mergeTaskPages(
  Iterable<ConvertTask> existing,
  Iterable<ConvertTask> incoming,
) {
  final byId = <int, ConvertTask>{};
  for (final task in existing) {
    byId[task.id] = task;
  }
  for (final task in incoming) {
    byId[task.id] = task;
  }
  return byId.values.toList()..sort(compareTaskDesc);
}

/// 前端聚合：外层按 batchId，内层按 targetFormat；null 归入“未分批 / 历史任务”。
List<TaskBatchGroup> groupTasks(Iterable<ConvertTask> source) {
  final tasks = mergeTaskPages(const [], source);
  if (tasks.isEmpty) return const [];

  final batchTasks = <String, List<ConvertTask>>{};
  final batchIds = <String, int?>{};
  final batchNames = <String, String?>{};
  for (final task in tasks) {
    final key = task.batchId == null ? historyBatchKey : 'batch_${task.batchId}';
    batchTasks.putIfAbsent(key, () => []).add(task);
    batchIds[key] = task.batchId;
    // 同一批次内以第一个非空名称作为批次名
    if (batchNames[key] == null &&
        task.batchName != null &&
        task.batchName!.trim().isNotEmpty) {
      batchNames[key] = task.batchName!.trim();
    }
  }

  final groups = <TaskBatchGroup>[];
  batchTasks.forEach((key, list) {
    list.sort(compareTaskDesc);
    final byFormat = <String, List<ConvertTask>>{};
    for (final task in list) {
      final format = task.targetFormat.trim().isEmpty
          ? 'unknown'
          : task.targetFormat.trim().toLowerCase();
      byFormat.putIfAbsent(format, () => []).add(task);
    }
    final formatEntries = byFormat.entries.map((entry) {
      final sorted = entry.value..sort(compareTaskDesc);
      return TaskFormatGroup(
        format: entry.key,
        tasks: sorted,
        latestAt: _parseTime(sorted.first.createdAt),
      );
    }).toList();
    final byFormatName = {for (final group in formatEntries) group.format: group};
    final orderedFormats = orderTargetFormatGroups([
      for (final group in formatEntries)
        TargetFormatGroupInput(
          format: group.format,
          count: group.tasks.length,
        ),
    ]);
    final formatGroups = [
      for (final input in orderedFormats) byFormatName[input.format]!,
    ];

    final batchId = batchIds[key];
    final batchName = batchNames[key];
    final title = batchId == null
        ? historyBatchTitle
        : (batchName != null && batchName.trim().isNotEmpty
              ? batchName.trim()
              : '批次 #$batchId');
    groups.add(
      TaskBatchGroup(
        batchId: batchId,
        title: title,
        formatGroups: formatGroups,
        tasks: list,
        latestAt: _parseTime(list.first.createdAt),
      ),
    );
  });

  groups.sort((a, b) {
    final timeA = a.latestAt;
    final timeB = b.latestAt;
    if (timeA != null && timeB != null) {
      final byTime = timeB.compareTo(timeA);
      if (byTime != 0) return byTime;
    } else if (timeA != null) {
      return -1;
    } else if (timeB != null) {
      return 1;
    }
    // 同一时间：有批次 id 的排在历史组之前，id 大的在前
    if (a.batchId != null && b.batchId == null) return -1;
    if (a.batchId == null && b.batchId != null) return 1;
    if (a.batchId != null && b.batchId != null) {
      return b.batchId!.compareTo(a.batchId!);
    }
    return 0;
  });
  return groups;
}

/// ZIP 归档保存时的建议文件名（与后端归档命名口径一致，仅用于前端另存为提示）。
String archiveFileName(TaskBatchGroup group) {
  final id = group.batchId;
  if (id == null) return 'batch.zip';
  final base = group.title
      .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '_')
      .trim();
  final safe = base.isEmpty || base == historyBatchTitle ? 'batch-$id' : base;
  return safe.toLowerCase().endsWith('.zip') ? safe : '$safe.zip';
}

/// 外层默认折叠、内层默认展开；记录用户手动切换，轮询/刷新不重置。
class TaskExpansionState {
  final Set<String> _expandedBatches = <String>{};
  final Set<String> _collapsedFormats = <String>{};

  bool isBatchExpanded(String batchKey) => _expandedBatches.contains(batchKey);

  bool isFormatExpanded(String batchKey, String format) =>
      !_collapsedFormats.contains('$batchKey::$format');

  void toggleBatch(String batchKey) {
    if (!_expandedBatches.add(batchKey)) {
      _expandedBatches.remove(batchKey);
    }
  }

  void toggleFormat(String batchKey, String format) {
    final key = '$batchKey::$format';
    if (!_collapsedFormats.add(key)) {
      _collapsedFormats.remove(key);
    }
  }
}
