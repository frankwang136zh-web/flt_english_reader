import 'package:flutter_english_reader/model/riverpods/reading_progress_provider.dart';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_english_reader/model/models/article_model.dart';
import 'package:flutter_english_reader/model/models/home_list_article_display_model.dart';
import 'package:flutter_english_reader/model/riverpods/article_favorites_provider.dart';
import 'package:flutter_english_reader/model/riverpods/home_provider.dart';
import 'package:flutter_english_reader/services/db_manager.dart';
import 'package:flutter_english_reader/utils/common_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  test(
    'SQL favorites, homepage composition and owner changes share state',
    () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await CommonStorage.preInit();
      storage.setLoginUser(null);
      final dir = await Directory.systemTemp.createTemp(
        'article_favorite_flow',
      );
      addTearDown(() => dir.delete(recursive: true));
      final path = '${dir.path}/test.db';
      final db = DBManager.forTesting(factory: databaseFactoryFfi, path: path);
      final article = ArticleModel(
        'article1',
        'tech',
        'A1',
        'Title',
        'Full article content',
        'Source',
        3,
        'landscape',
        'portrait',
      );
      final container = ProviderContainer(
        overrides: [
          articleFavoritesDatabaseProvider.overrideWithValue(db),
          readingProgressDatabaseProvider.overrideWithValue(db),
          HomeProvider.config.overrideWith(
            (ref) => HomeStateNotifier(
              HomeState(false, [], [
                HomeCategoryArticleListModel(
                  category: 'all',
                  data: [HomeArticleDisplayItem(articleInfo: article)],
                ),
              ]),
            ),
          ),
        ],
      );
      var notifier = container.read(articleFavoritesProvider.notifier);
      await notifier.reload();
      expect(
        container
            .read(HomeProvider.displayCategoryList)
            .single
            .data
            .single
            .isFavorite,
        isFalse,
      );
      expect(await notifier.toggle(article), isTrue);
      expect(
        container.read(articleFavoritesProvider).requireValue.single.id,
        article.id,
      );
      expect(
        container
            .read(HomeProvider.displayCategoryList)
            .single
            .data
            .single
            .isFavorite,
        isTrue,
      );
      await Future.wait(
        List.generate(
          10,
          (_) =>
              db.addArticleFavorite(ownerId: 'guest:local', article: article),
        ),
      );
      final connection = await databaseFactoryFfi.openDatabase(path);
      expect(await connection.query('article_favorites'), hasLength(1));
      expect(
        (await connection.query('articles')).single['content'],
        article.content,
      );
      expect(
        (await db.getFavoriteArticles(
          ownerId: 'guest:local',
        )).single.posterPortait,
        'portrait',
      );
      expect(await notifier.toggle(article), isFalse);
      final deleted = (await connection.query('article_favorites')).single;
      expect(deleted['is_deleted'], 1);
      expect(deleted['revision'], 2);
      expect(deleted['sync_status'], 'pending');
      expect(
        container
            .read(HomeProvider.displayCategoryList)
            .single
            .data
            .single
            .isFavorite,
        isFalse,
      );
      expect(await db.getFavoriteArticles(ownerId: 'guest:local'), isEmpty);
      expect(await notifier.toggle(article), isTrue);
      await db.mergeGuestArticleFavorites(
        guestOwnerId: 'guest:local',
        userOwnerId: 'user:1',
      );
      await db.mergeGuestArticleFavorites(
        guestOwnerId: 'guest:local',
        userOwnerId: 'user:1',
      );
      expect(await db.getFavoriteArticles(ownerId: 'guest:local'), isEmpty);
      storage.setLoginUser(
        jsonEncode({
          'userId': 'user:1',
          'userName': 'Test',
          'email': 'test@example.com',
          'varified': false,
        }),
      );
      notifier = container.read(articleFavoritesProvider.notifier);
      await notifier.reload();
      expect(notifier.ownerId, 'user:1');
      expect(
        container
            .read(HomeProvider.displayCategoryList)
            .single
            .data
            .single
            .isFavorite,
        isTrue,
      );
      storage.setLoginUser(null);
      notifier = container.read(articleFavoritesProvider.notifier);
      await notifier.reload();
      expect(container.read(articleFavoritesProvider).requireValue, isEmpty);
      expect(await db.getFavoriteArticles(ownerId: 'user:1'), hasLength(1));
      final invalid = ArticleModel(
        'bad',
        'tech',
        'A1',
        'Bad',
        'Text',
        null,
        -1,
        '',
        '',
      );
      await expectLater(
        db.addArticleFavorite(ownerId: 'guest:local', article: invalid),
        throwsA(isA<DatabaseException>()),
      );
      expect(
        await connection.query(
          'articles',
          where: 'article_id = ?',
          whereArgs: ['bad'],
        ),
        isEmpty,
      );
      container.dispose();
      await connection.close();
    },
  );
}
