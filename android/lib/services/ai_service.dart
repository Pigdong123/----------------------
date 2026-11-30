import '../core/api/api_client.dart';
import '../core/utils/json_utils.dart';
import '../models/models.dart';

class AiService {
  final ApiClient _api = ApiClient.instance;

  Future<Map<String, dynamic>> status() async =>
      asMap(await _api.get('/ai/status'));

  Future<RecommendResponse> recommend(int fileId) async =>
      RecommendResponse.fromJson(
        asMap(await _api.get('/ai/recommend/$fileId')),
      );

  Future<Map<String, dynamic>> params({
    required String sourceExt,
    required String targetFormat,
    int sizeBytes = 0,
  }) async => asMap(
    await _api.get(
      '/ai/params',
      query: {
        'sourceExt': sourceExt,
        'targetFormat': targetFormat,
        'sizeBytes': sizeBytes,
      },
    ),
  );

  Future<String> diagnose(String message) async =>
      asString(await _api.get('/ai/diagnose', query: {'message': message}));

  Future<String> chat(String question) async =>
      asString(await _api.get('/ai/chat', query: {'question': question}));

  Future<String> ocr(int fileId) async =>
      asString(await _api.post('/ai/ocr/$fileId'));
}
