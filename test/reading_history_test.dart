import 'package:flutter_english_reader/ui/widgets/common/article_favorite_button.dart';
import 'dart:ui' as ui;
import 'package:flutter_english_reader/ui/pages/today/article_detail_page.dart';
import 'package:flutter_english_reader/ui/widgets/article/article_record_list_item.dart';
import 'package:flutter/material.dart';
import 'package:flutter_english_reader/model/models/article_model.dart';
import 'package:flutter_english_reader/model/models/article_reading_record_model.dart';
import 'package:flutter_english_reader/model/riverpods/article_favorites_provider.dart';
import 'package:flutter_english_reader/model/riverpods/reading_history_provider.dart';
import 'package:flutter_english_reader/model/riverpods/reading_progress_provider.dart';
import 'package:flutter_english_reader/services/db_manager.dart';
import 'package:flutter_english_reader/services/common_navigator_service.dart';
import 'package:flutter_english_reader/ui/pages/mine/mine_page.dart';
import 'package:flutter_english_reader/ui/pages/mine/reading_history_page.dart';
import 'package:flutter_english_reader/ui/widgets/common/circle_progress_view.dart';
import 'package:flutter_english_reader/utils/common_storage.dart';
import 'package:flutter_english_reader/utils/common_text_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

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
  sqfliteFfiInit();
  test(
    'history joins cache, sorts by last read, isolates owners and excludes deleted rows',
    () async {
      final db = DBManager.forTesting(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      );
      final now = DateTime.now().toUtc();
      for (final id in ['older', 'newer', 'deleted', 'other']) {
        await db.cacheArticle(
          ArticleModel(id, 'tech', 'A1', id, 'Text', null, 1, '', ''),
        );
        await db.insertReadingRecord(
          ArticleReadingRecordModel(
            ownerId: id == 'other' ? 'user' : 'guest',
            articleId: id,
            progress: 0.25,
            hasFinished: id == 'newer',
            lastReadAt: id == 'older'
                ? now.subtract(const Duration(days: 1))
                : now,
            updatedAt: now,
          ),
        );
      }
      await db.deleteReadingRecord('deleted', ownerId: 'guest');
      final container = ProviderContainer(
        overrides: [
          currentOwnerProvider.overrideWithValue('guest'),
          readingProgressDatabaseProvider.overrideWithValue(db),
        ],
      );
      addTearDown(container.dispose);
      await container.read(readingRecordsProvider.notifier).reload();
      await container.read(readingHistoryArticlesProvider.future);
      final items = container.read(readingHistoryProvider).requireValue;
      expect(items.map((item) => item.articleInfo.id), ['newer', 'older']);
      expect(items.first.recordModel!.hasFinished, isTrue);
      expect(items.last.recordModel!.progress, 0.25);
      await db.insertReadingRecord(
        ArticleReadingRecordModel(
          ownerId: 'legacy',
          articleId: 'a1_tech_01',
          progress: 0.5,
          lastReadAt: now,
          updatedAt: now,
        ),
      );
      final legacy = ProviderContainer(
        overrides: [
          currentOwnerProvider.overrideWithValue('legacy'),
          readingProgressDatabaseProvider.overrideWithValue(db),
        ],
      );
      addTearDown(legacy.dispose);
      await legacy.read(readingRecordsProvider.notifier).reload();
      await legacy.read(readingHistoryArticlesProvider.future);
      final restored = legacy.read(readingHistoryProvider).requireValue;
      expect(restored.single.articleInfo.id, 'a1_tech_01');
      expect(restored.single.recordModel!.progress, 0.5);
      expect(
        (await db.getReadingHistoryArticles(ownerId: 'legacy')).single.id,
        'a1_tech_01',
      );
    },
  );

  testWidgets(
    'Mine opens history using common navigator and displays reading status',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await CommonStorage.preInit();
      final now = DateTime.now().toUtc();
      final db = _HistoryDatabase(now);
      final image = await tester.runAsync(() async {
        final recorder = ui.PictureRecorder();
        ui.Canvas(
          recorder,
        ).drawColor(const Color(0xffeeeeee), ui.BlendMode.src);
        final picture = recorder.endRecording();
        final image = await picture.toImage(2, 2);
        picture.dispose();
        return image;
      });
      PaintingBinding.instance.imageCache.putIfAbsent(
        const NetworkImage('https://example.com/history.png'),
        () => OneFrameImageStreamCompleter(
          Future.value(ImageInfo(image: image!)),
        ),
      );
      final navigator = CommonNavigatorService.instance;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentOwnerProvider.overrideWithValue('guest'),
            readingProgressDatabaseProvider.overrideWithValue(db),
            articleFavoritesDatabaseProvider.overrideWithValue(db),
          ],
          child: MaterialApp(
            navigatorKey: navigator.navigatorKey,
            navigatorObservers: [navigator.observer],
            theme: ThemeData(extensions: const [_textTheme]),
            home: const MinePage(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('阅读记录'));
      await tester.pumpAndSettle();
      expect(find.byType(ReadingHistoryPage), findsOneWidget);
      expect(navigator.currentRoute?.settings.name, 'ReadingHistoryPage');
      expect(find.text('已阅读 25%'), findsOneWidget);
      expect(find.text('已读完'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
      final ring = tester.widget<CircleProgressView>(
        find.byType(CircleProgressView),
      );
      expect(ring.radius, 12.5);
      expect(ring.controller.progress, 0.25);
      expect(find.text('Hidden article content'), findsNothing);
      expect(find.byType(ArticleFavoriteButton), findsNothing);
      final firstCard = find.byWidgetPredicate(
        (widget) =>
            widget is ArticleRecordListItem &&
            widget.item.articleInfo.id == 'first',
      );
      final originalElement = tester.element(firstCard);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ReadingHistoryPage)),
      );
      final queries = db.historyQueries;
      await tester.tap(find.text('first'));
      await tester.pumpAndSettle();
      final detail = tester.widget<ArticleDetailPage>(
        find.byType(ArticleDetailPage),
      );
      expect(detail.articleList.single.articleInfo.id, 'first');
      expect(detail.canSwitchArticles, isFalse);
      expect(
        tester.widget<PageView>(find.byType(PageView)).physics,
        isA<NeverScrollableScrollPhysics>(),
      );
      expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
      container
          .read(readingRecordsProvider.notifier)
          .didSave(
            ArticleReadingRecordModel(
              ownerId: 'guest',
              articleId: 'first',
              progress: 0.5,
              lastReadAt: now.add(const Duration(seconds: 1)),
              updatedAt: now.add(const Duration(seconds: 1)),
            ),
          );
      expect(container.read(readingHistoryProvider).isLoading, isFalse);
      expect(db.historyQueries, queries);
      navigator.pop();
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await tester.pumpAndSettle();
      expect(tester.element(firstCard), same(originalElement));
      expect(db.historyQueries, queries);

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );
}

