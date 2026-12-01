import '../core/api/api_client.dart';
import '../core/utils/json_utils.dart';
import '../models/models.dart';

class PreferenceService {
  final ApiClient _api = ApiClient.instance;

  Future<FormatPreferences> get() async =>
      FormatPreferences.fromJson(asMap(await _api.get('/auth/preferences')));

  Future<FormatPreferences> save(FormatPreferences preferences) async =>
      FormatPreferences.fromJson(
        asMap(await _api.put('/auth/preferences', data: preferences.toJson())),
      );
}
