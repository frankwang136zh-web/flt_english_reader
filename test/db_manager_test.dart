import 'package:flutter_english_reader/model/models/article_reading_record_model.dart';
import 'package:flutter_english_reader/services/db_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  test(
    'idempotent concurrent writes, account isolation and tombstones',
    () async {
      final db = DBManager.forTesting(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      );
      final time = DateTime.now().toUtc().subtract(const Duration(minutes: 1));
      ArticleReadingRecordModel record(
        int version, {
        String owner = 'guest',
        double progress = 0.3,
      }) => ArticleReadingRecordModel(
        ownerId: owner,
        articleId: 'article1',
        paragraphIndex: version,
        maxProgress: progress,
        lastReadAt: time,
        updatedAt: time.add(Duration(microseconds: version)),
      );
      await Future.wait(
        List.generate(40, (_) => db.insertReadingRecord(record(1))),
      );
      expect(await db.getAllReadingRecords(ownerId: 'guest'), hasLength(1));
      await Future.wait([
        db.insertReadingRecord(record(3, progress: 0.8)),
        db.insertReadingRecord(record(2)),
      ]);
      var saved = (await db.getReadingRecord('article1', ownerId: 'guest'))!;
      expect(saved.paragraphIndex, 3);
      expect(saved.maxProgress, 0.8);
      await db.insertReadingRecord(record(4));
      saved = (await db.getReadingRecord('article1', ownerId: 'guest'))!;
      expect(saved.paragraphIndex, 4);
      expect(saved.maxProgress, 0.8);
      await db.insertReadingRecord(record(1, owner: 'user1'));
      await db.deleteReadingRecord('article1', ownerId: 'guest');
      expect(await db.getReadingRecord('article1', ownerId: 'guest'), isNull);
      final deleted = (await db.getReadingRecord(
        'article1',
        ownerId: 'guest',
        includeDeleted: true,
      ))!;
      expect(deleted.isDeleted, isTrue);
      expect(deleted.syncStatus, ReadingSyncStatus.pending);
      expect(deleted.updatedAt.isAfter(saved.updatedAt), isTrue);
      await db.insertReadingRecord(record(4));
      expect(await db.getReadingRecord('article1', ownerId: 'guest'), isNull);
      expect(await db.getAllReadingRecords(ownerId: 'user1'), hasLength(1));
      await db.deleteAllReadingRecords(ownerId: 'user1');
      expect(await db.getAllReadingRecords(ownerId: 'user1'), isEmpty);
      expect(
        (await db.getAllReadingRecords(
          ownerId: 'user1',
          includeDeleted: true,
        )).single.isDeleted,
        isTrue,
      );
      final connection = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
      );
      await connection.close();
    },
  );
}
