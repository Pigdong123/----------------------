import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/models.dart';
import '../../services/auth_service.dart';
import '../api/api_client.dart';
import '../state/format_preferences_controller.dart';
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
  bool get isGuest => _user?.role == 'GUEST';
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
    if (_token == null || _user == null) {
      await ensureGuest();
    }
    _ready = true;
    notifyListeners();
  }

  /// 无登录进入：自动创建/恢复访客令牌。失败时保持未登录，展示登录页。
  Future<void> ensureGuest() async {
    if (_token != null && _user != null) {
      return;
    }
    try {
      final guest = await AuthService().guest();
      _token = guest.token;
      _user = guest;
      final prefs = await SharedPreferences.getInstance();
      if (_token != null) {
        await prefs.setString(_kToken, _token!);
      }
      await prefs.setString(_kUser, jsonEncode(guest.toJson()));
      ApiClient.instance.configure(token: _token);
      await FormatPreferencesController.instance.load(isGuest: true);
      notifyListeners();
    } catch (_) {
      // 访客创建失败：保留未登录状态，不阻断登录页
    }
  }

  Future<void> login(String username, String password) async {
    final response = await AuthService().login(
      username,
      password,
      guestToken: isGuest ? _token : null,
    );
    _token = response.token;
    _user = response.user;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kToken, _token!);
    await prefs.setString(_kUser, jsonEncode(response.user.toJson()));
    ApiClient.instance.configure(token: _token);
    await FormatPreferencesController.instance.load(isGuest: false);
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
      guestToken: isGuest ? _token : null,
    );
    // 注册成功时后端已完成访客合并并删除访客会话；清理本地访客态，等待登录
    await _clearSession();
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
      if (isGuest && _token != null) {
        await AuthService().guestLogout(_token!);
      } else {
        await AuthService().logout();
      }
    } catch (_) {
      // 忽略退出接口异常，本地会话仍需清理
    }
    await _clearSession();
  }

  Future<void> _clearSession() async {
    _token = null;
    _user = null;
    FormatPreferencesController.instance.resetForLogout();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kToken);
    await prefs.remove(_kUser);
    ApiClient.instance.configure(token: null);
    notifyListeners();
  }

  void _handleUnauthorized() {
    if (_token == null) return;
    final wasGuest = isGuest;
    _clearSession().then((_) {
      if (wasGuest) {
        ensureGuest();
      }
    });
  }
}
