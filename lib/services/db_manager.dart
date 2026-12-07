import 'package:flutter_english_reader/model/models/word_notebook_item_model.dart';
import 'package:flutter_english_reader/model/models/article_model.dart';
import 'package:flutter_english_reader/model/models/word_favorite_model.dart';
import 'dart:math';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_english_reader/model/models/user_model.dart';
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
          version: 7,
          onConfigure: (db) async {
            await db.execute('PRAGMA foreign_keys = ON');
          },
          onUpgrade: (db, oldVersion, newVersion) async {
            if (oldVersion < 2) await _createExamQuestions(db);
            if (oldVersion < 3) await _createArticleCacheAndFavorites(db);
            if (oldVersion < 4) await _createUsers(db);
            if (oldVersion < 5) await _createWordFavorites(db);
            if (oldVersion < 6) await _addWordSourceColumns(db);
            if (oldVersion < 7) await _migrateReadingProgress(db);
          },
          onCreate: (db, version) async {
            await _createWordFavorites(db);
            await _createUsers(db);
            await _createExamQuestions(db);
            await _createArticleCacheAndFavorites(db);
            await _addWordSourceColumns(db);
            await _createReadingRecords(db);
          },
        ),
      );
    } catch (_) {
      _opening = null;
      rethrow;
    }
  }

  static Future<void> _createReadingRecords(Database db) async {
    await db.execute('''
              CREATE TABLE $_table (
                owner_id TEXT NOT NULL,
                article_id TEXT NOT NULL,
                paragraph_index INTEGER NOT NULL CHECK(paragraph_index >= 0),
                character_offset INTEGER NOT NULL CHECK(character_offset >= 0),
                progress REAL NOT NULL CHECK(progress >= 0 AND progress <= 1),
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
  }

  static Future<void> _migrateReadingProgress(Database db) async {
    await db.execute(
      'ALTER TABLE reading_records RENAME TO reading_records_v6',
    );
    await db.execute('DROP INDEX IF EXISTS reading_records_owner');
    await db.execute('DROP INDEX IF EXISTS reading_records_cleanup');
    await _createReadingRecords(db);
    await db.execute(
      '''INSERT INTO reading_records (
      owner_id, article_id, paragraph_index, character_offset, progress,
      has_finished, last_read_at, updated_at, sync_status, is_deleted)
      SELECT owner_id, article_id, paragraph_index, character_offset, max_progress,
      has_finished, last_read_at, updated_at, sync_status, is_deleted FROM reading_records_v6''',
    );
    await db.execute('DROP TABLE reading_records_v6');
  }

  static Future<void> _addWordSourceColumns(Database db) async {
    await db.execute(
      'ALTER TABLE word_favorites ADD COLUMN article_id TEXT REFERENCES articles(article_id) ON DELETE RESTRICT',
    );
    await db.execute(
      'ALTER TABLE word_favorites ADD COLUMN paragraph_index INTEGER CHECK(paragraph_index >= 0)',
    );
    await db.execute(
      'CREATE INDEX word_favorites_article ON word_favorites(article_id)',
    );
  }

  static Future<void> _createWordFavorites(Database db) async {
    await db.execute('''CREATE TABLE word_favorites (
      owner_id TEXT NOT NULL CHECK(length(trim(owner_id)) > 0),
      en TEXT NOT NULL CHECK(length(trim(en)) > 0 AND en = lower(trim(en))),
      word_json TEXT NOT NULL,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      is_deleted INTEGER NOT NULL DEFAULT 0 CHECK(is_deleted IN (0, 1)),
      sync_status TEXT NOT NULL DEFAULT 'pending' CHECK(sync_status IN ('pending', 'synced')),
      revision INTEGER NOT NULL DEFAULT 1 CHECK(revision >= 1),
      PRIMARY KEY(owner_id, en)
    )''');
    await db.execute(
      'CREATE INDEX word_favorites_list ON word_favorites(owner_id, is_deleted, created_at DESC)',
    );
    await db.execute(
      'CREATE INDEX word_favorites_sync ON word_favorites(owner_id, sync_status, updated_at)',
    );
    await db.execute(
      'CREATE INDEX word_favorites_cleanup ON word_favorites(is_deleted, updated_at)',
    );
  }

  static String _wordKey(String en) =>
      en.trim().toLowerCase().replaceAll('’', "'");

  /// 同用户重复收藏不覆盖释义、不更新时间；取消后再次收藏恢复原记录。
  Future<void> addWordFavorite({
    required String ownerId,
    required WordTranslation word,
    required ArticleModel article,
    required int paragraphIndex,
  }) async {
    if (article.id.trim().isEmpty ||
        paragraphIndex < 0 ||
        paragraphIndex >= article.paragraphs.length) {
      throw ArgumentError('文章 ID 或段落索引无效');
    }
    final en = _wordKey(word.en);
    if (ownerId.trim().isEmpty || en.isEmpty) {
      throw ArgumentError('ownerId 和单词不能为空');
    }
    final db = await _database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'word_favorites',
        where: 'owner_id = ? AND en = ?',
        whereArgs: [ownerId, en],
      );
      if (rows.isNotEmpty && rows.single['is_deleted'] == 0) return;
      // UPDATE 不会像 REPLACE 一样删除原行，保留现有外键引用。
      final cachedAt = DateTime.now().toUtc().microsecondsSinceEpoch;
      final articleValues = <String, Object?>{
        'article_id': article.id,
        'category': article.category,
        'level': article.level,
        'title': article.title,
        'content': article.content,
        'source': article.from,
        'total_words': article.totalWords,
        'poster_landscape': article.posterLandscape,
        'poster_portrait': article.posterPortait,
        'cached_at': cachedAt,
        'updated_at': cachedAt,
      };
      final count = await txn.update(
        'articles',
        articleValues,
        where: 'article_id = ?',
        whereArgs: [article.id],
      );
      if (count == 0) await txn.insert('articles', articleValues);

      final now = DateTime.now().toUtc().microsecondsSinceEpoch;
      final old = rows.isEmpty ? null : rows.single;
      final updated = old != null && (old['updated_at'] as int) >= now
          ? (old['updated_at'] as int) + 1
          : now;
      final values = <String, Object?>{
        'owner_id': ownerId,
        'en': en,
        'word_json': jsonEncode({...word.toJson(), 'en': en}),
        'article_id': article.id,
        'paragraph_index': paragraphIndex,
        'created_at': updated,
        'updated_at': updated,
        'is_deleted': 0,
        'sync_status': 'pending',
        'revision': old == null ? 1 : (old['revision'] as int) + 1,
      };
      if (old == null) {
        await txn.insert('word_favorites', values);
      } else {
        await txn.update(
          'word_favorites',
          values,
          where: 'owner_id = ? AND en = ?',
          whereArgs: [ownerId, en],
        );
      }
    });
  }

  Future<WordFavoriteModel?> getWordFavorite(
    String en, {
    required String ownerId,
    bool includeDeleted = false,
  }) async {
    final db = await _database;
    final rows = await db.query(
      'word_favorites',
      where:
          'owner_id = ? AND en = ?${includeDeleted ? '' : ' AND is_deleted = 0'}',
      whereArgs: [ownerId, _wordKey(en)],
      limit: 1,
    );
    return rows.isEmpty ? null : _wordFavoriteFromMap(rows.single);
  }

  Future<List<WordFavoriteModel>> getWordFavorites({
    required String ownerId,
    bool includeDeleted = false,
    bool pendingOnly = false,
  }) async {
    final db = await _database;
    final rows = await db.query(
      'word_favorites',
      where:
          'owner_id = ?${includeDeleted ? '' : ' AND is_deleted = 0'}${pendingOnly ? " AND sync_status = 'pending'" : ''}',
      whereArgs: [ownerId],
      orderBy: 'created_at DESC, en ASC',
    );
    return rows.map(_wordFavoriteFromMap).toList();
  }

  /// 单次 LEFT JOIN 拼装收藏和缓存文章，兼容旧收藏缺少来源的情况。
  Future<List<WordNotebookItemModel>> getWordNotebookItems({
    required String ownerId,
  }) async {
    final db = await _database;
    final rows = await db.rawQuery(
      '''SELECT w.*, a.title, a.content, a.category,
      a.level, a.source, a.total_words, a.poster_landscape, a.poster_portrait
      FROM word_favorites w LEFT JOIN articles a ON w.article_id = a.article_id
      WHERE w.owner_id = ? AND w.is_deleted = 0
      ORDER BY w.created_at DESC, w.en ASC''',
      [ownerId],
    );
    return rows
        .map(
          (row) => WordNotebookItemModel(
            favorite: _wordFavoriteFromMap(row),
            article: row['title'] == null
                ? null
                : ArticleModel(
                    row['article_id'] as String,
                    row['category'] as String,
                    row['level'] as String,
                    row['title'] as String,
                    row['content'] as String,
                    row['source'] as String?,
                    row['total_words'] as int,
                    row['poster_landscape'] as String,
                    row['poster_portrait'] as String,
                  ),
          ),
        )
        .toList();
  }

  /// 不传 en 则软删除当前用户的全部单词。删除操作也等待同步。
  Future<void> deleteWordFavorites({
    required String ownerId,
    String? en,
  }) async {
    final db = await _database;
    final now = DateTime.now().toUtc().microsecondsSinceEpoch;
    await db.rawUpdate(
      '''UPDATE word_favorites SET is_deleted = 1, sync_status = 'pending',
      revision = revision + 1,
      updated_at = CASE WHEN updated_at >= ? THEN updated_at + 1 ELSE ? END
      WHERE owner_id = ? AND is_deleted = 0${en == null ? '' : ' AND en = ?'}''',
      [now, now, ownerId, if (en != null) _wordKey(en)],
    );
  }

  /// 游客有效收藏归入账号；同词冲突按更新时间，游客删除不删除账号收藏。
  /// 同一事务内移除游客副本，重复合并不会重复添加，也不会流入下一个账号。
  Future<void> mergeGuestWordFavorites({
    required String guestOwnerId,
    required String userOwnerId,
  }) async {
    if (guestOwnerId.trim().isEmpty ||
        userOwnerId.trim().isEmpty ||
        guestOwnerId == userOwnerId) {
      throw ArgumentError('游客和账号必须是两个有效且不同的 ownerId');
    }
    final db = await _database;
    await db.transaction((txn) async {
      final guests = await txn.query(
        'word_favorites',
        where: 'owner_id = ? AND is_deleted = 0',
        whereArgs: [guestOwnerId],
      );
      for (final guest in guests) {
        final args = [userOwnerId, guest['en']];
        final rows = await txn.query(
          'word_favorites',
          where: 'owner_id = ? AND en = ?',
          whereArgs: args,
        );
        final old = rows.isEmpty ? null : rows.single;
        if (old != null &&
            (old['updated_at'] as int) >= (guest['updated_at'] as int)) {
          continue;
        }
        final now = DateTime.now().toUtc().microsecondsSinceEpoch;
        final latest = old == null
            ? guest['updated_at'] as int
            : max(old['updated_at'] as int, guest['updated_at'] as int);
        final values = Map<String, Object?>.of(guest)
          ..['owner_id'] = userOwnerId
          ..['sync_status'] = 'pending'
          ..['updated_at'] = max(now, latest + 1)
          ..['revision'] = old == null ? 1 : (old['revision'] as int) + 1;
        if (old == null) {
          await txn.insert('word_favorites', values);
        } else {
          await txn.update(
            'word_favorites',
            values,
            where: 'owner_id = ? AND en = ?',
            whereArgs: args,
          );
        }
      }
      await txn.delete(
        'word_favorites',
        where: 'owner_id = ?',
        whereArgs: [guestOwnerId],
      );
    });
  }

  /// 上传成功仅确认对应版本，避免覆盖上传期间发生的新操作。
  Future<void> markWordFavoriteSynced({
    required String ownerId,
    required String en,
    required int revision,
  }) async {
    final db = await _database;
    await db.update(
      'word_favorites',
      {'sync_status': 'synced'},
      where: 'owner_id = ? AND en = ? AND revision = ?',
      whereArgs: [ownerId, _wordKey(en), revision],
    );
  }

  static WordFavoriteModel _wordFavoriteFromMap(Map<String, Object?> row) =>
      WordFavoriteModel(
        ownerId: row['owner_id'] as String,
        articleId: row['article_id'] as String?,
        paragraphIndex: row['paragraph_index'] as int?,
        word: WordTranslation.fromJson(
          jsonDecode(row['word_json'] as String) as Map<String, dynamic>,
        ),
        createdAt: DateTime.fromMicrosecondsSinceEpoch(
          row['created_at'] as int,
          isUtc: true,
        ),
        updatedAt: DateTime.fromMicrosecondsSinceEpoch(
          row['updated_at'] as int,
          isUtc: true,
        ),
        isDeleted: row['is_deleted'] == 1,
        syncStatus: WordFavoriteSyncStatus.values.byName(
          row['sync_status'] as String,
        ),
        revision: row['revision'] as int,
      );

  static Future<void> _createUsers(Database db) async {
    await db.execute('''CREATE TABLE users (
      user_id TEXT NOT NULL PRIMARY KEY,
      email TEXT NOT NULL UNIQUE COLLATE NOCASE,
      user_name TEXT NOT NULL,
      is_verified INTEGER NOT NULL DEFAULT 0 CHECK(is_verified IN (0, 1)),
      password_hash TEXT NOT NULL,
      password_salt TEXT NOT NULL,
      password_iterations INTEGER NOT NULL CHECK(password_iterations > 0),
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      last_login_at INTEGER
    )''');
  }

  static String _normalizeEmail(String email) => email.trim().toLowerCase();

  static List<int> _randomBytes(int length) {
    final random = Random.secure();
    return List.generate(length, (_) => random.nextInt(256));
  }

  static Future<List<int>> _passwordHash(
    String password,
    List<int> salt,
    int iterations,
  ) async {
    final key = await Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: 256,
    ).deriveKey(secretKey: SecretKey(utf8.encode(password)), nonce: salt);
    return key.extractBytes();
  }

  /// Mock 邮箱注册，不自动登录，也不签发 Token。
  Future<UserModel> registerUser({
    required String email,
    required String password,
    required String userName,
  }) async {
    final normalized = _normalizeEmail(email);
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(normalized)) {
      throw ArgumentError('请输入有效邮箱');
    }
    if (password.length < 8) throw ArgumentError('密码至少需要 8 个字符');
    if (userName.trim().isEmpty) throw ArgumentError('用户名不能为空');
    final salt = _randomBytes(16);
    const iterations = 100000;
    final hash = await _passwordHash(password, salt, iterations);
    final now = DateTime.now().toUtc().microsecondsSinceEpoch;
    final row = <String, Object?>{
      'user_id': 'user:${base64UrlEncode(_randomBytes(16))}',
      'email': normalized,
      'user_name': userName.trim(),
      'is_verified': 0,
      'password_hash': base64Encode(hash),
      'password_salt': base64Encode(salt),
      'password_iterations': iterations,
      'created_at': now,
      'updated_at': now,
      'last_login_at': null,
    };
    final db = await _database;
    try {
      await db.insert('users', row);
    } on DatabaseException catch (error) {
      if (error.isUniqueConstraintError()) throw StateError('该邮箱已注册');
      rethrow;
    }
    return _userFromMap(row);
  }

  /// 校验账号密码，成功只返回资料，不修改客户端登录态、不下发 Token。
  Future<UserModel> loginUser({
    required String email,
    required String password,
  }) async {
    final db = await _database;
    final rows = await db.query(
      'users',
      where: 'email = ?',
      whereArgs: [_normalizeEmail(email)],
      limit: 1,
    );
    if (rows.isEmpty) throw StateError('邮箱或密码错误');
    final row = Map<String, Object?>.of(rows.single);
    final actual = await _passwordHash(
      password,
      base64Decode(row['password_salt'] as String),
      row['password_iterations'] as int,
    );
    final expected = base64Decode(row['password_hash'] as String);
    var difference = actual.length ^ expected.length;
    for (var i = 0; i < actual.length && i < expected.length; i++) {
      difference |= actual[i] ^ expected[i];
    }
    if (difference != 0) throw StateError('邮箱或密码错误');
    final now = DateTime.now().toUtc().microsecondsSinceEpoch;
    await db.update(
      'users',
      {'last_login_at': now},
      where: 'user_id = ?',
      whereArgs: [row['user_id']],
    );
    row['last_login_at'] = now;
    return _userFromMap(row);
  }

  Future<UserModel?> getUserByEmail(String email) async {
    final db = await _database;
    final rows = await db.query(
      'users',
      where: 'email = ?',
      whereArgs: [_normalizeEmail(email)],
      limit: 1,
    );
    return rows.isEmpty ? null : _userFromMap(rows.single);
  }

  Future<UserModel?> getUserById(String userId) async {
    final db = await _database;
    final rows = await db.query(
      'users',
      where: 'user_id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    return rows.isEmpty ? null : _userFromMap(rows.single);
  }

  static UserModel _userFromMap(Map<String, Object?> row) => UserModel(
    userId: row['user_id'] as String,
    userName: row['user_name'] as String,
    email: row['email'] as String,
    varified: row['is_verified'] == 1,
    createdAt: DateTime.fromMicrosecondsSinceEpoch(
      row['created_at'] as int,
      isUtc: true,
    ),
    updatedAt: DateTime.fromMicrosecondsSinceEpoch(
      row['updated_at'] as int,
      isUtc: true,
    ),
    lastLoginAt: row['last_login_at'] == null
        ? null
        : DateTime.fromMicrosecondsSinceEpoch(
            row['last_login_at'] as int,
            isUtc: true,
          ),
  );

  /// 文章缓存由本机共享，收藏关系按 owner_id 隔离。
  /// 时间字段统一存 UTC 微秒，与阅读记录表保持一致。
  Future<void> addArticleFavorite({
    required String ownerId,
    required ArticleModel article,
  }) async {
    if (ownerId.trim().isEmpty || article.id.trim().isEmpty) {
      throw ArgumentError('ownerId 和 articleId 不能为空');
    }
    final db = await _database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'article_favorites',
        where: 'owner_id = ? AND article_id = ?',
        whereArgs: [ownerId, article.id],
      );
      if (rows.isNotEmpty && rows.single['is_deleted'] == 0) return;
      final now = DateTime.now().toUtc().microsecondsSinceEpoch;
      final cache = <String, Object?>{
        'article_id': article.id,
        'category': article.category,
        'level': article.level,
        'title': article.title,
        'content': article.content,
        'source': article.from,
        'total_words': article.totalWords,
        'poster_landscape': article.posterLandscape,
        'poster_portrait': article.posterPortait,
        'cached_at': now,
        'updated_at': now,
      };
      final changed = await txn.update(
        'articles',
        cache,
        where: 'article_id = ?',
        whereArgs: [article.id],
      );
      if (changed == 0) await txn.insert('articles', cache);
      final old = rows.isEmpty ? null : rows.single;
      final updated = old == null
          ? now
          : max(now, (old['updated_at'] as int) + 1);
      final values = <String, Object?>{
        'owner_id': ownerId,
        'article_id': article.id,
        'created_at': updated,
        'updated_at': updated,
        'is_deleted': 0,
        'sync_status': 'pending',
        'revision': old == null ? 1 : (old['revision'] as int) + 1,
      };
      if (old == null) {
        await txn.insert('article_favorites', values);
      } else {
        await txn.update(
          'article_favorites',
          values,
          where: 'owner_id = ? AND article_id = ?',
          whereArgs: [ownerId, article.id],
        );
      }
    });
  }

  Future<void> deleteArticleFavorite(
    String articleId, {
    required String ownerId,
  }) async {
    final db = await _database;
    final now = DateTime.now().toUtc().microsecondsSinceEpoch;
    await db.rawUpdate(
      '''UPDATE article_favorites SET is_deleted = 1, sync_status = 'pending',
      revision = revision + 1,
      updated_at = CASE WHEN updated_at >= ? THEN updated_at + 1 ELSE ? END
      WHERE owner_id = ? AND article_id = ? AND is_deleted = 0''',
      [now, now, ownerId, articleId],
    );
  }

  /// 阅读记录使用文章缓存，保留内容供离线历史页打开。
  Future<void> cacheArticle(ArticleModel article) async {
    final db = await _database;
    final now = DateTime.now().toUtc().microsecondsSinceEpoch;
    final values = <String, Object?>{
      'article_id': article.id,
      'category': article.category,
      'level': article.level,
      'title': article.title,
      'content': article.content,
      'source': article.from,
      'total_words': article.totalWords,
      'poster_landscape': article.posterLandscape,
      'poster_portrait': article.posterPortait,
      'cached_at': now,
      'updated_at': now,
    };
    await db.transaction((txn) async {
      final changed = await txn.update(
        'articles',
        values,
        where: 'article_id = ?',
        whereArgs: [article.id],
      );
      if (changed == 0) await txn.insert('articles', values);
    });
  }

  Future<List<ArticleModel>> getReadingHistoryArticles({
    required String ownerId,
  }) async {
    final db = await _database;
    final rows = await db.rawQuery(
      '''SELECT a.* FROM articles a JOIN reading_records r
      ON a.article_id = r.article_id
      WHERE r.owner_id = ? AND r.is_deleted = 0
      ORDER BY r.last_read_at DESC, r.article_id ASC''',
      [ownerId],
    );
    return rows
        .map(
          (row) => ArticleModel(
            row['article_id'] as String,
            row['category'] as String,
            row['level'] as String,
            row['title'] as String,
            row['content'] as String,
            row['source'] as String?,
            row['total_words'] as int,
            row['poster_landscape'] as String,
            row['poster_portrait'] as String,
          ),
        )
        .toList();
  }

  /// 一次关联查询供收藏页展示及首页批量确定收藏状态。
  Future<List<ArticleModel>> getFavoriteArticles({
    required String ownerId,
  }) async {
    final db = await _database;
    final rows = await db.rawQuery(
      '''SELECT a.* FROM articles a
      JOIN article_favorites f ON a.article_id = f.article_id
      WHERE f.owner_id = ? AND f.is_deleted = 0
      ORDER BY f.created_at DESC, f.article_id ASC''',
      [ownerId],
    );
    return rows
        .map(
          (row) => ArticleModel(
            row['article_id'] as String,
            row['category'] as String,
            row['level'] as String,
            row['title'] as String,
            row['content'] as String,
            row['source'] as String?,
            row['total_words'] as int,
            row['poster_landscape'] as String,
            row['poster_portrait'] as String,
          ),
        )
        .toList();
  }

  Future<void> mergeGuestArticleFavorites({
    required String guestOwnerId,
    required String userOwnerId,
  }) async {
    if (guestOwnerId.trim().isEmpty ||
        userOwnerId.trim().isEmpty ||
        guestOwnerId == userOwnerId) {
      throw ArgumentError('游客和用户 ID 无效');
    }
    final db = await _database;
    await db.transaction((txn) async {
      final guests = await txn.query(
        'article_favorites',
        where: 'owner_id = ? AND is_deleted = 0',
        whereArgs: [guestOwnerId],
      );
      for (final guest in guests) {
        final args = [userOwnerId, guest['article_id']];
        final rows = await txn.query(
          'article_favorites',
          where: 'owner_id = ? AND article_id = ?',
          whereArgs: args,
        );
        final old = rows.isEmpty ? null : rows.single;
        if (old != null &&
            (old['updated_at'] as int) >= (guest['updated_at'] as int)) {
          continue;
        }
        final values = Map<String, Object?>.of(guest)
          ..['owner_id'] = userOwnerId
          ..['sync_status'] = 'pending'
          ..['updated_at'] = max(
            DateTime.now().toUtc().microsecondsSinceEpoch,
            (guest['updated_at'] as int) + 1,
          )
          ..['revision'] = old == null ? 1 : (old['revision'] as int) + 1;
        if (old == null) {
          await txn.insert('article_favorites', values);
        } else {
          await txn.update(
            'article_favorites',
            values,
            where: 'owner_id = ? AND article_id = ?',
            whereArgs: args,
          );
        }
      }
      await txn.delete(
        'article_favorites',
        where: 'owner_id = ?',
        whereArgs: [guestOwnerId],
      );
    });
  }

  static Future<void> _createArticleCacheAndFavorites(Database db) async {
    await db.execute('''CREATE TABLE articles (
      article_id TEXT NOT NULL PRIMARY KEY CHECK(length(trim(article_id)) > 0),
      category TEXT NOT NULL,
      level TEXT NOT NULL,
      title TEXT NOT NULL,
      content TEXT NOT NULL,
      source TEXT,
      total_words INTEGER NOT NULL CHECK(total_words >= 0),
      poster_landscape TEXT NOT NULL,
      poster_portrait TEXT NOT NULL,
      cached_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL
    )''');
    await db.execute(
      'CREATE INDEX articles_category_level ON articles(level, category)',
    );
    await db.execute('CREATE INDEX articles_cache_age ON articles(cached_at)');

    await db.execute('''CREATE TABLE article_favorites (
      owner_id TEXT NOT NULL CHECK(length(trim(owner_id)) > 0),
      article_id TEXT NOT NULL,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      is_deleted INTEGER NOT NULL DEFAULT 0 CHECK(is_deleted IN (0, 1)),
      sync_status TEXT NOT NULL DEFAULT 'pending' CHECK(sync_status IN ('pending', 'synced')),
      revision INTEGER NOT NULL DEFAULT 1 CHECK(revision >= 1),
      PRIMARY KEY(owner_id, article_id),
      FOREIGN KEY(article_id) REFERENCES articles(article_id) ON DELETE RESTRICT
    )''');
    await db.execute(
      'CREATE INDEX article_favorites_list ON article_favorites(owner_id, is_deleted, created_at DESC)',
    );
    await db.execute(
      'CREATE INDEX article_favorites_sync ON article_favorites(owner_id, sync_status, updated_at)',
    );
    await db.execute(
      'CREATE INDEX article_favorites_cleanup ON article_favorites(is_deleted, updated_at)',
    );
    await db.execute(
      'CREATE INDEX article_favorites_article ON article_favorites(article_id)',
    );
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
        columns: ['updated_at', 'has_finished', 'is_deleted'],
        where: 'owner_id = ? AND article_id = ?',
        whereArgs: [record.ownerId, record.articleId],
      );
      if (existing.isEmpty) {
        await txn.insert(_table, values);
        return;
      }
      final old = existing.single;
      if ((values['updated_at'] as int) <= (old['updated_at'] as int)) return;
      // 最近位置和 progress 使用本次值；已读完状态继续保留。
      if (old['is_deleted'] == 0 && !record.isDeleted) {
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
    'progress': record.progress,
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
        progress: (row['progress'] as num).toDouble(),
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
