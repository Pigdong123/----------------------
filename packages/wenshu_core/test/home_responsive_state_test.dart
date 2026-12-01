import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:wenshu_core/core/auth/session.dart';
import 'package:wenshu_core/core/state/app_scope.dart';
import 'package:wenshu_core/core/state/home_controller.dart';
import 'package:wenshu_core/screens/home_shell.dart';

void main() {
  testWidgets('format expansion survives 800 -> 600 rail/bar switch', (
    tester,
  ) async {
    HomeController.tabIndex.value = 0;
    tester.view.physicalSize = const Size(1200, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final session = AppSession();
    await tester.pumpWidget(
      AppScope(
        session: session,
        child: const MaterialApp(home: HomeShell()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));

    final hint = find.text('查看支持的格式');
    expect(hint, findsOneWidget);
    await tester.tap(hint);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('支持的格式'), findsOneWidget);

    tester.view.physicalSize = const Size(600, 2000);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('支持的格式'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    session.dispose();
  });
}
