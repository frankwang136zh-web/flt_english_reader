import 'package:flutter_english_reader/ui/widgets/common/common_circle_button.dart';
import 'package:flutter_english_reader/model/riverpods/reading_progress_provider.dart';
import 'package:flutter_english_reader/model/models/article_reading_record_model.dart';
import 'package:flutter_english_reader/services/common_navigator_service.dart';
import 'package:flutter_english_reader/model/riverpods/article_favorites_provider.dart';
import 'dart:ui' as ui;
import 'package:flutter_english_reader/ui/pages/today/article_detail_page.dart';
import 'package:flutter_english_reader/ui/widgets/article/article_detail_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_english_reader/model/models/article_model.dart';
import 'package:flutter_english_reader/model/models/word_favorite_model.dart';
import 'package:flutter_english_reader/model/models/word_notebook_item_model.dart';
import 'package:flutter_english_reader/services/db_manager.dart';
import 'package:flutter_english_reader/services/deepseek_service.dart';
import 'package:flutter_english_reader/ui/pages/mine/new_words_notebook_page.dart';
import 'package:flutter_english_reader/utils/common_storage.dart';
import 'package:flutter_english_reader/utils/common_text_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_swipe_action_cell/flutter_swipe_action_cell.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _NotebookDatabase extends DBManager {
  _NotebookDatabase()
    : super.forTesting(factory: databaseFactoryFfi, path: ':memory:');
  bool deleted = false;
  final readingRecords = <ArticleReadingRecordModel>[];
  @override
  Future<void> cacheArticle(ArticleModel article) async {}

  @override
  Future<ArticleReadingRecordModel?> getReadingRecord(
    String articleId, {
    required String ownerId,
    bool includeDeleted = false,
  }) async => null;
  @override
  Future<void> insertReadingRecord(ArticleReadingRecordModel record) async {
    readingRecords.add(record);
  }

  @override
  Future<List<ArticleModel>> getFavoriteArticles({
    required String ownerId,
  }) async => [];

  @override
  Future<List<WordNotebookItemModel>> getWordNotebookItems({
    required String ownerId,
  }) async {
    expect(ownerId, 'guest:local');
    return [
      WordNotebookItemModel(
        favorite: WordFavoriteModel(
          ownerId: ownerId,
          word: WordTranslation.fromJson({'en': 'book', 'n': '书籍', 'v': '预订'}),
          articleId: 'article',
          paragraphIndex: 5,
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
        article: ArticleModel(
          'article',
          'tech',
          'A1',
          'Source title',
          List.generate(
            10,
            (index) => index == 5
                ? 'A book on the table.'
                : 'Paragraph $index. ${List.filled(20, 'Reading words.').join(' ')}',
          ).join('\n\n'),
          null,
          5,
          'https://example.com/poster.png',
          '',
        ),
      ),
    ];
  }

  @override
  Future<void> deleteWordFavorites({
    required String ownerId,
    String? en,
  }) async {
    expect(ownerId, 'guest:local');
    expect(en, 'book');
    deleted = true;
  }
}

void main() {
  testWidgets('shows word and source, swipes to unfavorite', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await CommonStorage.preInit();
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter_tts'),
      (_) async => 1,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('flutter_tts'),
        null,
      ),
    );
    final image = await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawColor(const Color(0xffeeeeee), ui.BlendMode.src);
      final picture = recorder.endRecording();
      final image = await picture.toImage(2, 2);
      picture.dispose();
      return image;
    });
    PaintingBinding.instance.imageCache.putIfAbsent(
      const NetworkImage('https://example.com/poster.png'),
      () =>
          OneFrameImageStreamCompleter(Future.value(ImageInfo(image: image!))),
    );
    final database = _NotebookDatabase();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          articleFavoritesDatabaseProvider.overrideWithValue(database),
          readingProgressDatabaseProvider.overrideWithValue(database),
        ],
        child: MaterialApp(
          navigatorKey: CommonNavigatorService.instance.navigatorKey,
          navigatorObservers: [CommonNavigatorService.instance.observer],
          theme: ThemeData(
            extensions: const [
              CommonTextTheme(
                xsmall: TextStyle(fontSize: 10),
                small: TextStyle(fontSize: 12),
                medium: TextStyle(fontSize: 14),
                large: TextStyle(fontSize: 16),
                xlarge: TextStyle(fontSize: 18),
                xxlarge: TextStyle(fontSize: 22),
                headline: TextStyle(fontSize: 32),
              ),
            ],
          ),
          home: Scaffold(body: NewWordsNotebookPage(database: database)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Book'), findsOneWidget);
    expect(find.text('书籍'), findsOneWidget);
    expect(find.text('Source title'), findsNothing);
    expect(find.text('首次收藏自：'), findsNothing);
    await tester.tap(find.text('Book'));
    await tester.pumpAndSettle();
    expect(find.text('Source title'), findsOneWidget);
    expect(find.text('A book on the table.'), findsOneWidget);
    await tester.tap(find.text('Source title'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    final detail = tester.widget<ArticleDetailPage>(
      find.byType(ArticleDetailPage),
    );
    expect(detail.source, ArticleDetailSource.newWordsNotebook);
    expect(detail.initialParagraphIndex, 5);
    final view = find.byType(ArticleDetailView);
    final scrollView = tester.widget<CustomScrollView>(
      find.descendant(of: view, matching: find.byType(CustomScrollView)),
    );
    expect(scrollView.controller!.offset, greaterThan(0));
    expect(database.readingRecords, isNotEmpty);
    expect(database.readingRecords.last.articleId, 'article');
    expect(database.readingRecords.last.paragraphIndex, 5);
    expect(
      tester.widget<ArticleDetailView>(view).recordModel?.paragraphIndex,
      5,
    );
    final position = scrollView.controller!.position;
    expect(
      database.readingRecords.last.progress,
      closeTo(position.pixels / position.maxScrollExtent, 0.001),
    );
    expect(
      tester.getTopLeft(find.text('A book on the table.')).dy,
      closeTo(70, 2),
    );
    expect(
      find.ancestor(
        of: find.byIcon(Icons.chevron_right_rounded),
        matching: find.byType(CommonCircleButton),
      ),
      findsNothing,
    );
    Navigator.of(tester.element(view)).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Book'));
    await tester.pumpAndSettle();
    expect(find.text('Source title'), findsNothing);
    expect(find.text('A book on the table.'), findsNothing);
    await tester.drag(find.byType(SwipeActionCell), const Offset(-200, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消收藏'));
    await tester.pumpAndSettle();
    expect(database.deleted, isTrue);
    expect(find.text('Book'), findsNothing);
    expect(find.text('还没有收藏单词，阅读时选词即可加入生词本'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });
}
