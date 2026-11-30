import '../core/api/api_client.dart';
import '../core/utils/json_utils.dart';
import '../models/models.dart';

class SystemService {
  final ApiClient _api = ApiClient.instance;

  Future<SystemLimits> limits() async =>
      SystemLimits.fromJson(asMap(await _api.get('/system/limits')));
}
