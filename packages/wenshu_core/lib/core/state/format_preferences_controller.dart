import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../../services/preference_service.dart';

class FormatPreferencesController extends ChangeNotifier {
  FormatPreferencesController._({PreferenceService? service})
      : _service = service ?? PreferenceService();

  factory FormatPreferencesController.forTest({PreferenceService? service}) =>
      FormatPreferencesController._(service: service);

  static final FormatPreferencesController instance =
      FormatPreferencesController._();

  final PreferenceService _service;

  FormatPreferences value = FormatPreferences.defaults;
  String? error;
  bool loading = false;
  bool? _loadedAsGuest;

  Future<void> load({required bool isGuest}) async {
    if (_loadedAsGuest == isGuest && !loading) return;
    _loadedAsGuest = isGuest;
    error = null;
    if (isGuest) {
      value = FormatPreferences.defaults;
      loading = false;
      notifyListeners();
      return;
    }
    loading = true;
    notifyListeners();
    try {
      value = await _service.get();
    } catch (err) {
      error = '同格式设置加载失败：$err';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> toggle(String key, bool enabled, {required bool isGuest}) async {
    value = value.withGroup(key, enabled);
    error = null;
    notifyListeners();
    if (isGuest) return;
    try {
      value = await _service.save(value);
    } catch (err) {
      error = '设置保存失败，当前会话保留新值：$err';
      notifyListeners();
    }
  }

  void resetForLogout() {
    _loadedAsGuest = null;
    value = FormatPreferences.defaults;
    error = null;
    loading = false;
    notifyListeners();
  }
}
