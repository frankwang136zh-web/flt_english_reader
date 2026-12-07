import 'package:flutter_english_reader/model/models/home_list_article_display_model.dart';
import 'package:flutter_english_reader/model/riverpods/article_favorites_provider.dart';
import 'package:flutter_english_reader/ui/widgets/home/article_item_view.dart';
import 'package:flutter_english_reader/ui/widgets/home/common_home_list_view.dart';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_english_reader/model/models/article_model.dart';
import 'package:flutter_english_reader/model/models/article_reading_record_model.dart';
import 'package:flutter_english_reader/model/riverpods/reading_progress_provider.dart';
import 'package:flutter_english_reader/services/db_manager.dart';
import 'package:flutter_english_reader/ui/widgets/article/article_detail_view.dart';
import 'package:flutter_english_reader/ui/widgets/article/article_transition.dart';
import 'package:flutter_english_reader/utils/common_storage.dart';
import 'package:flutter_english_reader/utils/common_text_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _ReadingDatabase extends DBManager {
  _ReadingDatabase()
    : super.forTesting(factory: databaseFactoryFfi, path: ':memory:');
  final records = <ArticleReadingRecordModel>[];
  @override
  Future<List<ArticleModel>> getFavoriteArticles({
    required String ownerId,
  }) async => [];
  @override
  Future<void> cacheArticle(ArticleModel article) async {}
  @override
  Future<ArticleReadingRecordModel?> getReadingRecord(
    String articleId, {
    required String ownerId,
    bool includeDeleted = false,
  }) async => null;
  @override
  Future<List<ArticleReadingRecordModel>> getAllReadingRecords({
    required String ownerId,
    bool includeDeleted = false,
  }) async => [];
  @override
  Future<void> insertReadingRecord(ArticleReadingRecordModel record) async {
    records.add(record);
  }
}

const _textTheme = CommonTextTheme(
  xsmall: TextStyle(fontSize: 10),
  small: TextStyle(fontSize: 12),
  medium: TextStyle(fontSize: 14),
  large: TextStyle(fontSize: 16),
  xlarge: TextStyle(fontSize: 18),
  xxlarge: TextStyle(fontSize: 22),
  headline: TextStyle(fontSize: 32),
);

