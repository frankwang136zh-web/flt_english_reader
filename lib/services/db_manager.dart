import 'dart:convert';

import 'package:flutter_english_reader/model/models/exam_question_model.dart';
import 'package:flutter_english_reader/services/deepseek_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_english_reader/model/models/article_reading_record_model.dart';
import 'package:sqflite/sqflite.dart';

/// 本地数据库：阅读记录按 ownerId 隔离，试题库由本机共享。
class DBManager {
  DBManager._() : _factory = databaseFactory, _path = null;
  static final DBManager instance = DBManager._();
  factory DBManager() => instance;

  @visibleForTesting
  DBManager.forTesting({required DatabaseFactory factory, required String path})
    : _factory = factory,
      _path = path;

  final DatabaseFactory _factory;
  final String? _path;
  Future<Database>? _opening;
  static const _table = 'reading_records';

  Future<Database> get _database => _opening ??= _open();

  Future<Database> _open() async {
    try {
      final path =
          _path ?? '${await _factory.getDatabasesPath()}/english_reader.db';
      return await _factory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 2,
          onUpgrade: (db, oldVersion, newVersion) async {
            if (oldVersion < 2) await _createExamQuestions(db);
          },
          onCreate: (db, version) async {
            await _createExamQuestions(db);
            await db.execute('''
              CREATE TABLE $_table (
                owner_id TEXT NOT NULL,
                article_id TEXT NOT NULL,
                paragraph_index INTEGER NOT NULL CHECK(paragraph_index >= 0),
                character_offset INTEGER NOT NULL CHECK(character_offset >= 0),
                max_progress REAL NOT NULL CHECK(max_progress >= 0 AND max_progress <= 1),
                has_finished INTEGER NOT NULL CHECK(has_finished IN (0, 1)),
                last_read_at INTEGER NOT NULL,
                updated_at INTEGER NOT NULL,
                sync_status TEXT NOT NULL CHECK(sync_status IN ('pending', 'synced')),
                is_deleted INTEGER NOT NULL DEFAULT 0 CHECK(is_deleted IN (0, 1)),
                PRIMARY KEY(owner_id, article_id)
              )
              ''');
            await db.execute(
              'CREATE INDEX reading_records_owner ON $_table(owner_id, is_deleted, last_read_at DESC)',
            );
            await db.execute(
              'CREATE INDEX reading_records_cleanup ON $_table(is_deleted, updated_at)',
            );
          },
        ),
      );
    } catch (_) {
      _opening = null;
      rethrow;
    }
  }

  static const _examTable = 'exam_questions';

  static Future<void> _createExamQuestions(Database db) async {
    await db.execute('''CREATE TABLE $_examTable (
      id TEXT NOT NULL PRIMARY KEY,
      article_id TEXT NOT NULL,
      question_json TEXT NOT NULL
    )''');
    await db.execute(
      'CREATE INDEX exam_questions_article ON $_examTable(article_id)',
    );
  }

  /// 相同 ID 重复插入相同内容时忽略；内容不同则报冲突，不覆盖已有试题。
  Future<void> insertExamQuestion(ExamQuestionModel record) async {
    if (record.id.trim().isEmpty || record.articleId.trim().isEmpty) {
      throw ArgumentError('试题 ID 和文章 ID 不能为空');
    }
    ReadingQuestion.fromJson(record.questionJson);
    final content = jsonEncode(record.questionJson);
    final db = await _database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        _examTable,
        where: 'id = ?',
        whereArgs: [record.id],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        final existing = _examFromMap(rows.single);
        if (existing.articleId != record.articleId ||
            jsonEncode(existing.questionJson) != content) {
          throw StateError('试题 ID 已存在且内容不同');
        }
        return;
      }
      await txn.insert(_examTable, {
        'id': record.id,
        'article_id': record.articleId,
        'question_json': content,
      });
    });
  }

  Future<ExamQuestionModel?> getExamQuestion(String id) async {
    final db = await _database;
    final rows = await db.query(
      _examTable,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : _examFromMap(rows.single);
  }

  Future<List<ExamQuestionModel>> getExamQuestionsByArticleId(
    String articleId,
  ) async {
    final db = await _database;
    final rows = await db.query(
      _examTable,
      where: 'article_id = ?',
      whereArgs: [articleId],
      orderBy: 'rowid ASC',
    );
    return rows.map(_examFromMap).toList();
  }

  static ExamQuestionModel _examFromMap(Map<String, Object?> row) =>
      ExamQuestionModel(
        id: row['id'] as String,
        articleId: row['article_id'] as String,
        question: ReadingQuestion.fromJson(
          jsonDecode(row['question_json'] as String) as Map<String, dynamic>,
        ),
      );

  /// 首次写入插入，同键仅接受更大的 updatedAt；重复及过期请求不写盘。
  /// 事务串行执行，旧的异步保存不会覆盖新位置。
  /// 同时间戳但内容不同视为冲突，保留已有记录，调用方需使用递增时间戳。
  Future<void> insertReadingRecord(ArticleReadingRecordModel record) async {
    if (record.ownerId.trim().isEmpty || record.articleId.trim().isEmpty) {
      throw ArgumentError('ownerId 和 articleId 不能为空');
    }
    final db = await _database;
    final values = _toMap(record);
    await db.transaction((txn) async {
      final existing = await txn.query(
        _table,
        columns: ['updated_at', 'max_progress', 'has_finished', 'is_deleted'],
        where: 'owner_id = ? AND article_id = ?',
        whereArgs: [record.ownerId, record.articleId],
      );
      if (existing.isEmpty) {
        await txn.insert(_table, values);
        return;
      }
      final old = existing.single;
      if ((values['updated_at'] as int) <= (old['updated_at'] as int)) return;
      // 删除后重新阅读开启一份新的阅读记录，其余更新保持最远进度不倒退。
      if (old['is_deleted'] == 0 && !record.isDeleted) {
        final progress = (old['max_progress'] as num).toDouble();
        if (progress > record.maxProgress) values['max_progress'] = progress;
        if (old['has_finished'] == 1) values['has_finished'] = 1;
      }
      await txn.update(
        _table,
        values,
        where: 'owner_id = ? AND article_id = ?',
        whereArgs: [record.ownerId, record.articleId],
      );
    });
  }

  Future<ArticleReadingRecordModel?> getReadingRecord(
    String articleId, {
    required String ownerId,
    bool includeDeleted = false,
  }) async {
    final db = await _database;
    final rows = await db.query(
      _table,
      where:
          'owner_id = ? AND article_id = ?${includeDeleted ? '' : ' AND is_deleted = 0'}',
      whereArgs: [ownerId, articleId],
      limit: 1,
    );
    return rows.isEmpty ? null : _fromMap(rows.single);
  }

  /// 默认仅返回当前账号未删除的记录；同步或清理时可包含删除标记。
  Future<List<ArticleReadingRecordModel>> getAllReadingRecords({
    required String ownerId,
    bool includeDeleted = false,
  }) async {
    final db = await _database;
    final rows = await db.query(
      _table,
      where: 'owner_id = ?${includeDeleted ? '' : ' AND is_deleted = 0'}',
      whereArgs: [ownerId],
      orderBy: 'last_read_at DESC, article_id ASC',
    );
    return rows.map(_fromMap).toList();
  }

  Future<void> deleteReadingRecord(
    String articleId, {
    required String ownerId,
  }) => _softDelete(ownerId, articleId: articleId);

  /// 只清空指定账号，保留墓碑记录以供后续同步和物理清理。
  Future<void> deleteAllReadingRecords({required String ownerId}) =>
      _softDelete(ownerId);

  Future<void> _softDelete(String ownerId, {String? articleId}) async {
    final db = await _database;
    await db.transaction((txn) async {
      final now = DateTime.now().microsecondsSinceEpoch;
      // 保证删除版本严格大于旧版本，阻止删除前的延迟写入复活记录。
      await txn.rawUpdate(
        '''
UPDATE $_table SET is_deleted = 1, sync_status = 'pending',
  updated_at = CASE WHEN updated_at >= ? THEN updated_at + 1 ELSE ? END
WHERE owner_id = ? AND is_deleted = 0${articleId == null ? '' : ' AND article_id = ?'}
''',
        [now, now, ownerId, ?articleId],
      );
    });
  }

  static Map<String, Object?> _toMap(ArticleReadingRecordModel record) => {
    'owner_id': record.ownerId,
    'article_id': record.articleId,
    'paragraph_index': record.paragraphIndex,
    'character_offset': record.characterOffset,
    'max_progress': record.maxProgress,
    'has_finished': record.hasFinished ? 1 : 0,
    'last_read_at': record.lastReadAt.microsecondsSinceEpoch,
    'updated_at': record.updatedAt.microsecondsSinceEpoch,
    'sync_status': record.syncStatus.name,
    'is_deleted': record.isDeleted ? 1 : 0,
  };

  static ArticleReadingRecordModel _fromMap(Map<String, Object?> row) =>
      ArticleReadingRecordModel(
        ownerId: row['owner_id'] as String,
        articleId: row['article_id'] as String,
        paragraphIndex: row['paragraph_index'] as int,
        characterOffset: row['character_offset'] as int,
        maxProgress: (row['max_progress'] as num).toDouble(),
        hasFinished: row['has_finished'] == 1,
        lastReadAt: DateTime.fromMicrosecondsSinceEpoch(
          row['last_read_at'] as int,
          isUtc: true,
        ),
        updatedAt: DateTime.fromMicrosecondsSinceEpoch(
          row['updated_at'] as int,
          isUtc: true,
        ),
        syncStatus: ReadingSyncStatus.values.byName(
          row['sync_status'] as String,
        ),
        isDeleted: row['is_deleted'] == 1,
      );
}
