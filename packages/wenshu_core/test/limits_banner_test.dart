import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:wenshu_core/core/widgets/limits_banner.dart';
import 'package:wenshu_core/models/models.dart';

const _base = SystemLimits(
  globalMax: 1,
  memberMax: 3,
  roleLimit: 1,
  running: 0,
  queued: 0,
  redline: 200,
);

void main() {
  testWidgets('idle limits render no banner and no redline number', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: LimitsBanner(limits: _base)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('limits-banner-active')), findsNothing);
    expect(find.textContaining('排队'), findsNothing);
    expect(find.textContaining('200'), findsNothing);
  });

  testWidgets('active limits show compact counts without denominator', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: LimitsBanner(
            limits: SystemLimits(
              globalMax: 1,
              memberMax: 3,
              roleLimit: 1,
              running: 1,
              queued: 2,
              redline: 200,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('limits-banner-active')), findsOneWidget);
    expect(find.text('转换中 1 · 排队 2'), findsOneWidget);
    expect(find.textContaining('200'), findsNothing);
  });

  testWidgets('busy queue uses a qualitative hint, not the redline', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: LimitsBanner(
            limits: SystemLimits(
              globalMax: 1,
              memberMax: 3,
              roleLimit: 1,
              running: 0,
              queued: 170,
              redline: 200,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('排队 170'), findsOneWidget);
    expect(find.text('排队较多，可切换离线端'), findsOneWidget);
    expect(find.textContaining('200'), findsNothing);
  });

  testWidgets('banner disappears when limits become idle', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: LimitsBanner(
            limits: SystemLimits(
              globalMax: 1,
              memberMax: 3,
              roleLimit: 1,
              running: 1,
              queued: 0,
              redline: 200,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('limits-banner-active')), findsOneWidget);

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: LimitsBanner(limits: _base))),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('limits-banner-active')), findsNothing);
  });
}
