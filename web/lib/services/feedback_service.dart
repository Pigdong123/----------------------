import '../core/api/api_client.dart';
import '../core/utils/json_utils.dart';
import '../models/models.dart';

class FeedbackService {
  final ApiClient _api = ApiClient.instance;

  Future<Feedback> submit({
    required int taskId,
    required int rating,
    String? comment,
  }) async {
    final data = await _api.post(
      '/feedback',
      data: {
        'taskId': taskId,
        'rating': rating,
        if (comment != null && comment.isNotEmpty) 'comment': comment,
      },
    );
    return Feedback.fromJson(asMap(data));
  }

  Future<PageData<Feedback>> listByTask(
    int taskId, {
    int pageNum = 1,
    int pageSize = 20,
  }) async {
    final data = await _api.get(
      '/feedback/task/$taskId',
      query: {'pageNum': pageNum, 'pageSize': pageSize},
    );
    return PageData.fromJson(asMap(data), Feedback.fromJson);
  }
}