void main() {
  for (final withHero in [true, false]) {
    testWidgets(
      'gesture returns Hero to top before flight; cancellation restores reading (hero=$withHero)',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        await CommonStorage.preInit();
        final image = await tester.runAsync(() async {
          final recorder = ui.PictureRecorder();
          ui.Canvas(recorder).drawColor(Colors.blue, ui.BlendMode.src);
          final picture = recorder.endRecording();
          final image = await picture.toImage(2, 2);
          picture.dispose();
          return image;
        });
        const imageUrl = 'https://example.com/gesture.png';
        PaintingBinding.instance.imageCache.putIfAbsent(
          const NetworkImage(imageUrl),
          () => OneFrameImageStreamCompleter(
            Future.value(ImageInfo(image: image!)),
          ),
        );
        final database = _ReadingDatabase();
        final scope = withHero ? Object() : null;
        final article = ArticleModel(
          'gesture-article',
          'tech',
          'A1',
          'Gesture Article',
          List.generate(
            30,
            (index) =>
                'Paragraph $index. ${List.filled(12, 'Read this article.').join(' ')}',
          ).join('\n\n'),
          null,
          400,
          imageUrl,
          imageUrl,
        );
        late ArticleExpandRoute<void> route;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              readingProgressDatabaseProvider.overrideWithValue(database),
            ],
            child: MaterialApp(
              theme: ThemeData(
                platform: TargetPlatform.iOS,
                extensions: const [_textTheme],
              ),
              home: Builder(
                builder: (context) => Scaffold(
                  body: Column(
                    children: [
                      ArticleHero(
                        scope: scope,
                        index: 0,
                        part: 'title',
                        child: const Text('Gesture Article'),
                      ),
                      TextButton(
                        onPressed: () {
                          route = ArticleExpandRoute<void>(
                            sourceRect: const Rect.fromLTWH(20, 30, 250, 150),
                            page: Scaffold(
                              body: ArticleDetailView(
                                articleModel: article,
                                heroScope: scope,
                              ),
                            ),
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
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        final view = find.byType(ArticleDetailView);
        final scroll = tester
            .widget<CustomScrollView>(
              find.descendant(
                of: view,
                matching: find.byType(CustomScrollView),
              ),
            )
            .controller!;
        await tester.drag(
          find.descendant(of: view, matching: find.byType(CustomScrollView)),
          const Offset(0, -1600),
        );
        await tester.pumpAndSettle();
        final offset = scroll.offset;
        expect(offset, greaterThan(1000));
        final hero = find
            .descendant(
              of: view,
              matching: find.byType(Hero),
              skipOffstage: false,
            )
            .first;
        final width =
            tester.view.physicalSize.width / tester.view.devicePixelRatio;
        var gesture = await tester.startGesture(const Offset(2, 250));
        await gesture.moveBy(Offset(width * 0.15, 0));
        if (withHero) {
          // 回顶过程中保持详情完整显示，不提前测量屏幕外的 Hero。
          expect(route.popGestureInProgress, isFalse);
          expect(scroll.offset, offset);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 120));
          expect(scroll.offset, greaterThan(0));
          expect(scroll.offset, lessThan(offset));
          expect(route.animation!.value, 1);
          await tester.pump(const Duration(milliseconds: 160));
          await tester.pump();
          expect(tester.getTopLeft(hero).dy, greaterThanOrEqualTo(0));
        }
        expect(route.popGestureInProgress, isTrue);
        expect(scroll.offset, withHero ? 0 : offset);
        await tester.pump(const Duration(milliseconds: 300));
        await gesture.up();
        await tester.pumpAndSettle();
        expect(route.isCurrent, isTrue);
        expect(scroll.offset, closeTo(offset, 0.001));
        expect(database.records.last.progress, greaterThan(0));
        // 完成第二次手势，确认临时回顶不会把阅读记录重写成0。
        gesture = await tester.startGesture(const Offset(2, 250));
        await gesture.moveBy(const Offset(30, 0));
        await gesture.moveBy(Offset(width * 0.75, 0));
        // 松手时回顶尚未完成，也应等待回顶再完成同一次退场。
        await gesture.up();
        if (withHero) expect(route.isCurrent, isTrue);
        await tester.pumpAndSettle();
        expect(find.byType(ArticleDetailView), findsNothing);
        expect(database.records.last.progress, greaterThan(0));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets(
    'list metadata follows late back progress and stays bound until route completes',
    (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      await CommonStorage.preInit();
      final image = await tester.runAsync(() async {
        final recorder = ui.PictureRecorder();
        ui.Canvas(recorder).drawColor(Colors.blue, ui.BlendMode.src);
        final picture = recorder.endRecording();
        final image = await picture.toImage(2, 2);
        picture.dispose();
        return image;
      });
      const imageUrl = 'https://example.com/fade.png';
      PaintingBinding.instance.imageCache.putIfAbsent(
        const NetworkImage(imageUrl),
        () => OneFrameImageStreamCompleter(
          Future.value(ImageInfo(image: image!)),
        ),
      );
      final article = ArticleModel(
        'fade-article',
        'tech',
        'A1',
        'Fade Article',
        List.filled(20, 'Read an interesting article.').join(' '),
        null,
        80,
        imageUrl,
        imageUrl,
      );
      final database = _ReadingDatabase();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            readingProgressDatabaseProvider.overrideWithValue(database),
            articleFavoritesDatabaseProvider.overrideWithValue(database),
          ],
          child: MaterialApp(
            theme: ThemeData(
              platform: TargetPlatform.iOS,
              extensions: const [_textTheme],
            ),
            home: Scaffold(
              body: CommonHomeListView(
                category: 'all',
                listData: [HomeArticleDisplayItem(articleInfo: article)],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final metadataRect = tester.getRect(find.byType(ArticleCardMetadata));
      await tester.tap(find.text('Fade Article'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      final overlay = find.byKey(
        const ValueKey('article-card-content-overlay'),
      );
      final visibleMetadata = find.descendant(
        of: overlay,
        matching: find.byType(ArticleCardMetadata),
      );
      expect(tester.getRect(visibleMetadata), metadataRect);
      expect(
        find.ancestor(of: visibleMetadata, matching: find.byType(Hero)),
        findsNothing,
      );
      await tester.pumpAndSettle();
      final route =
          ModalRoute.of(tester.element(find.byType(ArticleDetailView)))!
              as ArticleExpandRoute;
      // 验证详情背景上方实际绘制的层，而不仅是被遮挡的列表卡片。
      final fade = find.descendant(
        of: overlay,
        matching: find.byType(ArticleCardContentFade),
      );
      double opacity() => tester
          .widget<Opacity>(
            find
                .descendant(
                  of: fade,
                  matching: find.byType(Opacity, skipOffstage: false),
                  skipOffstage: false,
                )
                .first,
          )
          .opacity;
      expect(opacity(), 0);
      var gesture = await tester.startGesture(const Offset(2, 250));
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      await tester.pump();
      await gesture.moveBy(const Offset(140, 0));
      await tester.pump();
      expect(route.animation!.value, greaterThan(0.5));
      expect(opacity(), 0);
      await gesture.moveBy(const Offset(160, 0));
      await tester.pump();
      final halfway = opacity();
      expect(tester.getRect(visibleMetadata), metadataRect);
      expect(halfway, greaterThan(0));
      expect(halfway, lessThan(1));
      // 停住手指，透明度也停住，而不是自行跑完一个固定时长动画。
      await tester.pump(const Duration(milliseconds: 200));
      expect(opacity(), halfway);
      await gesture.moveBy(const Offset(-40, 0));
      await tester.pump();
      expect(opacity(), lessThan(halfway));
      await gesture.moveBy(const Offset(-160, 0));
      await tester.pump(const Duration(milliseconds: 300));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(route.isCurrent, isTrue);
      expect(opacity(), 0);
      gesture = await tester.startGesture(const Offset(2, 250));
      await gesture.moveBy(const Offset(30, 0));
      await gesture.moveBy(const Offset(300, 0));
      await gesture.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(route.isCurrent, isFalse);
      expect(
        tester
            .widget<ArticleItemView>(
              find.byType(ArticleItemView, skipOffstage: false),
            )
            .transitionAnimation,
        isNotNull,
      );
      await tester.pumpAndSettle();
      expect(find.byType(ArticleDetailView), findsNothing);
      expect(
        tester
            .widget<ArticleItemView>(find.byType(ArticleItemView))
            .transitionAnimation,
        isNull,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
