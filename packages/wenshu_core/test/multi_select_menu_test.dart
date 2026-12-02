import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:wenshu_core/core/widgets/multi_select_menu.dart';

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('menu shows count and disables target without common target', (
    tester,
  ) async {
    var choose = 0;
    await tester.pumpWidget(
      _host(
        MultiSelectMenu(
          selectedCount: 2,
          allSelected: false,
          targetBlockReason: '选中项没有共同有效目标格式',
          onClearSelection: () {},
          onToggleAll: () {},
          onExit: () {},
          onChooseTarget: () => choose++,
          onDelete: () {},
          onSettings: () {},
        ),
      ),
    );

    expect(find.text('已选 2 项'), findsOneWidget);
    expect(find.text('全选'), findsOneWidget);
    expect(find.text('选中项没有共同有效目标格式'), findsOneWidget);
    final target = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, '目标格式'),
    );
    expect(target.onPressed, isNull);
    await tester.tap(find.text('目标格式'), warnIfMissed: false);
    await tester.pump();
    expect(choose, 0);
  });

  testWidgets('menu enables target and forwards actions when common target', (
    tester,
  ) async {
    var choose = 0;
    var clear = 0;
    var toggle = 0;
    var exit = 0;
    var remove = 0;
    var settings = 0;
    await tester.pumpWidget(
      _host(
        MultiSelectMenu(
          selectedCount: 3,
          allSelected: true,
          targetBlockReason: null,
          onClearSelection: () => clear++,
          onToggleAll: () => toggle++,
          onExit: () => exit++,
          onChooseTarget: () => choose++,
          onDelete: () => remove++,
          onSettings: () => settings++,
        ),
      ),
    );

    expect(find.text('取消全选'), findsOneWidget);
    await tester.tap(find.text('目标格式'));
    await tester.pump();
    await tester.tap(find.text('取消选择'));
    await tester.pump();
    await tester.tap(find.text('取消全选'));
    await tester.pump();
    await tester.tap(find.text('批量删除'));
    await tester.pump();
    await tester.tap(find.text('设置'));
    await tester.pump();
    await tester.tap(find.byTooltip('退出多选'));
    await tester.pump();

    expect(choose, 1);
    expect(clear, 1);
    expect(toggle, 1);
    expect(remove, 1);
    expect(settings, 1);
    expect(exit, 1);
  });

  testWidgets('clear and delete are disabled when nothing selected', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        MultiSelectMenu(
          selectedCount: 0,
          allSelected: false,
          targetBlockReason: '请选择文件',
          onClearSelection: () {},
          onToggleAll: () {},
          onExit: () {},
          onChooseTarget: () {},
          onDelete: () {},
          onSettings: () {},
        ),
      ),
    );
    final clear = tester.widget<TextButton>(
      find.widgetWithText(TextButton, '取消选择'),
    );
    expect(clear.onPressed, isNull);
    final remove = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, '批量删除'),
    );
    expect(remove.onPressed, isNull);
    expect(find.text('请选择文件'), findsOneWidget);
  });
}
