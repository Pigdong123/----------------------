import '../core/api/api_client.dart';
import '../core/utils/json_utils.dart';
import '../models/models.dart';

class AuthService {
  final ApiClient _api = ApiClient.instance;

  Future<User> guest() async =>
      User.fromJson(asMap(await _api.post('/auth/guest')));

  Future<LoginResponse> login(
    String username,
    String password, {
    String? guestToken,
  }) async {
    final data = await _api.post(
      '/auth/login',
      data: {'username': username, 'password': password},
      headers: guestToken == null || guestToken.isEmpty
          ? null
          : {'X-Guest-Token': guestToken},
    );
    return LoginResponse.fromJson(asMap(data));
  }

  Future<User> register({
    required String username,
    required String password,
    String? role,
    String? guestToken,
  }) async {
    final data = await _api.post(
      '/auth/register',
      data: {
        'username': username,
        'password': password,
        if (role != null && role.isNotEmpty) 'role': role,
      },
      headers: guestToken == null || guestToken.isEmpty
          ? null
          : {'X-Guest-Token': guestToken},
    );
    return User.fromJson(asMap(data));
  }

  Future<User> me() async => User.fromJson(asMap(await _api.get('/auth/me')));

  Future<void> logout() async {
    await _api.post('/auth/logout');
  }

  Future<void> guestLogout(String token) async {
    await _api.post('/auth/guest/logout', query: {'token': token});
  }
}
