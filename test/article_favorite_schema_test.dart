import 'helpers/legacy_reading_schema.dart';
import 'dart:io';
import 'package:flutter_english_reader/services/db_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  for (final upgrade in [false, true]) {
    test('article cache and favorite schema (upgrade=$upgrade)', () async {
      final dir = await Directory.systemTemp.createTemp('article_schema');
      addTearDown(() => dir.delete(recursive: true));
      final path = '${dir.path}/test.db';
      if (upgrade) {
        final old = await databaseFactoryFfi.openDatabase(
          path,
          options: OpenDatabaseOptions(
            version: 2,
            onCreate: (db, _) async {
              await db.execute(legacyReadingRecordsSql);
              await db.insert('reading_records', {'article_id': 'keep'});
              await db.execute(
                'CREATE TABLE exam_questions (id TEXT PRIMARY KEY, article_id TEXT, question_json TEXT)',
              );
            },
          ),
        );
        await old.close();
      }
      final manager = DBManager.forTesting(
        factory: databaseFactoryFfi,
        path: path,
      );
      await manager.getExamQuestionsByArticleId('missing');
      final db = await databaseFactoryFfi.openDatabase(path);
      addTearDown(db.close);
      expect(await db.getVersion(), 7);
      if (upgrade) {
        expect(
          (await db.query('reading_records')).single['article_id'],
          'keep',
        );
      }
      await db.insert('articles', {
        'article_id': 'a1',
        'category': 'tech',
        'level': 'A1',
        'title': 'Title',
        'content': 'Body',
        'total_words': 1,
        'poster_landscape': '',
        'poster_portrait': '',
        'cached_at': 1,
        'updated_at': 1,
      });
      final favorite = <String, Object?>{
        'owner_id': 'guest:local',
        'article_id': 'a1',
        'created_at': 1,
        'updated_at': 1,
      };
      await db.insert('article_favorites', favorite);
      final saved = (await db.query('article_favorites')).single;
      expect(saved['sync_status'], 'pending');
      expect(saved['is_deleted'], 0);
      expect(saved['revision'], 1);
      await expectLater(
        db.insert('article_favorites', favorite),
        throwsA(isA<DatabaseException>()),
      );
      await db.insert('article_favorites', {
        ...favorite,
        'owner_id': 'user:123',
      });
      expect(await db.query('article_favorites'), hasLength(2));
      await expectLater(
        db.delete('articles'),
        throwsA(isA<DatabaseException>()),
      );
      await expectLater(
        db.insert('article_favorites', {...favorite, 'article_id': 'missing'}),
        throwsA(isA<DatabaseException>()),
      );
      await expectLater(
        db.update('article_favorites', {'revision': 0}),
        throwsA(isA<DatabaseException>()),
      );
      await db.update('article_favorites', {
        'is_deleted': 1,
        'updated_at': 2,
        'revision': 2,
      });
      expect((await db.query('article_favorites')).first['updated_at'], 2);
    });
  }
}
