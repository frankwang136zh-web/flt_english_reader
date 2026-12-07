import 'dart:async';
import 'package:flutter_english_reader/model/models/article_reading_record_model.dart';
import 'package:flutter_english_reader/services/db_manager.dart';
import 'package:flutter_english_reader/utils/article_reading_progress_reporter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _ReadingDatabase extends DBManager {
  _ReadingDatabase()
    : super.forTesting(factory: databaseFactoryFfi, path: ':memory:');
  final List<ArticleReadingRecordModel> writes = [];
  final Map<String, ArticleReadingRecordModel> rows = {};
  final finished = Completer<void>();
  final firstWrite = Completer<void>();
  bool failNext = false;
  Completer<void>? lookupGate;
  int active = 0;
  int maxActive = 0;
  @override
  Future<ArticleReadingRecordModel?> getReadingRecord(
    String articleId, {
    required String ownerId,
    bool includeDeleted = false,
  }) async {
    await lookupGate?.future;
    return rows['$ownerId/$articleId'];
  }

  @override
  Future<void> insertReadingRecord(ArticleReadingRecordModel record) async {
    active++;
    if (active > maxActive) maxActive = active;
    await Future<void>.delayed(const Duration(milliseconds: 1));
    active--;
    if (failNext) {
      failNext = false;
      throw StateError('write failed');
    }
    writes.add(record);
    rows['${record.ownerId}/${record.articleId}'] = record;
    if (!firstWrite.isCompleted) firstWrite.complete();
    if (record.hasFinished && !finished.isCompleted) finished.complete();
  }
}

