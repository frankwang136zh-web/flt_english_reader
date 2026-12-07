import 'package:flutter/material.dart';
import 'package:flutter_english_reader/ui/widgets/article/article_transition.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('card expansion does not move underlying iOS route', (
    tester,
  ) async {
    const marker = ValueKey('underlying-marker');
    late ArticleExpandRoute<void> route;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.iOS),
        home: Builder(
          builder: (context) => Scaffold(
            body: Stack(
              children: [
                const Positioned(
                  left: 100,
                  top: 100,
                  child: SizedBox(key: marker, width: 20, height: 20),
                ),
                TextButton(
                  onPressed: () {
                    route = ArticleExpandRoute<void>(
                      sourceRect: const Rect.fromLTWH(20, 50, 250, 150),
                      page: const Scaffold(body: Text('Detail')),
                    );
                    Navigator.of(context).push(route);
                  },
                  child: const Text('Open'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final original = tester.getTopLeft(find.byKey(marker));
    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      tester.getTopLeft(find.byKey(marker, skipOffstage: false)),
      original,
    );
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(const Offset(2, 250));
    await gesture.moveBy(const Offset(150, 0));
    await tester.pump(const Duration(milliseconds: 200));
    expect(route.popGestureInProgress, isTrue);
    expect(
      tester.getTopLeft(find.byKey(marker, skipOffstage: false)),
      original,
    );
    await tester.pump(const Duration(milliseconds: 300));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('Detail'), findsOneWidget);
  });

  for (final cardReturn in [true, false]) {
    testWidgets('interactive back can cancel and complete (card=$cardReturn)', (
      tester,
    ) async {
      late ArticleExpandRoute<void> route;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () {
                  route = ArticleExpandRoute<void>(
                    sourceRect: const Rect.fromLTWH(20, 50, 240, 180),
                    page: const Scaffold(body: Center(child: Text('Detail'))),
                  );
                  Navigator.of(context).push(route);
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      route.setCardReturnEnabled(cardReturn);
      await tester.pump();
      final width =
          tester.view.physicalSize.width / tester.view.devicePixelRatio;
      var gesture = await tester.startGesture(const Offset(2, 250));
      await gesture.moveBy(Offset(width * 0.15, 0));
      await tester.pump(const Duration(milliseconds: 250));
      expect(route.popGestureInProgress, isTrue);
      expect(route.animation!.value, lessThan(1));
      await tester.pump(const Duration(milliseconds: 300));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.text('Detail'), findsOneWidget);
      expect(route.animation!.value, 1);
      gesture = await tester.startGesture(const Offset(2, 250));
      await gesture.moveBy(Offset(width * 0.75, 0));
      await tester.pump(const Duration(milliseconds: 300));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.text('Detail'), findsNothing);
      expect(find.text('Open'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('hero expansion fades detail content in and returns cleanly', (
    tester,
  ) async {
    final scope = Object();
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: Column(
                children: [
                  ArticleHero(
                    scope: scope,
                    index: 0,
                    part: 'title',
                    child: const Text('Article'),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        ArticleExpandRoute<void>(
                          sourceRect: const Rect.fromLTWH(20, 30, 250, 150),
                          page: Scaffold(
                            body: Column(
                              children: [
                                ArticleHero(
                                  scope: scope,
                                  index: 0,
                                  part: 'title',
                                  child: const Text('Article'),
                                ),
                                const ArticleContentFade(child: Text('Body')),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                    child: const Text('Open'),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final fade = find.descendant(
      of: find.byType(ArticleContentFade),
      matching: find.byType(Opacity),
    );
    expect(tester.widget<Opacity>(fade).opacity, 0);
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(tester.widget<Opacity>(fade).opacity, 1);
    expect(find.text('Body'), findsOneWidget);
    Navigator.of(tester.element(find.text('Body'))).pop();
    await tester.pumpAndSettle();
    expect(find.text('Open'), findsOneWidget);
    expect(find.text('Body'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
