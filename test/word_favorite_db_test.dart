import 'helpers/legacy_reading_schema.dart';
import 'package:flutter_english_reader/model/models/article_model.dart';
import 'dart:io';
import 'package:flutter_english_reader/model/models/word_favorite_model.dart';
import 'package:flutter_english_reader/services/db_manager.dart';
import 'package:flutter_english_reader/services/deepseek_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  test(
    'word favorites deduplicate, restore, merge and protect sync revisions',
    () async {
      final dir = await Directory.systemTemp.createTemp('word_favorite');
      addTearDown(() => dir.delete(recursive: true));
      final path = '${dir.path}/test.db';
      final old = await databaseFactoryFfi.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 4,
          onCreate: (db, _) async {
            await db.execute(legacyReadingRecordsSql);
            await db.execute(
              'CREATE TABLE articles (article_id TEXT PRIMARY KEY, category TEXT, level TEXT, title TEXT, content TEXT, source TEXT, total_words INTEGER CHECK(total_words >= 0), poster_landscape TEXT, poster_portrait TEXT, cached_at INTEGER, updated_at INTEGER)',
            );
            await db.execute('CREATE TABLE users (id TEXT PRIMARY KEY)');
            await db.insert('users', {'id': 'keep'});
          },
        ),
      );
      await old.close();
      final manager = DBManager.forTesting(
        factory: databaseFactoryFfi,
        path: path,
      );
      final article = ArticleModel(
        'article-1',
        'tech',
        'A1',
        'Title',
        'First paragraph.\n\nSecond paragraph.',
        null,
        4,
        'landscape',
        'portrait',
      );
      expect(article.paragraphs, hasLength(2));
      Future<void> addWordFavorite({
        required String ownerId,
        required WordTranslation word,
      }) => manager.addWordFavorite(
        ownerId: ownerId,
        word: word,
        article: article,
        paragraphIndex: 1,
      );
      WordTranslation word(String en) =>
          WordTranslation.fromJson({'en': en, 'n': '书籍', 'v': '预订'});
      await Future.wait(
        List.generate(
          20,
          (_) => addWordFavorite(ownerId: 'guest:1', word: word(' Book ')),
        ),
      );
      expect(await manager.getWordFavorites(ownerId: 'guest:1'), hasLength(1));
      final first = (await manager.getWordFavorite(
        'BOOK',
        ownerId: 'guest:1',
      ))!;
      expect(first.en, 'book');
      expect(first.articleId, article.id);
      expect(first.paragraphIndex, 1);
      expect(first.word['v'], '预订');
      await addWordFavorite(ownerId: 'guest:1', word: word('book'));
      expect(
        (await manager.getWordFavorite('book', ownerId: 'guest:1'))!.revision,
        first.revision,
      );
      await addWordFavorite(ownerId: 'user:1', word: word('book'));
      await manager.deleteWordFavorites(ownerId: 'guest:1', en: 'BOOK');
      expect(await manager.getWordFavorite('book', ownerId: 'guest:1'), isNull);
      final deleted = (await manager.getWordFavorite(
        'book',
        ownerId: 'guest:1',
        includeDeleted: true,
      ))!;
      expect(deleted.updatedAt.isAfter(first.updatedAt), isTrue);
      await manager.markWordFavoriteSynced(
        ownerId: 'guest:1',
        en: 'book',
        revision: first.revision,
      );
      expect(
        (await manager.getWordFavorite(
          'book',
          ownerId: 'guest:1',
          includeDeleted: true,
        ))!.syncStatus,
        WordFavoriteSyncStatus.pending,
      );
      await manager.mergeGuestWordFavorites(
        guestOwnerId: 'guest:1',
        userOwnerId: 'user:1',
      );
      expect(
        await manager.getWordFavorite('book', ownerId: 'user:1'),
        isNotNull,
      );
      await addWordFavorite(ownerId: 'guest:1', word: word('apple'));
      await manager.mergeGuestWordFavorites(
        guestOwnerId: 'guest:1',
        userOwnerId: 'user:1',
      );
      await manager.mergeGuestWordFavorites(
        guestOwnerId: 'guest:1',
        userOwnerId: 'user:1',
      );
      expect(
        await manager.getWordFavorites(
          ownerId: 'guest:1',
          includeDeleted: true,
        ),
        isEmpty,
      );
      expect(await manager.getWordFavorites(ownerId: 'user:1'), hasLength(2));
      await manager.deleteWordFavorites(ownerId: 'user:1', en: 'book');
      await addWordFavorite(ownerId: 'user:1', word: word('BOOK'));
      final restored = (await manager.getWordFavorite(
        'book',
        ownerId: 'user:1',
      ))!;
      expect(restored.revision, greaterThan(1));
      await manager.markWordFavoriteSynced(
        ownerId: 'user:1',
        en: 'book',
        revision: restored.revision,
      );
      expect(
        (await manager.getWordFavorite('book', ownerId: 'user:1'))!.syncStatus,
        WordFavoriteSyncStatus.synced,
      );
      final notebook = await manager.getWordNotebookItems(ownerId: 'user:1');
      expect(notebook, hasLength(2));
      expect(notebook.first.article!.title, article.title);
      expect(notebook.first.paragraph, 'Second paragraph.');
      expect(
        notebook.every((item) => item.favorite.ownerId == 'user:1'),
        isTrue,
      );
      expect(await manager.getWordNotebookItems(ownerId: 'guest:1'), isEmpty);
      final connection = await databaseFactoryFfi.openDatabase(path);
      expect(await connection.getVersion(), 7);
      final cached = (await connection.query(
        'articles',
        where: 'article_id = ?',
        whereArgs: [article.id],
      )).single;
      expect(cached['content'], article.content);
      expect(
        (await manager.getWordFavorite(
          'apple',
          ownerId: 'user:1',
        ))!.paragraphIndex,
        1,
      );
      await expectLater(
        connection.delete('articles'),
        throwsA(isA<DatabaseException>()),
      );
      final invalid = ArticleModel(
        'invalid',
        'tech',
        'A1',
        'Title',
        'Text',
        null,
        -1,
        '',
        '',
      );
      await expectLater(
        manager.addWordFavorite(
          ownerId: 'user:1',
          word: word('rollback'),
          article: invalid,
          paragraphIndex: 0,
        ),
        throwsA(isA<DatabaseException>()),
      );
      expect(
        await manager.getWordFavorite('rollback', ownerId: 'user:1'),
        isNull,
      );
      expect(
        await connection.query(
          'articles',
          where: 'article_id = ?',
          whereArgs: ['invalid'],
        ),
        isEmpty,
      );
      expect((await connection.query('users')).single['id'], 'keep');
      await connection.close();
    },
  );
}
