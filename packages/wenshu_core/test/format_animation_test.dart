import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:wenshu_core/core/widgets/format_grid.dart';
import 'package:wenshu_core/models/models.dart';

const _catalog = FormatCatalog(
  total: 1,
  formats: [
    FormatOption(
      sourceExt: 'png',
      targetExt: 'webp',
      engine: 'IMAGEMAGICK',
      category: 'image',
      available: true,
    ),
  ],
  grouped: {
    'image': [
      FormatOption(
        sourceExt: 'png',
        targetExt: 'webp',
        engine: 'IMAGEMAGICK',
        category: 'image',
        available: true,
      ),
    ],
  },
);

void main() {
  testWidgets('format card fades from <1 to 1', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: FormatGrid(catalog: _catalog)),
        ),
      ),
    );
    await tester.pump();

    final fade = find.byType(FormatFadeIn).first;
    final firstOpacity = tester.widget<Opacity>(
      find.descendant(of: fade, matching: find.byType(Opacity)).first,
    );
    expect(firstOpacity.opacity, lessThan(1));

    await tester.pumpAndSettle();
    final lastOpacity = tester.widget<Opacity>(
      find.descendant(of: fade, matching: find.byType(Opacity)).first,
    );
    expect(lastOpacity.opacity, 1);
  });
}
