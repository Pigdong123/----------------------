import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:wenshu_core/core/utils/constants.dart';
import 'package:wenshu_core/core/widgets/common_widgets.dart';

void main() {
  test('状态字典包含关键状态', () {
    expect(taskStatusLabels['SUCCESS'], '成功');
    expect(taskStatusLabels['FAILED'], '失败');
    expect(roleLabels['SYS_ADMIN'], '系统管理员');
  });

  testWidgets('状态徽章渲染中文标签', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: StatusBadge(status: 'SUCCESS')),
      ),
    );
    expect(find.text('成功'), findsOneWidget);
  });
}
