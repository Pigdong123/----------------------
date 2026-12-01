import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:wenshu_core/core/state/home_controller.dart';
import 'package:wenshu_core/core/widgets/home_app_bar.dart';

void main() {
  setUp(() {
    HomeController.tabIndex.value = 0;
  });

  testWidgets('HomeEntryButton pops pushed route back to first', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            appBar: AppBar(
              leading: const HomeEntryButton(compact: true),
              title: const Text('Home'),
            ),
            body: Center(
              child: FilledButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const Scaffold(
                        appBar: HomeAppBar(title: 'Pushed'),
                        body: Text('pushed-body'),
                      ),
                    ),
                  );
                },
                child: const Text('push'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('push'));
    await tester.pumpAndSettle();
    expect(find.text('pushed-body'), findsOneWidget);
    expect(find.byType(HomeEntryButton), findsOneWidget);

    await tester.tap(find.byType(HomeEntryButton));
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('pushed-body'), findsNothing);
  });

  testWidgets('HomeEntryButton on home is a no-op', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          appBar: HomeAppBar(title: 'Home', showBack: false),
          body: Text('home-body'),
        ),
      ),
    );

    await tester.tap(find.byType(HomeEntryButton));
    await tester.pumpAndSettle();
    expect(find.text('home-body'), findsOneWidget);
    expect(HomeController.tabIndex.value, 0);
  });

  testWidgets('HomeEntryButton on another tab resets index to zero', (tester) async {
    HomeController.tabIndex.value = 2;
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          appBar: HomeAppBar(title: 'Other tab', showBack: false),
          body: Text('tab-body'),
        ),
      ),
    );

    await tester.tap(find.byType(HomeEntryButton));
    await tester.pumpAndSettle();
    expect(HomeController.tabIndex.value, 0);
    expect(find.text('tab-body'), findsOneWidget);
  });

  testWidgets('compact home entry has Semantics and no visual Tooltip', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: AppBar(leading: const HomeEntryButton(compact: true)),
        ),
      ),
    );

    expect(find.byType(Tooltip), findsNothing);
    expect(find.bySemanticsLabel('返回首页'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('home entry underlines on hover', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: HomeEntryButton()),
        ),
      ),
    );

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    await tester.pump();
    await gesture.moveTo(tester.getCenter(find.byType(HomeEntryButton)));
    await tester.pump();

    final text = tester.widget<Text>(find.text('文枢'));
    expect(text.style?.decoration, TextDecoration.underline);

    await gesture.moveTo(const Offset(400, 400));
    await tester.pump();
    final idleText = tester.widget<Text>(find.text('文枢'));
    expect(idleText.style?.decoration, isNull);
  });

  testWidgets('BackButton still pops the pushed page', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const Scaffold(
                        appBar: HomeAppBar(title: 'Pushed'),
                        body: Text('pushed-body'),
                      ),
                    ),
                  );
                },
                child: const Text('push'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('push'));
    await tester.pumpAndSettle();
    expect(find.text('pushed-body'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('pushed-body'), findsNothing);
    expect(find.text('push'), findsOneWidget);
  });
}
