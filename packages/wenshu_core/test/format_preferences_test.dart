import 'package:flutter_test/flutter_test.dart';

import 'package:wenshu_core/core/state/format_preferences_controller.dart';
import 'package:wenshu_core/models/models.dart';
import 'package:wenshu_core/services/preference_service.dart';

class _FakePreferenceService implements PreferenceService {
  FormatPreferences current = FormatPreferences.defaults;
  int gets = 0;
  int saves = 0;
  bool failSave = false;
  bool failLoad = false;

  @override
  Future<FormatPreferences> get() async {
    gets++;
    if (failLoad) throw StateError('load failed');
    return current;
  }

  @override
  Future<FormatPreferences> save(FormatPreferences preferences) async {
    saves++;
    if (failSave) throw StateError('save failed');
    current = preferences;
    return current;
  }
}

void main() {
  test('guests change groups in memory without API calls', () async {
    final api = _FakePreferenceService();
    final controller = FormatPreferencesController.forTest(service: api);
    await controller.load(isGuest: true);
    await controller.toggle('jpgJpeg', true, isGuest: true);
    expect(controller.value.jpgJpeg, isTrue);
    expect(api.saves, 0);
    controller.resetForLogout();
    await controller.load(isGuest: true);
    expect(controller.value.jpgJpeg, isFalse);
  });

  test('logged user loads and saves four groups', () async {
    final api = _FakePreferenceService();
    api.current = const FormatPreferences(docDocx: true);
    final controller = FormatPreferencesController.forTest(service: api);
    await controller.load(isGuest: false);
    expect(controller.value.docDocx, isTrue);
    await controller.toggle('pptPptx', true, isGuest: false);
    expect(api.saves, 1);
    expect(api.current.pptPptx, isTrue);
    expect(api.current.docDocx, isTrue);
  });

  test('save failure keeps session value and exposes error', () async {
    final api = _FakePreferenceService()..failSave = true;
    final controller = FormatPreferencesController.forTest(service: api);
    await controller.load(isGuest: false);
    await controller.toggle('tifTiff', true, isGuest: false);
    expect(controller.value.tifTiff, isTrue);
    expect(controller.error, contains('保存失败'));
  });

  test('equivalence group defaults and labels are fixed', () {
    expect(FormatPreferences.defaults.jpgJpeg, isFalse);
    expect(formatEquivalenceGroups['jpgJpeg'], ['jpg', 'jpeg']);
    expect(formatEquivalenceGroups['docDocx'], ['doc', 'docx']);
    expect(formatEquivalenceGroups['pptPptx'], ['ppt', 'pptx']);
    expect(formatEquivalenceGroups['tifTiff'], ['tif', 'tiff']);
  });
}
