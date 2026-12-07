import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:flutter_english_reader/services/analytics/analytics_event.dart';
import 'package:flutter_english_reader/services/analytics/analytics_repository.dart';
import 'package:flutter_english_reader/services/analytics/analytics_service.dart';
import 'package:flutter_english_reader/services/analytics/reading_tracker.dart';

void main() {
  sqfliteFfiInit();
  late AnalyticsRepository repository;
  late AnalyticsService analytics;
  late DateTime now;
  late String owner;
  late int elapsed;

  setUp(() {
    now = DateTime.utc(2026, 12, 7);
    owner = 'guest:local';
    elapsed = 0;
    repository = AnalyticsRepository(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    analytics = AnalyticsService(
      repository: repository,
      deviceId: 'device-test',
      ownerId: () => owner,
      now: () => now,
    );
  });
  tearDown(() async {
    analytics.dispose();
    await repository.close();
  });

  ReadingTracker tracker(String article) => ReadingTracker(
    analytics: analytics,
    articleId: article,
    source: 'home',
    elapsedMs: () => elapsed,
    scheduleTimer: false,
  );

  void advance(int milliseconds) {
    elapsed += milliseconds;
    now = now.add(Duration(milliseconds: milliseconds));
  }

  test(
    'offline queue survives reopening and cold startup uploads it',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'reader_analytics_',
      );
      final path = '${directory.path}/analytics.db';
      final firstRepo = AnalyticsRepository(
        factory: databaseFactoryFfi,
        path: path,
      );
      final first = AnalyticsService(
        repository: firstRepo,
        deviceId: 'device',
        ownerId: () => owner,
        now: () => now,
      );
      first.setMode(MockUploadMode.offline);
      await first.track(AnalyticsEventName.appOpen, {
        'launch_type': 'cold_start',
      });
      await first.flush();
      expect((await firstRepo.snapshot())['pending'], 1);
      first.dispose();
      await firstRepo.close();

      now = now.add(const Duration(seconds: 3));
      final reopened = AnalyticsRepository(
        factory: databaseFactoryFfi,
        path: path,
      );
      final restarted = AnalyticsService(
        repository: reopened,
        deviceId: 'device',
        ownerId: () => owner,
        now: () => now,
      );
      await restarted.flush();
      expect((await reopened.snapshot())['pending'], 0);
      expect((await reopened.snapshot())['received'], 1);
      restarted.dispose();
      await reopened.close();
      await directory.delete(recursive: true);
    },
  );

  test(
    'lost response retries after backoff without duplicate received events',
    () async {
      await analytics.track(AnalyticsEventName.appOpen, {
        'launch_type': 'cold_start',
      });
      analytics.setMode(MockUploadMode.loseResponse);
      await analytics.flush();
      var snapshot = await repository.snapshot();
      expect(snapshot['pending'], 1);
      expect(snapshot['received'], 1);
      final row = (snapshot['queue'] as List).single as Map;
      expect(row['retry_count'], 1);
      expect(row['next_retry_at'], now.millisecondsSinceEpoch + 2000);
      await analytics.flush();
      expect((await repository.snapshot())['pending'], 1);
      advance(2000);
      await analytics.flush();
      snapshot = await repository.snapshot();
      expect(snapshot['pending'], 0);
      expect(snapshot['received'], 1);
    },
  );

  test(
    'funnel links the same reading and duration increments never double count',
    () async {
      final finished = tracker('a');
      finished.setActive(true);
      finished.updateDepth(1);
      advance(10000);
      finished.tick();
      advance(20000);
      finished.tick();
      finished.tick();
      finished.close();
      finished.close();
      final bounce = tracker('b');
      bounce.setActive(true);
      advance(2000);
      bounce.close();
      await analytics.flush();
      expect(await repository.funnel(), {
        'opens': 2,
        'engaged': 1,
        'finishes': 1,
      });
      final db = await repository.database;
      final duration = await db.rawQuery(
        'SELECT SUM(duration_ms) total FROM received_events',
      );
      expect(duration.single['total'], 32000);
      final finishes = await db.query(
        'received_events',
        where: 'event_name = ?',
        whereArgs: ['article_finish'],
      );
      expect(finishes, hasLength(1));
    },
  );

  test(
    'fast scrolling is not a finish and another visit cannot complete its funnel',
    () async {
      final quick = tracker('a');
      quick.setActive(true);
      quick.updateDepth(1);
      advance(2000);
      quick.close();
      final reading = tracker('a');
      reading.setActive(true);
      advance(30000);
      reading.tick();
      reading.updateDepth(0.5);
      reading.close();
      await analytics.flush();
      expect(await repository.funnel(), {
        'opens': 2,
        'engaged': 1,
        'finishes': 0,
      });
    },
  );

  test(
    'background and covered routes do not count; idle reading stops at 60 seconds',
    () async {
      final reading = tracker('a');
      reading.setActive(true);
      advance(5000);
      reading.setActive(false);
      advance(120000);
      reading.tick();
      reading.setActive(true);
      advance(90000);
      reading.tick();
      reading.interact();
      advance(1000);
      reading.close();
      await analytics.flush();
      final rows = await (await repository.database).rawQuery(
        'SELECT SUM(duration_ms) total FROM received_events',
      );
      expect(rows.single['total'], 66000);
    },
  );

  test(
    'preloaded inactive articles emit nothing; new session starts new visit',
    () async {
      final reading = tracker('a');
      reading.updateDepth(1);
      advance(50000);
      reading.tick();
      await analytics.flush();
      expect((await repository.snapshot())['received'], 0);
      reading.setActive(true);
      advance(1000);
      reading.setActive(false);
      analytics.setForeground(false);
      advance(30 * 60000);
      analytics.setForeground(true);
      reading.setActive(true);
      reading.close();
      await analytics.flush();
      // setForeground 可能已发起上传，再提交一次补齐之后产生的事件。
      await analytics.flush();
      expect((await repository.funnel())['opens'], 2);
    },
  );

  test(
    'identity is frozen at capture and account changes rotate session',
    () async {
      final context = analytics.captureContext();
      await analytics.track(AnalyticsEventName.appOpen, {
        'launch_type': 'cold_start',
      });
      owner = 'user-1';
      final user = analytics.captureContext();
      expect(user.sessionId, isNot(context.sessionId));
      await analytics.flush();
      final snapshot = await repository.snapshot();
      final row = (snapshot['recent'] as List).single as Map;
      final payload = jsonDecode(row['payload'] as String) as Map;
      expect(payload['user_id'], isNull);
      expect(payload['session_id'], context.sessionId);
    },
  );

  test(
    'session threshold keeps short background but rotates after 30 minutes',
    () async {
      final first = analytics.captureContext().sessionId;
      analytics.setForeground(false);
      advance(29 * 60000);
      analytics.setForeground(true);
      expect(analytics.captureContext().sessionId, first);
      analytics.setForeground(false);
      advance(30 * 60000);
      analytics.setForeground(true);
      expect(analytics.captureContext().sessionId, isNot(first));
      await analytics.flush();
    },
  );
}
