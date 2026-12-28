import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:wenshu_core/core/api/api_client.dart';
import 'package:wenshu_core/core/utils/task_grouping.dart';
import 'package:wenshu_core/models/models.dart';

ConvertTask _task(
  int id, {
  int? batchId,
  String? batchName,
  String format = 'pdf',
  String status = 'SUCCESS',
  String createdAt = '2026-12-05 10:00:00',
}) {
  return ConvertTask(
    id: id,
    sourceFileId: id + 100,
    batchId: batchId,
    batchName: batchName,
    sourceFileName: 'file_$id.docx',
    targetFormat: format,
    params: const {},
    status: status,
    statusDesc: '',
    priority: 0,
    retryCount: 0,
    createdAt: createdAt,
  );
}

void main() {
  group('ConvertTask batchId/batchName JSON', () {
    test('parses batch fields when present', () {
      final task = ConvertTask.fromJson({
        'id': 5,
        'sourceFileId': 8,
        'batchId': 12,
        'batchName': '课程作业',
        'sourceFileName': 'a.docx',
        'targetFormat': 'pdf',
        'status': 'SUCCESS',
      });
      expect(task.batchId, 12);
      expect(task.batchName, '课程作业');
    });

    test('legacy task without batch fields stays null instead of faking a batch', () {
      final task = ConvertTask.fromJson({
        'id': 6,
        'sourceFileId': 9,
        'sourceFileName': 'old.docx',
        'targetFormat': 'pdf',
        'status': 'SUCCESS',
      });
      expect(task.batchId, isNull);
      expect(task.batchName, isNull);
    });

    test('null batchId/batchName in JSON stay null', () {
      final task = ConvertTask.fromJson({
        'id': 7,
        'sourceFileId': 10,
        'batchId': null,
        'batchName': null,
        'sourceFileName': 'old.docx',
        'targetFormat': 'pdf',
        'status': 'SUCCESS',
      });
      expect(task.batchId, isNull);
      expect(task.batchName, isNull);
    });
  });

  group('groupTasks', () {
    test('groups by batch then format, sorts batches and tasks descending', () {
      final tasks = [
        _task(1, batchId: 10, batchName: 'A', format: 'pdf', createdAt: '2026-12-05 10:00:00'),
        _task(2, batchId: 10, batchName: 'A', format: 'pdf', createdAt: '2026-12-05 11:00:00'),
        _task(3, batchId: 10, batchName: 'A', format: 'docx', createdAt: '2026-12-05 12:00:00'),
        _task(4, batchId: 20, format: 'pdf', createdAt: '2026-12-05 09:00:00', status: 'DOWNLOADED'),
        _task(5, format: 'pdf', createdAt: '2026-12-05 08:00:00'),
        _task(6, format: 'docx', createdAt: '2026-12-05 07:30:00', status: 'FAILED'),
      ];

      final groups = groupTasks(tasks);

      expect(groups.map((g) => g.title).toList(), [
        'A',
        '批次 #20',
        '未分批 / 历史任务',
      ]);
      expect(groups.map((g) => g.batchId).toList(), [10, 20, null]);

      final first = groups.first;
      expect(first.formatGroups.map((g) => g.format).toList(), ['docx', 'pdf']);
      expect(first.formatGroups[1].tasks.map((t) => t.id).toList(), [2, 1]);
      expect(first.hasDownloadable, isTrue);
      expect(first.canDownloadArchive, isTrue);

      final unnamed = groups[1];
      expect(unnamed.formatGroups.single.tasks.single.id, 4);
      expect(unnamed.canDownloadArchive, isTrue, reason: 'DOWNLOADED 也可归档');

      final history = groups.last;
      expect(history.isHistory, isTrue);
      expect(history.title, historyBatchTitle);
      expect(history.canDownloadArchive, isFalse, reason: '未分批任务没有批次 ZIP');
      expect(history.hasDownloadable, isTrue);
    });

    test('batch latest time comes from newest task even if later format differs', () {
      final groups = groupTasks([
        _task(1, batchId: 1, batchName: '旧批次', format: 'pdf', createdAt: '2026-12-05 08:00:00'),
        _task(2, batchId: 2, batchName: '新批次', format: 'docx', createdAt: '2026-12-05 08:01:00'),
        _task(3, batchId: 1, batchName: '旧批次', format: 'docx', createdAt: '2026-12-05 09:00:00'),
      ]);
      expect(groups.map((g) => g.title).toList(), ['旧批次', '新批次']);
    });

    test('empty input returns empty list', () {
      expect(groupTasks(const []), isEmpty);
    });

    test('inner format groups follow 70/30 quantity+commonness order rather than latest time', () {
      final groups = groupTasks([
        _task(1, batchId: 30, batchName: '排序', format: 'webp', createdAt: '2026-12-05 12:00:00'),
        _task(2, batchId: 30, batchName: '排序', format: 'webp', createdAt: '2026-12-05 11:00:00'),
        _task(3, batchId: 30, batchName: '排序', format: 'webp', createdAt: '2026-12-05 10:00:00'),
        _task(4, batchId: 30, batchName: '排序', format: 'pdf', createdAt: '2026-12-05 09:00:00'),
        _task(5, batchId: 30, batchName: '排序', format: 'custom', createdAt: '2026-12-05 13:00:00'),
      ]);
      final formatOrder = groups.single.formatGroups.map((g) => g.format).toList();
      // pdf(1项,rank0)=0.2333 < custom(1项,rank1000)≈0.3 < webp(3项,rank11)=1.0
      expect(formatOrder, ['pdf', 'custom', 'webp']);
      // 每个格式组内任务仍稳定倒序
      expect(
        groups.single.formatGroups.last.tasks.map((t) => t.id).toList(),
        [1, 2, 3],
      );
    });

    test('format groups with equal score stay deterministic by commonness then name', () {
      final groups = groupTasks([
        _task(1, batchId: 31, format: 'mp3', createdAt: '2026-12-05 10:00:00'),
        _task(2, batchId: 31, format: 'pdf', createdAt: '2026-12-05 11:00:00'),
        _task(3, batchId: 31, format: 'zzz', createdAt: '2026-12-05 12:00:00'),
        _task(4, batchId: 31, format: 'aaa', createdAt: '2026-12-05 13:00:00'),
      ]);
      expect(
        groups.single.formatGroups.map((g) => g.format).toList(),
        ['pdf', 'mp3', 'aaa', 'zzz'],
      );
    });
  });

  group('mergeTaskPages', () {
    test('dedupes by id, keeps latest record and stable descending order', () {
      final existing = [
        _task(1, status: 'QUEUED', createdAt: '2026-12-05 10:00:00'),
        _task(5, createdAt: '2026-12-05 11:00:00'),
      ];
      final incoming = [
        _task(1, status: 'SUCCESS', createdAt: '2026-12-05 10:00:00'),
        _task(3, createdAt: '2026-12-05 12:00:00'),
        _task(5, createdAt: '2026-12-05 11:00:00'),
      ];

      final merged = mergeTaskPages(existing, incoming);

      expect(merged.map((t) => t.id).toList(), [3, 5, 1]);
      expect(merged.firstWhere((t) => t.id == 1).status, 'SUCCESS');
      expect(merged.length, 3);
    });

    test('loading another page keeps earlier loaded pages and does not duplicate', () {
      final page1 = [
        _task(60, batchId: 9, createdAt: '2026-12-05 12:00:00'),
        _task(55, batchId: 8, createdAt: '2026-12-05 11:00:00'),
      ];
      final page2 = [
        _task(55, batchId: 8, createdAt: '2026-12-05 11:00:00'),
        _task(40, batchId: 9, createdAt: '2026-12-05 10:00:00'),
        _task(30, createdAt: '2026-12-05 09:00:00'),
      ];

      final merged = mergeTaskPages(page1, page2);
      expect(merged.map((t) => t.id).toList(), [60, 55, 40, 30]);
      // 同一批次在分页后仍归并到原有组，不会重复建组
      final groups = groupTasks(merged);
      expect(groups.map((g) => g.batchId).toList(), [9, 8, null]);
      expect(groups.first.tasks.map((t) => t.id).toList(), [60, 40]);
    });
  });

  group('TaskExpansionState', () {
    test('outer collapsed and inner expanded by default', () {
      final state = TaskExpansionState();
      expect(state.isBatchExpanded('batch_1'), isFalse);
      expect(state.isFormatExpanded('batch_1', 'pdf'), isTrue);
      expect(state.isBatchExpanded(historyBatchKey), isFalse);
    });

    test('manual toggles survive refresh data and new batches default collapsed', () {
      final state = TaskExpansionState();
      state.toggleBatch('batch_1');
      expect(state.isBatchExpanded('batch_1'), isTrue);
      state.toggleFormat('batch_1', 'pdf');
      expect(state.isFormatExpanded('batch_1', 'pdf'), isFalse);

      // 模拟轮询刷新后的新分组列表：状态不重置
      groupTasks([
        _task(1, batchId: 1, format: 'docx'),
        _task(2, batchId: 2, format: 'pdf'),
      ]);
      expect(state.isBatchExpanded('batch_1'), isTrue);
      expect(state.isFormatExpanded('batch_1', 'pdf'), isFalse);
      expect(state.isFormatExpanded('batch_1', 'docx'), isTrue);
      expect(state.isBatchExpanded('batch_2'), isFalse, reason: '新批次默认折叠');

      state.toggleBatch('batch_1');
      expect(state.isBatchExpanded('batch_1'), isFalse);
    });
  });

  group('archiveFileName & API error payload', () {
    test('archive filename sanitizes illegal characters and falls back to batch id', () {
      final named = groupTasks([_task(1, batchId: 9, batchName: '作业:一/二?')]).single;
      expect(archiveFileName(named), '作业_一_二_.zip');
      final unnamed = groupTasks([_task(2, batchId: 10)]).single;
      expect(archiveFileName(unnamed), '批次 #10.zip');
      final alreadyZip = groupTasks([_task(3, batchId: 11, batchName: '资料.zip')]).single;
      expect(archiveFileName(alreadyZip), '资料.zip');
    });

    test('decodes JSON error bytes from 404/409/413 archive responses', () {
      for (final entry in {
        404: 'BATCH_NOT_FOUND',
        409: 'ARCHIVE_EMPTY',
        413: 'ARCHIVE_TOO_LARGE',
      }.entries) {
        final body = utf8.encode(jsonEncode({
          'code': entry.key,
          'message': '错误 ${entry.value}',
          'data': {'errorCode': entry.value},
        }));
        final error = ApiClient.mapErrorPayload(body, status: entry.key);
        expect(error, isNotNull);
        expect(error!.code, entry.key);
        expect(error.message, '错误 ${entry.value}');
        expect((error.data as Map)['errorCode'], entry.value);
      }
    });

    test('non-JSON error bytes fall back to null', () {
      expect(
        ApiClient.mapErrorPayload(utf8.encode('<html>oops</html>'), status: 500),
        isNull,
      );
    });
  });
}
