import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wenshu_core/core/widgets/task_card.dart';
import 'package:wenshu_core/models/models.dart';

ConvertTask _task({
  int id = 1,
  String status = 'SUCCESS',
  String? errorMsg,
  String targetFormat = 'webp',
}) {
  return ConvertTask(
    id: id,
    sourceFileId: 100,
    batchId: 9,
    batchName: '补漏测试',
    sourceFileName: '较长的示例文件名 sample.docx',
    targetFormat: targetFormat,
    params: const {},
    status: status,
    statusDesc: '',
    priority: 0,
    retryCount: 0,
    createdAt: '2026-12-29 07:20:00',
    errorMsg: errorMsg,
  );
}

Widget _host(Widget child) => MaterialApp(
      home: Scaffold(
        body: SizedBox(width: 400, child: child),
      ),
    );

void main() {
  test('status icons cover statuses', () {
    expect(taskStatusIcon('SUCCESS'), Icons.check_circle_outlined);
    expect(taskStatusIcon('DOWNLOADED'), Icons.download_done_outlined);
    expect(taskStatusIcon('QUEUED'), Icons.schedule_outlined);
    expect(taskStatusIcon('FAILED'), Icons.error_outline);
    expect(taskStatusIcon('unknown'), Icons.help_outline);
  });

  testWidgets('success card is full width, compact, icon left and download right of status text', (tester) async {
    var tapped = 0;
    var downloaded = 0;
    await tester.pumpWidget(_host(TaskCard(
      task: _task(id: 11, status: 'SUCCESS'),
      onTap: () => tapped++,
      onDownload: () => downloaded++,
    )));

    final cardRect = tester.getRect(find.byKey(const ValueKey('task-card-11')));
    final iconRect = tester.getRect(find.byKey(const ValueKey('task-status-icon-11')));
    final statusRect = tester.getRect(find.byKey(const ValueKey('task-status-text-11')));
    final downloadRect = tester.getRect(find.byKey(const ValueKey('task-download-11')));

    expect(cardRect.width, 400, reason: '任务卡保持全宽');
    expect(cardRect.height, lessThan(70), reason: '压缩后单行成功任务卡应明显更矮');
    expect(iconRect.left, lessThan(statusRect.left), reason: '状态图标在左侧');
    expect(statusRect.left, greaterThan(cardRect.center.dx), reason: '状态文本位于右侧');
    expect(downloadRect.left, greaterThanOrEqualTo(statusRect.right - 0.5),
        reason: '下载按钮紧邻状态文本右侧');
    expect(downloadRect.right, lessThanOrEqualTo(cardRect.right + 0.5));

    await tester.tap(find.byKey(const ValueKey('task-download-11')));
    expect(downloaded, 1);
    await tester.tap(find.byKey(const ValueKey('task-card-11')));
    expect(tapped, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('downloaded task still offers per-file download', (tester) async {
    await tester.pumpWidget(_host(TaskCard(
      task: _task(id: 12, status: 'DOWNLOADED'),
      onTap: () {},
      onDownload: () {},
    )));
    expect(find.byKey(const ValueKey('task-download-12')), findsOneWidget);
    expect(find.text('已下载'), findsOneWidget);
  });

  testWidgets('failed card keeps error text and retry action', (tester) async {
    var retried = 0;
    await tester.pumpWidget(_host(TaskCard(
      task: _task(id: 13, status: 'FAILED', errorMsg: '转换失败：示例错误'),
      onTap: () {},
      onRetry: () => retried++,
    )));

    expect(find.byKey(const ValueKey('task-error-13')), findsOneWidget);
    expect(find.text('转换失败：示例错误'), findsOneWidget);
    expect(find.byKey(const ValueKey('task-retry-13')), findsOneWidget);
    expect(find.byKey(const ValueKey('task-download-13')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('task-retry-13')));
    expect(retried, 1);
    final iconRect = tester.getRect(find.byKey(const ValueKey('task-status-icon-13')));
    final statusRect = tester.getRect(find.byKey(const ValueKey('task-status-text-13')));
    expect(iconRect.left, lessThan(statusRect.left));
  });

  testWidgets('queued card keeps cancel action', (tester) async {
    var cancelled = 0;
    await tester.pumpWidget(_host(TaskCard(
      task: _task(id: 14, status: 'QUEUED'),
      onTap: () {},
      onCancel: () => cancelled++,
    )));
    expect(find.byKey(const ValueKey('task-cancel-14')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('task-cancel-14')));
    expect(cancelled, 1);
    expect(find.byKey(const ValueKey('task-download-14')), findsNothing);
  });

  testWidgets('busy download shows progress and disables download button', (tester) async {
    await tester.pumpWidget(_host(TaskCard(
      task: _task(id: 15, status: 'SUCCESS'),
      busy: true,
      onTap: () {},
      onDownload: () {},
    )));
    final button = tester.widget<TextButton>(
      find.byKey(const ValueKey('task-download-15')),
    );
    expect(button.onPressed, isNull);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('task-download-15')),
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
  });

  testWidgets('narrow 320 layout has no overflow', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(width: 320, child: TaskCard(
          task: _task(id: 16, status: 'FAILED', errorMsg: '错误信息较长但应省略显示'),
          onTap: () {},
          onRetry: () {},
        )),
      ),
    ));
    expect(tester.takeException(), isNull);
    final cardRect = tester.getRect(find.byKey(const ValueKey('task-card-16')));
    final statusRect = tester.getRect(find.byKey(const ValueKey('task-status-text-16')));
    expect(statusRect.right, lessThanOrEqualTo(cardRect.right));
  });
}
