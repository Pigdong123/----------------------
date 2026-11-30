import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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

void main() {
  testWidgets('home renders brand, upload and format grid from fake service', (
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
    expect(find.text('选择课程资源'), findsOneWidget);
    expect(find.text('支持的格式'), findsOneWidget);
    expect(find.text('文档'), findsOneWidget);
    expect(find.text('图片'), findsOneWidget);
    expect(find.text('PNG → WEBP'), findsOneWidget);
    expect(find.text('DOCX → PDF'), findsOneWidget);
    expect(find.text('共 2 种'), findsOneWidget);
  });

  testWidgets('format failure does not block upload and retry recovers', (
    tester,
  ) async {
    final fake = _FakeFormatService(failFirst: true);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: UploadScreen(formatService: fake)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('选择课程资源'), findsOneWidget);
    expect(find.text('格式目录加载失败'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);

    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('支持的格式'), findsOneWidget);
    expect(find.text('PNG → WEBP'), findsOneWidget);
  });
}