class _HistoryDatabase extends DBManager {
  _HistoryDatabase(this.now)
    : super.forTesting(factory: databaseFactoryFfi, path: ':memory:');
  final DateTime now;
  int historyQueries = 0;
  @override
  Future<List<ArticleModel>> getFavoriteArticles({
    required String ownerId,
  }) async => [];

  @override
  Future<ArticleReadingRecordModel?> getReadingRecord(
    String articleId, {
    required String ownerId,
    bool includeDeleted = false,
  }) async => null;
  @override
  Future<void> cacheArticle(ArticleModel article) async {}
  @override
  Future<void> insertReadingRecord(ArticleReadingRecordModel record) async {}

  @override
  Future<List<ArticleReadingRecordModel>> getAllReadingRecords({
    required String ownerId,
    bool includeDeleted = false,
  }) async => [
    for (final id in ['first', 'second'])
      ArticleReadingRecordModel(
        ownerId: ownerId,
        articleId: id,
        progress: 0.25,
        hasFinished: id == 'second',
        lastReadAt: now,
        updatedAt: now,
      ),
  ];
  @override
  Future<List<ArticleModel>> getReadingHistoryArticles({
    required String ownerId,
  }) async {
    historyQueries++;
    return [
      for (final id in ['first', 'second'])
        ArticleModel(
          id,
          'tech',
          'A1',
          id,
          'Hidden article content',
          null,
          50,
          'https://example.com/history.png',
          'https://example.com/history.png',
        ),
    ];
  }
}
