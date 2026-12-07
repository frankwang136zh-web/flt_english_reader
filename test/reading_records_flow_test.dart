import 'package:flutter_english_reader/model/models/article_model.dart';
import 'package:flutter_english_reader/model/models/article_reading_record_model.dart';
import 'package:flutter_english_reader/model/models/home_list_article_display_model.dart';
import 'package:flutter_english_reader/model/riverpods/article_favorites_provider.dart';
import 'package:flutter_english_reader/model/riverpods/home_provider.dart';
import 'package:flutter_english_reader/model/riverpods/reading_progress_provider.dart';
import 'package:flutter_english_reader/services/db_manager.dart';
import 'package:flutter_english_reader/utils/article_reading_progress_reporter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  test(
    'list receives SQL record and successful saves update all categories',
    () async {
      final db = DBManager.forTesting(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      );
      final now = DateTime.now().toUtc();
      final record = ArticleReadingRecordModel(
        ownerId: 'guest',
        articleId: 'article',
        paragraphIndex: 3,
        progress: 0.6,
        hasFinished: true,
        lastReadAt: now,
        updatedAt: now,
      );
      await db.insertReadingRecord(record);
      final article = ArticleModel(
        'article',
        'tech',
        'A1',
        'Title',
        'Text',
        null,
        1,
        '',
        '',
      );
      final container = ProviderContainer(
        overrides: [
          currentOwnerProvider.overrideWithValue('guest'),
          readingProgressDatabaseProvider.overrideWithValue(db),
          articleFavoritesDatabaseProvider.overrideWithValue(db),
          HomeProvider.config.overrideWith(
            (ref) => HomeStateNotifier(
              HomeState(false, [], [
                for (final category in ['all', 'tech'])
                  HomeCategoryArticleListModel(
                    category: category,
                    data: [HomeArticleDisplayItem(articleInfo: article)],
                  ),
              ]),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      final records = container.read(readingRecordsProvider.notifier);
      await records.reload();
      expect(
        container
            .read(HomeProvider.displayCategoryList)
            .every(
              (category) =>
                  category.data.single.recordModel?.paragraphIndex == 3,
            ),
        isTrue,
      );
      final reporter = ArticleReadingProgressReporter(
        articleId: article.id,
        article: article,
        ownerId: 'guest',
        database: db,
        initialRecord: container
            .read(HomeProvider.displayCategoryList)
            .first
            .data
            .single
            .recordModel,
        onSaved: records.didSave,
      );
      reporter.markUserScrolled();
      reporter.updatePosition(progress: 0.2, paragraphIndex: 1);
      await reporter.save();
      for (final category in container.read(HomeProvider.displayCategoryList)) {
        expect(category.data.single.recordModel?.progress, 0.2);
        expect(category.data.single.recordModel?.paragraphIndex, 1);
        expect(category.data.single.recordModel?.hasFinished, isTrue);
      }
      records.didSave(
        ArticleReadingRecordModel(
          ownerId: 'another',
          articleId: 'article',
          progress: 1,
          lastReadAt: now,
          updatedAt: now.add(const Duration(days: 1)),
        ),
      );
      records.didSave(
        record,
      ); // Older data must not overwrite the saved position.
      expect(
        container
            .read(readingRecordsProvider)
            .requireValue['article']!
            .progress,
        0.2,
      );
      expect(
        (await db.getReadingRecord('article', ownerId: 'guest'))!.progress,
        0.2,
      );
      expect(
        (await db.getReadingHistoryArticles(ownerId: 'guest')).single.id,
        article.id,
      );
      await reporter.dispose();
    },
  );
}