void main() {
  test(
    'existing SQL record blocks every save until user scrolls, including queued saves',
    () async {
      final db = _ReadingDatabase();
      final now = DateTime.now().toUtc();
      final original = ArticleReadingRecordModel(
        articleId: 'a',
        ownerId: 'u',
        progress: 0.75,
        paragraphIndex: 7,
        lastReadAt: now,
        updatedAt: now,
      );
      db.rows['u/a'] = original;
      db.lookupGate = Completer<void>();
      final reporter = ArticleReadingProgressReporter(
        articleId: 'a',
        ownerId: 'u',
        database: db,
      );
      reporter.updatePosition(progress: 0, paragraphIndex: 0);
      final queued = reporter.save();
      reporter.markUserScrolled();
      reporter.updatePosition(progress: 0.4, paragraphIndex: 4);
      db.lookupGate!.complete();
      await queued;
      expect(db.writes, isEmpty);
      await reporter.save();
      expect(db.writes.single.progress, 0.4);
      expect(db.writes.single.paragraphIndex, 4);
      await reporter.dispose();
    },
  );

  test(
    'existing record survives timers, completion, background and exit without scrolling',
    () async {
      final db = _ReadingDatabase();
      final now = DateTime.now().toUtc();
      final original = ArticleReadingRecordModel(
        articleId: 'a',
        ownerId: 'u',
        progress: 0.75,
        paragraphIndex: 7,
        lastReadAt: now,
        updatedAt: now,
      );
      db.rows['u/a'] = original;
      late ArticleReadingProgressReporter reporter;
      reporter = ArticleReadingProgressReporter(
        articleId: 'a',
        ownerId: 'u',
        database: db,
        initialRecord: original,
        saveInterval: const Duration(milliseconds: 10),
        minimumReadingTime: const Duration(milliseconds: 20),
        onSample: () => reporter.updatePosition(progress: 1, paragraphIndex: 0),
      );
      reporter.setActive(true);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await reporter.markQuizCompleted();
      reporter.setActive(false);
      await reporter.dispose();
      expect(db.writes, isEmpty);
      expect(db.rows['u/a'], same(original));
    },
  );

  test(
    'one reporter serializes latest position for exactly one article',
    () async {
      final db = _ReadingDatabase();
      final reporter = ArticleReadingProgressReporter(
        articleId: 'a',
        ownerId: 'guest:local',
        database: db,
      );
      final pending = <Future<void>>[];
      for (var i = 0; i < 20; i++) {
        reporter.updatePosition(progress: i / 20, paragraphIndex: i);
        pending.add(reporter.save());
      }
      reporter.updatePosition(progress: 0.2, paragraphIndex: 2);
      pending.add(reporter.save());
      await Future.wait(pending);
      expect(db.maxActive, 1);
      expect(db.rows, hasLength(1));
      expect(
        db.writes.every(
          (row) => row.articleId == 'a' && row.ownerId == 'guest:local',
        ),
        isTrue,
      );
      expect(db.writes.last.progress, 0.2);
      expect(db.writes.last.paragraphIndex, 2);
      for (var i = 1; i < db.writes.length; i++) {
        expect(
          db.writes[i].updatedAt.isAfter(db.writes[i - 1].updatedAt),
          isTrue,
        );
      }
      await reporter.dispose();
    },
  );

  test(
    '100 percent alone is not finished; quiz plus 100 percent is finished',
    () async {
      final db = _ReadingDatabase();
      final reporter = ArticleReadingProgressReporter(
        articleId: 'a',
        ownerId: 'u',
        database: db,
      );
      reporter.updatePosition(progress: 1, paragraphIndex: 9);
      await reporter.save();
      expect(db.writes.last.hasFinished, isFalse);
      reporter.updatePosition(progress: 0.8, paragraphIndex: 7);
      await reporter.markQuizCompleted();
      expect(db.writes.last.hasFinished, isFalse);
      reporter.updatePosition(progress: 1, paragraphIndex: 9);
      await reporter.save();
      expect(db.writes.last.hasFinished, isTrue);
      reporter.updatePosition(progress: 0.2, paragraphIndex: 1);
      await reporter.save();
      expect(db.writes.last.progress, 0.2);
      expect(db.writes.last.hasFinished, isTrue);
      await reporter.dispose();
    },
  );

  test('completion timer samples and marks a full article finished', () async {
    final db = _ReadingDatabase();
    late ArticleReadingProgressReporter reporter;
    reporter = ArticleReadingProgressReporter(
      articleId: 'a',
      ownerId: 'u',
      database: db,
      minimumReadingTime: const Duration(milliseconds: 40),
      onSample: () => reporter.updatePosition(progress: 1, paragraphIndex: 5),
    );
    reporter.setActive(true);
    await db.finished.future.timeout(const Duration(seconds: 2));
    expect(db.writes.last.hasFinished, isTrue);
    expect(db.writes.last.paragraphIndex, 5);
    expect(
      reporter.visibleReadingTime,
      greaterThanOrEqualTo(const Duration(milliseconds: 40)),
    );
    await reporter.dispose();
  });

  test(
    'periodic saves pause while inactive and dispose cancels timers',
    () async {
      final db = _ReadingDatabase();
      late ArticleReadingProgressReporter reporter;
      reporter = ArticleReadingProgressReporter(
        articleId: 'b',
        ownerId: 'u',
        database: db,
        saveInterval: const Duration(milliseconds: 20),
        onSample: () =>
            reporter.updatePosition(progress: 0.4, paragraphIndex: 3),
      );
      reporter.setActive(true);
      await db.firstWrite.future.timeout(const Duration(seconds: 2));
      reporter.setActive(false);
      await reporter.save();
      final count = db.writes.length;
      final elapsed = reporter.visibleReadingTime;
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(db.writes.length, count);
      expect(reporter.visibleReadingTime, elapsed);
      expect(db.writes.last.hasFinished, isFalse);
      await reporter.dispose();
      final closedCount = db.writes.length;
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(db.writes.length, closedCount);
    },
  );

  test(
    'failed writes do not poison the queue; unopened neighbors create no record',
    () async {
      final db = _ReadingDatabase();
      final unopened = ArticleReadingProgressReporter(
        articleId: 'neighbor',
        ownerId: 'u',
        database: db,
      );
      await unopened.dispose();
      expect(db.writes, isEmpty);
      final reporter = ArticleReadingProgressReporter(
        articleId: 'a',
        ownerId: 'u',
        database: db,
      );
      reporter.updatePosition(progress: 0.1, paragraphIndex: 1);
      db.failNext = true;
      await expectLater(reporter.save(), throwsStateError);
      reporter.updatePosition(progress: 0.3, paragraphIndex: 3);
      await reporter.save();
      expect(db.writes.single.progress, 0.3);
      await reporter.dispose();
    },
  );
}
