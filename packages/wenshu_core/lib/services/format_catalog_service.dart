import '../core/api/api_client.dart';
import '../core/utils/json_utils.dart';
import '../models/models.dart';

class FormatCatalogService {
  final ApiClient _api = ApiClient.instance;

  Future<FormatCatalog> fetch() async =>
      FormatCatalog.fromJson(asMap(await _api.get('/formats')));
}
