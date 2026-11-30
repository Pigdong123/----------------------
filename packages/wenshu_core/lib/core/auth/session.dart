import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/models.dart';
import '../../services/auth_service.dart';
import '../api/api_client.dart';
import '../utils/json_utils.dart';

class AppSession extends ChangeNotifier {
  static const _kToken = 'wenshu_token';
  static const _kUser = 'wenshu_user';
  static const _kBaseUrl = 'wenshu_base_url';

  String? _token;
  User? _user;
  String _baseUrl = ApiClient.defaultBaseUrl();
  bool _ready = false;

  bool get ready => _ready;
  bool get isLoggedIn => _token != null && _user != null;
  String? get token => _token;
  User? get user => _user;
  String get baseUrl => _baseUrl;
  bool get isAdmin => _user?.isAdmin ?? false;
  bool get isOps => _user?.isOps ?? false;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _baseUrl = prefs.getString(_kBaseUrl) ?? ApiClient.defaultBaseUrl();
    _token = prefs.getString(_kToken);
    final userJson = prefs.getString(_kUser);
    if (userJson != null && userJson.isNotEmpty) {
      try {
        _user = User.fromJson(asMap(jsonDecode(userJson)));
      } catch (_) {
        _user = null;
      }
    }
    if (_token != null && _user == null) {
      _token = null;
    }
    ApiClient.instance.configure(baseUrl: _baseUrl, token: _token);
    ApiClient.instance.onUnauthorized = _handleUnauthorized;
    _ready = true;
    notifyListeners();
  }

  Future<void> login(String username, String password) async {
    final response = await AuthService().login(username, password);
    _token = response.token;
    _user = response.user;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kToken, _token!);
    await prefs.setString(_kUser, jsonEncode(response.user.toJson()));
    ApiClient.instance.configure(token: _token);
    notifyListeners();
  }

  Future<void> register({
    required String username,
    required String password,
    String? role,
  }) async {
    await AuthService().register(
      username: username,
      password: password,
      role: role,
    );
  }

  Future<void> updateBaseUrl(String url) async {
    _baseUrl = ApiClient.normalize(url);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kBaseUrl, _baseUrl);
    ApiClient.instance.configure(baseUrl: _baseUrl, token: _token);
    notifyListeners();
  }

  Future<void> logout() async {
    try {
      await AuthService().logout();
    } catch (_) {
      // 忽略退出接口异常，本地会话仍需清理
    }
    await _clearSession();
  }

  Future<void> _clearSession() async {
    _token = null;
    _user = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kToken);
    await prefs.remove(_kUser);
    ApiClient.instance.configure(token: null);
    notifyListeners();
  }

  void _handleUnauthorized() {
    if (_token == null) return;
    _token = null;
    _user = null;
    ApiClient.instance.configure(token: null);
    SharedPreferences.getInstance().then((prefs) {
      prefs.remove(_kToken);
      prefs.remove(_kUser);
    });
    notifyListeners();
  }
}
