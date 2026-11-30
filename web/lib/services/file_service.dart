import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../core/api/api_client.dart';
import '../core/utils/json_utils.dart';
import '../models/models.dart';

class FileService {
  final ApiClient _api = ApiClient.instance;

  Future<UploadResponse> upload({
    required String name,
    String? path,
    Uint8List? bytes,
    void Function(int sent, int total)? onProgress,
  }) async {
    final MultipartFile multipart;
    if (path != null && path.isNotEmpty) {
      multipart = await MultipartFile.fromFile(path, filename: name);
    } else {
      multipart = MultipartFile.fromBytes(bytes ?? Uint8List(0), filename: name);
    }
    final form = FormData.fromMap({'file': multipart});
    final data = await _api.upload('/files', form, onProgress: onProgress);
    return UploadResponse.fromJson(asMap(data));
  }

  Future<PageData<FileRecord>> list({
    int pageNum = 1,
    int pageSize = 10,
  }) async {
    final data = await _api.get(
      '/files',
      query: {'pageNum': pageNum, 'pageSize': pageSize},
    );
    return PageData.fromJson(asMap(data), FileRecord.fromJson);
  }

  Future<FileRecord> detail(int fileId) async =>
      FileRecord.fromJson(asMap(await _api.get('/files/$fileId')));

  Future<void> delete(int fileId) async {
    await _api.delete('/files/$fileId');
  }

  Future<RecommendResponse> recommend(int fileId) async =>
      RecommendResponse.fromJson(
        asMap(await _api.post('/files/$fileId/recommend')),
      );
}
