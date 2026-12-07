import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'analytics_event.dart';

/// 独立数据库，避免分析队列与用户业务数据迁移耦合。
class AnalyticsRepository {
  AnalyticsRepository({DatabaseFactory? factory, String? path})
    : _factory = factory ?? databaseFactory,
      _path = path;
  final DatabaseFactory _factory;
  final String? _path;
  Future<Database>? _opening;
  Future<Database> get database => _opening ??= _open();

  Future<Database> _open() async {
    try {
      return await _factory.openDatabase(
        _path ?? '${await _factory.getDatabasesPath()}/reader_analytics.db',
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) async {
            await db.execute('''CREATE TABLE event_queue (
            event_id TEXT PRIMARY KEY, event_name TEXT NOT NULL,
            payload TEXT NOT NULL, created_at INTEGER NOT NULL,
            retry_count INTEGER NOT NULL DEFAULT 0,
            next_retry_at INTEGER NOT NULL, last_error TEXT)''');
            await db.execute(
              'CREATE INDEX queue_due ON event_queue(next_retry_at)',
            );
            await db.execute('''CREATE TABLE received_events (
            event_id TEXT PRIMARY KEY, event_name TEXT NOT NULL,
            reading_id TEXT, article_id TEXT, user_id TEXT, ts INTEGER NOT NULL,
            duration_ms INTEGER NOT NULL DEFAULT 0, payload TEXT NOT NULL)''');
            await db.execute(
              'CREATE INDEX received_reading ON received_events(reading_id, event_name)',
            );
            await db.execute(
              '''CREATE TABLE upload_logs (
            id INTEGER PRIMARY KEY AUTOINCREMENT, ts INTEGER NOT NULL,
            event_count INTEGER NOT NULL, status TEXT NOT NULL, detail TEXT NOT NULL)''',
            );
          },
        ),
      );
    } catch (_) {
      _opening = null;
      rethrow;
    }
  }

  Future<void> enqueue(AnalyticsEvent event) async {
    final db = await database;
    await db.insert('event_queue', {
      'event_id': event.eventId,
      'event_name': event.name.value,
      'payload': jsonEncode(event.toJson()),
      'created_at': event.ts,
      'next_retry_at': event.ts,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<List<Map<String, Object?>>> due(int now) async =>
      (await database).query(
        'event_queue',
        where: 'next_retry_at <= ?',
        whereArgs: [now],
        orderBy: 'created_at, rowid',
        limit: 20,
      );

  /// 本地模拟接收端：先提交接收数据，再由上传器确认删除队列。
  /// 响应丢失时客户端会重传，主键保证接收端只统计一份。
  Future<void> receive(List<Map<String, Object?>> rows) async {
    final db = await database;
    await db.transaction((txn) async {
      for (final row in rows) {
        final payload =
            jsonDecode(row['payload'] as String) as Map<String, dynamic>;
        final props = payload['properties'] as Map<String, dynamic>;
        await txn.insert('received_events', {
          'event_id': payload['event_id'],
          'event_name': payload['event_name'],
          'reading_id': props['reading_id'],
          'article_id': props['article_id'],
          'user_id': payload['user_id'],
          'ts': payload['ts'],
          'duration_ms': props['duration_ms'] ?? 0,
          'payload': row['payload'],
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    });
  }

  Future<void> acknowledge(List<Map<String, Object?>> rows) async {
    final db = await database;
    await db.transaction((txn) async {
      for (final row in rows) {
        await txn.delete(
          'event_queue',
          where: 'event_id = ?',
          whereArgs: [row['event_id']],
        );
      }
    });
  }

  Future<void> retry(
    List<Map<String, Object?>> rows,
    int now,
    String error,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      for (final row in rows) {
        final attempt = (row['retry_count'] as int) + 1;
        final delay = (2000 * (1 << (attempt - 1).clamp(0, 8))).clamp(
          2000,
          300000,
        );
        await txn.update(
          'event_queue',
          {
            'retry_count': attempt,
            'next_retry_at': now + delay,
            'last_error': error,
          },
          where: 'event_id = ?',
          whereArgs: [row['event_id']],
        );
      }
    });
  }

  Future<void> log(int ts, int count, String status, String detail) async {
    final db = await database;
    await db.insert('upload_logs', {
      'ts': ts,
      'event_count': count,
      'status': status,
      'detail': detail,
    });
    await db.execute(
      'DELETE FROM upload_logs WHERE id NOT IN (SELECT id FROM upload_logs ORDER BY id DESC LIMIT 50)',
    );
  }

  Future<void> makeDue(int now) async =>
      (await database).update('event_queue', {'next_retry_at': now});

  /// 严格按一次阅读关联三步，后一步要求前一步存在。
  Future<Map<String, Object?>> funnel() async {
    final rows = await (await database).rawQuery('''
      WITH readings AS (
        SELECT reading_id,
          MIN(CASE WHEN event_name = 'article_open' THEN ts END) opened,
          MIN(CASE WHEN event_name = 'read_engaged' THEN ts END) engaged,
          MIN(CASE WHEN event_name = 'article_finish' THEN ts END) finished
        FROM received_events WHERE reading_id IS NOT NULL GROUP BY reading_id
      )
      SELECT COUNT(opened) opens,
        COALESCE(SUM(CASE WHEN engaged >= opened THEN 1 ELSE 0 END), 0) engaged,
        COALESCE(SUM(CASE WHEN engaged >= opened AND finished >= engaged THEN 1 ELSE 0 END), 0) finishes
      FROM readings''');
    return rows.single;
  }

  Future<List<Map<String, Object?>>> dailyDuration() async =>
      (await database).rawQuery('''
    SELECT date(ts / 1000, 'unixepoch', '+8 hours') day,
      ROUND(SUM(duration_ms) / 60000.0, 2) minutes
    FROM received_events WHERE event_name = 'read_duration'
      AND date(ts / 1000, 'unixepoch', '+8 hours') BETWEEN date('now', '+8 hours', '-6 days') AND date('now', '+8 hours')
    GROUP BY day ORDER BY day DESC''');

  Future<Map<String, Object?>> snapshot() async {
    final db = await database;
    return {
      'queue': await db.query(
        'event_queue',
        orderBy: 'created_at DESC, rowid DESC',
        limit: 50,
      ),
      'pending':
          Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM event_queue'),
          ) ??
          0,
      'received':
          Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM received_events'),
          ) ??
          0,
      'recent': await db.query(
        'received_events',
        orderBy: 'ts DESC, rowid DESC',
        limit: 30,
      ),
      'logs': await db.query('upload_logs', orderBy: 'id DESC', limit: 10),
      'funnel': await funnel(),
      'daily': await dailyDuration(),
    };
  }

  Future<void> close() async {
    if (_opening != null) await (await _opening!).close();
  }
}
