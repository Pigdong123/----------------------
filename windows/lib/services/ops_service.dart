import '../core/api/api_client.dart';
import '../core/utils/json_utils.dart';

class OpsService {
  final ApiClient _api = ApiClient.instance;

  Future<Map<String, dynamic>> queue() async =>
      asMap(await _api.get('/ops/queue'));

  Future<Map<String, dynamic>> engines() async =>
      asMap(await _api.get('/ops/engines'));

  Future<Map<String, dynamic>> storage() async =>
      asMap(await _api.get('/ops/storage'));

  Future<Map<String, dynamic>> overview() async =>
      asMap(await _api.get('/ops/overview'));

  Future<Map<String, dynamic>> cleanup() async =>
      asMap(await _api.post('/ops/maintenance/cleanup'));
}
