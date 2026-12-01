import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:wenshu_core/core/state/app_route_observer.dart';
import 'package:wenshu_core/core/state/home_controller.dart';
import 'package:wenshu_core/models/models.dart';
import 'package:wenshu_core/screens/upload_screen.dart';
import 'package:wenshu_core/services/format_catalog_service.dart';

const _image = FormatOption(
  sourceExt: 'png',
  targetExt: 'webp',
  engine: 'IMAGEMAGICK',
  category: 'image',
  available: true,
);

const _document = FormatOption(
  sourceExt: 'docx',
  targetExt: 'pdf',
  engine: 'LIBREOFFICE',
  category: 'document',
  available: true,
);

const _catalog = FormatCatalog(
  total: 2,
  formats: [_image, _document],
  grouped: {
    'document': [_document],
    'image': [_image],
  },
);

class _FakeFormatService extends FormatCatalogService {
  final bool failFirst;
  int calls = 0;

  _FakeFormatService({this.failFirst = false});

  @override
  Future<FormatCatalog> fetch() async {
    calls++;
    if (failFirst && calls == 1) {
      throw Exception('formats unavailable');
    }
    return _catalog;
  }
}


Future<void> _tapExpand(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1200, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpAndSettle();
  final finder = find.text('查看支持的格式');
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    HomeController.tabIndex.value = 0;
  });

  testWidgets('home starts collapsed and expands formats from the hint', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: UploadScreen(formatService: _FakeFormatService()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('文枢'), findsOneWidget);
    expect(find.text('文件篮'), findsOneWidget);
    expect(find.text('拖拽文件到此处，或选择文件'), findsOneWidget);
    expect(find.text('向下滚动查看支持的格式'), findsOneWidget);
    expect(find.text('查看支持的格式'), findsOneWidget);
    expect(find.text('支持的格式'), findsNothing);
    expect(find.byKey(const ValueKey('format-png-webp')), findsNothing);

    await _tapExpand(tester);
    await tester.pump();
    expect(find.byType(AnimatedSize), findsOneWidget);
    expect(find.byType(AnimatedSwitcher), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('支持的格式'), findsOneWidget);
    await tester.pumpAndSettle();

    expect(find.text('支持的格式'), findsOneWidget);
    expect(find.text('文档'), findsOneWidget);
    expect(find.text('图片'), findsOneWidget);
    expect(find.byKey(const ValueKey('format-png-webp')), findsOneWidget);
    expect(find.byKey(const ValueKey('format-docx-pdf')), findsOneWidget);
    expect(find.text('共 2 种'), findsOneWidget);
  });

  testWidgets('first scroll expands formats and back-scroll keeps them open', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: UploadScreen(formatService: _FakeFormatService()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('format-png-webp')), findsNothing);

    await tester.drag(find.byType(ListView), const Offset(0, -320));
    await tester.pumpAndSettle();
    expect(find.text('支持的格式'), findsOneWidget);
    expect(find.byKey(const ValueKey('format-png-webp')), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, 320));
    await tester.pumpAndSettle();
    expect(find.text('支持的格式'), findsOneWidget);
    expect(find.byKey(const ValueKey('format-png-webp')), findsOneWidget);
  });

  testWidgets('leaving home collapses and return stays collapsed until scroll', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: UploadScreen(formatService: _FakeFormatService()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _tapExpand(tester);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('format-png-webp')), findsOneWidget);

    HomeController.tabIndex.value = 1;
    await tester.pumpAndSettle();
    expect(find.text('支持的格式'), findsNothing);
    expect(find.text('查看支持的格式'), findsOneWidget);

    HomeController.tabIndex.value = 0;
    await tester.pumpAndSettle();
    expect(find.text('支持的格式'), findsNothing);

    await tester.drag(find.byType(ListView), const Offset(0, -320));
    await tester.pumpAndSettle();
    expect(find.text('支持的格式'), findsOneWidget);
    expect(find.byKey(const ValueKey('format-png-webp')), findsOneWidget);
  });

  testWidgets('returning from a pushed page collapses formats until scroll', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [appRouteObserver],
        home: Builder(
          builder: (context) => Scaffold(
            body: Column(
              children: [
                TextButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => Scaffold(
                          appBar: AppBar(),
                          body: const Center(child: Text('pushed-page')),
                        ),
                      ),
                    );
                  },
                  child: const Text('push-page'),
                ),
                Expanded(
                  child: UploadScreen(formatService: _FakeFormatService()),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _tapExpand(tester);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('format-png-webp')), findsOneWidget);

    await tester.tap(find.text('push-page'));
    await tester.pumpAndSettle();
    expect(find.text('pushed-page'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('支持的格式'), findsNothing);
    expect(find.text('查看支持的格式'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -320));
    await tester.pumpAndSettle();
    expect(find.text('支持的格式'), findsOneWidget);
  });

  testWidgets('format failure is hidden until expand and retry recovers', (
    tester,
  ) async {
    final fake = _FakeFormatService(failFirst: true);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: UploadScreen(formatService: fake)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('文件篮'), findsOneWidget);
    expect(find.text('格式目录加载失败'), findsNothing);

    await _tapExpand(tester);
    await tester.pumpAndSettle();
    expect(find.text('格式目录加载失败'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);

    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('支持的格式'), findsOneWidget);
    expect(find.byKey(const ValueKey('format-png-webp')), findsOneWidget);
  });
}
