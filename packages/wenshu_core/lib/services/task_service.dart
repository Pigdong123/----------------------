import 'dart:typed_data';

import '../core/api/api_client.dart';
import '../core/utils/json_utils.dart';
import '../models/models.dart';

class TaskService {
  final ApiClient _api = ApiClient.instance;

  Future<ConvertTask> create({
    required int sourceFileId,
    required String targetFormat,
    Map<String, dynamic> params = const {},
  }) async {
    final data = await _api.post(
      '/tasks',
      data: {
        'sourceFileId': sourceFileId,
        'targetFormat': targetFormat,
        'params': params,
      },
    );
    return ConvertTask.fromJson(asMap(data));
  }

  Future<PageData<ConvertTask>> list({
    int pageNum = 1,
    int pageSize = 10,
    String? status,
  }) async {
    final data = await _api.get(
      '/tasks',
      query: {
        'pageNum': pageNum,
        'pageSize': pageSize,
        if (status != null && status.isNotEmpty) 'status': status,
      },
    );
    return PageData.fromJson(asMap(data), ConvertTask.fromJson);
  }

  Future<BatchCreateResult> createBatch({
    String? name,
    required List<Map<String, dynamic>> items,
  }) async {
    final data = await _api.post(
      '/tasks/batches',
      data: {
        if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
        'items': items,
      },
    );
    return BatchCreateResult.fromJson(asMap(data));
  }

  Future<ConvertTask> detail(int taskId) async =>
      ConvertTask.fromJson(asMap(await _api.get('/tasks/$taskId')));

  Future<void> cancel(int taskId) async {
    await _api.post('/tasks/$taskId/cancel');
  }

  Future<ConvertTask> retry(int taskId) async =>
      ConvertTask.fromJson(asMap(await _api.post('/tasks/$taskId/retry')));

  Future<Uint8List> download(
    int taskId, {
    void Function(int received, int total)? onProgress,
  }) {
    return _api.download('/tasks/$taskId/download', onProgress: onProgress);
  }

  /// 批次产物 ZIP：使用当前登录/访客 JWT 鉴权，不走单任务一次性下载令牌。
  Future<Uint8List> downloadBatchArchive(
    int batchId, {
    void Function(int received, int total)? onProgress,
  }) {
    return _api.download(
      '/tasks/batches/$batchId/archive.zip',
      onProgress: onProgress,
    );
  }
}
