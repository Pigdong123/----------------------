import '../core/api/api_client.dart';
import '../core/utils/json_utils.dart';
import '../models/models.dart';

class AdminService {
  final ApiClient _api = ApiClient.instance;

  Future<PageData<UserAdmin>> users({
    int pageNum = 1,
    int pageSize = 20,
    String? keyword,
    String? role,
  }) async {
    final data = await _api.get(
      '/admin/users',
      query: {
        'pageNum': pageNum,
        'pageSize': pageSize,
        if (keyword != null && keyword.isNotEmpty) 'keyword': keyword,
        if (role != null && role.isNotEmpty) 'role': role,
      },
    );
    return PageData.fromJson(asMap(data), UserAdmin.fromJson);
  }

  Future<void> updateRole(int userId, String role) async {
    await _api.put('/admin/users/$userId/role', query: {'role': role});
  }

  Future<void> updateEnabled(int userId, bool enabled) async {
    await _api.put(
      '/admin/users/$userId/enabled',
      query: {'enabled': enabled},
    );
  }

  Future<void> updateQuota(
    int userId, {
    int? dailyLimit,
    int? storageLimit,
  }) async {
    await _api.put(
      '/admin/users/$userId/quota',
      data: {
        if (dailyLimit != null) 'dailyLimit': dailyLimit,
        if (storageLimit != null) 'storageLimit': storageLimit,
      },
    );
  }

  Future<List<FormatTemplate>> templates() async {
    final data = asList(await _api.get('/admin/templates'));
    return data
        .map((item) => FormatTemplate.fromJson(asMap(item)))
        .toList();
  }

  Future<void> createTemplate(Map<String, dynamic> body) async {
    await _api.post('/admin/templates', data: body);
  }

  Future<void> updateTemplate(int id, Map<String, dynamic> body) async {
    await _api.put('/admin/templates/$id', data: body);
  }

  Future<void> deleteTemplate(int id) async {
    await _api.delete('/admin/templates/$id');
  }

  Future<void> toggleTemplate(int id, bool enabled) async {
    await _api.put(
      '/admin/templates/$id/toggle',
      query: {'enabled': enabled},
    );
  }

  Future<Map<String, dynamic>> statsOverview() async =>
      asMap(await _api.get('/admin/stats/overview'));

  Future<List<Map<String, dynamic>>> statsByFormat(int days) async {
    final data = asList(
      await _api.get('/admin/stats/formats', query: {'days': days}),
    );
    return data.map(asMap).toList();
  }

  Future<List<Map<String, dynamic>>> statsByStatus() async {
    final data = asList(await _api.get('/admin/stats/status'));
    return data.map(asMap).toList();
  }

  Future<PageData<AuditLogEntry>> audit({
    int pageNum = 1,
    int pageSize = 20,
    String? action,
  }) async {
    final data = await _api.get(
      '/admin/audit',
      query: {
        'pageNum': pageNum,
        'pageSize': pageSize,
        if (action != null && action.isNotEmpty) 'action': action,
      },
    );
    return PageData.fromJson(asMap(data), AuditLogEntry.fromJson);
  }
}
