import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:wenshu_core/core/widgets/format_grid.dart';
import 'package:wenshu_core/models/models.dart';

const _options = [
  FormatOption(
    sourceExt: 'png',
    targetExt: 'webp',
    engine: 'IMAGEMAGICK',
    category: 'image',
    available: true,
  ),
  FormatOption(
    sourceExt: 'jpg',
    targetExt: 'png',
    engine: 'IMAGEMAGICK',
    category: 'image',
    available: true,
  ),
  FormatOption(
    sourceExt: 'bmp',
    targetExt: 'gif',
    engine: 'IMAGEMAGICK',
    category: 'image',
    available: true,
  ),
  FormatOption(
    sourceExt: 'tiff',
    targetExt: 'jpg',
    engine: 'IMAGEMAGICK',
    category: 'image',
    available: true,
  ),
];

const _catalog = FormatCatalog(
  total: 4,
  formats: _options,
  grouped: {'image': _options},
);

Future<void> _pumpAt(WidgetTester tester, double width) async {
  tester.view.physicalSize = const Size(1800, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            child: const SingleChildScrollView(child: FormatGrid(catalog: _catalog)),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('400/600 use two columns and keep odd/even vertical offsets', (
    tester,
  ) async {
    for (final width in [400.0, 600.0]) {
      await _pumpAt(tester, width);
      final first = tester.getTopLeft(
        find.byKey(const ValueKey('format-png-webp')),
      );
      final second = tester.getTopLeft(
        find.byKey(const ValueKey('format-jpg-png')),
      );
      final third = tester.getTopLeft(
        find.byKey(const ValueKey('format-bmp-gif')),
      );
      expect(second.dx, greaterThan(first.dx));
      expect(second.dy, closeTo(first.dy + 12, 0.1));
      expect(third.dx, closeTo(first.dx, 0.1));
      expect(third.dy, greaterThan(first.dy));
    }
  });

  testWidgets('700/900 use three columns; >=1100 uses four columns', (
    tester,
  ) async {
    for (final width in [700.0, 900.0]) {
      await _pumpAt(tester, width);
      final first = tester.getTopLeft(
        find.byKey(const ValueKey('format-png-webp')),
      );
      final second = tester.getTopLeft(
        find.byKey(const ValueKey('format-jpg-png')),
      );
      final third = tester.getTopLeft(
        find.byKey(const ValueKey('format-bmp-gif')),
      );
      final fourth = tester.getTopLeft(
        find.byKey(const ValueKey('format-tiff-jpg')),
      );
      expect(second.dx, greaterThan(first.dx));
      expect(third.dx, greaterThan(second.dx));
      expect(fourth.dx, closeTo(first.dx, 0.1));
      expect(fourth.dy, greaterThan(first.dy));
    }

    await _pumpAt(tester, 1100);
    final first = tester.getTopLeft(
      find.byKey(const ValueKey('format-png-webp')),
    );
    final second = tester.getTopLeft(
      find.byKey(const ValueKey('format-jpg-png')),
    );
    final third = tester.getTopLeft(
      find.byKey(const ValueKey('format-bmp-gif')),
    );
    final fourth = tester.getTopLeft(
      find.byKey(const ValueKey('format-tiff-jpg')),
    );
    expect(second.dx, greaterThan(first.dx));
    expect(third.dx, greaterThan(second.dx));
    expect(fourth.dx, greaterThan(third.dx));
    expect(second.dy, closeTo(first.dy + 12, 0.1));
    expect(fourth.dy, closeTo(third.dy + 12, 0.1));
  });

  testWidgets('card delays increase by row then column and are independent', (
    tester,
  ) async {
    await _pumpAt(tester, 1100);
    final fades = tester
        .widgetList<FormatFadeIn>(find.byType(FormatFadeIn))
        .toList();
    expect(fades.map((f) => f.delayMs).toList(), [0, 20, 40, 60]);
  });
}
