import 'dart:io';
import 'package:flutter_english_reader/model/models/article_reading_record_model.dart';
import 'package:flutter_english_reader/services/db_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'helpers/legacy_reading_schema.dart';

void main() {
  sqfliteFfiInit();
  test(
    'v6 progress migrates and latest paragraph/progress may move backwards',
    () async {
      final directory = await Directory.systemTemp.createTemp('reading_v7');
      addTearDown(() => directory.delete(recursive: true));
      final path = '${directory.path}/reading.db';
      final old = await databaseFactoryFfi.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 6,
          onCreate: (db, _) async {
            await db.execute(legacyReadingRecordsSql);
            await db.insert('reading_records', {
              'owner_id': 'user:1',
              'article_id': 'article1',
              'paragraph_index': 5,
              'character_offset': 10,
              'max_progress': 0.8,
              'has_finished': 1,
              'last_read_at': 100,
              'updated_at': 100,
            });
          },
        ),
      );
      await old.close();
      final manager = DBManager.forTesting(
        factory: databaseFactoryFfi,
        path: path,
      );
      final migrated = (await manager.getReadingRecord(
        'article1',
        ownerId: 'user:1',
      ))!;
      expect(migrated.progress, 0.8);
      expect(migrated.paragraphIndex, 5);
      expect(migrated.characterOffset, 10);
      await manager.insertReadingRecord(
        ArticleReadingRecordModel(
          ownerId: 'user:1',
          articleId: 'article1',
          paragraphIndex: 2,
          progress: 0.2,
          lastReadAt: DateTime.fromMicrosecondsSinceEpoch(200),
          updatedAt: DateTime.fromMicrosecondsSinceEpoch(200),
        ),
      );
      final latest = (await manager.getReadingRecord(
        'article1',
        ownerId: 'user:1',
      ))!;
      expect(latest.progress, 0.2);
      expect(latest.paragraphIndex, 2);
      expect(latest.hasFinished, isTrue);
      final connection = await databaseFactoryFfi.openDatabase(path);
      final columns = (await connection.rawQuery(
        'PRAGMA table_info(reading_records)',
      )).map((row) => row['name']);
      expect(columns, contains('progress'));
      expect(columns, isNot(contains('max_progress')));
      expect(await connection.getVersion(), 7);
      await connection.close();
    },
  );
}
