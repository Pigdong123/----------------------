import '../core/api/api_client.dart';
import '../core/utils/json_utils.dart';
import '../models/models.dart';

class NotificationService {
  final ApiClient _api = ApiClient.instance;

  Future<PageData<AppNotification>> list({
    int pageNum = 1,
    int pageSize = 20,
  }) async {
    final data = await _api.get(
      '/notifications',
      query: {'pageNum': pageNum, 'pageSize': pageSize},
    );
    return PageData.fromJson(asMap(data), AppNotification.fromJson);
  }

  Future<int> unreadCount() async {
    final data = await _api.get('/notifications/unread-count');
    return asInt(data);
  }

  Future<void> markAllRead() async {
    await _api.post('/notifications/read-all');
  }
}
