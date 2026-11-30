import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:wenshu_core/core/utils/constants.dart';
import 'package:wenshu_core/screens/downloads_screen.dart';

void main() {
  testWidgets('DownloadsScreen never renders a dead external link', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: DownloadsScreen(platform: 'windows')),
    );

    expect(find.text('Windows 安装包'), findsOneWidget);
    expect(find.text('Android APK'), findsOneWidget);
    if (downloadsReleasesUrl.trim().isEmpty) {
      expect(find.text('安装包尚未发布'), findsWidgets);
      expect(find.text('前往下载'), findsNothing);
    } else {
      expect(find.text('前往下载'), findsWidgets);
    }
  });
}
