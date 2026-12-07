import 'package:flutter_english_reader/model/models/article_reading_record_model.dart';
import 'package:flutter_english_reader/model/riverpods/article_favorites_provider.dart';
import 'package:flutter_english_reader/services/db_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final readingProgressDatabaseProvider = Provider<DBManager>(
  (ref) => DBManager.instance,
);

/// 当前用户的阅读记录统一批量载入，列表和详情共用，按文章 ID 查找。
final readingRecordsProvider =
    StateNotifierProvider<
      ReadingRecordsNotifier,
      AsyncValue<Map<String, ArticleReadingRecordModel>>
    >((ref) {
      return ReadingRecordsNotifier(
        ref.watch(readingProgressDatabaseProvider),
        ref.watch(currentOwnerProvider),
      );
    });

class ReadingRecordsNotifier
    extends StateNotifier<AsyncValue<Map<String, ArticleReadingRecordModel>>> {
  ReadingRecordsNotifier(this._db, this.ownerId) : super(const AsyncLoading()) {
    reload();
  }

  final DBManager _db;
  final String ownerId;
  Map<String, ArticleReadingRecordModel> _records = {};
  int _request = 0;
  int _revision = 0;

  Future<void> reload() async {
    final request = ++_request;
    final revision = _revision;
    try {
      final rows = await _db.getAllReadingRecords(ownerId: ownerId);
      if (!mounted || request != _request) return;
      final records = {for (final row in rows) row.articleId: row};
      // 查询期间可能完成新的保存，不能用较旧的查询结果覆盖。
      if (revision != _revision) {
        for (final entry in _records.entries) {
          final old = records[entry.key];
          if (old == null || !old.updatedAt.isAfter(entry.value.updatedAt)) {
            records[entry.key] = entry.value;
          }
        }
      }
      _records = records;
      state = AsyncData(Map.unmodifiable(_records));
    } catch (error, stack) {
      if (mounted && request == _request && revision == _revision) {
        state = AsyncError(error, stack);
      }
    }
  }

  /// 仅在 SQL 保存成功后调用；忽略其他账号及过期的更新。
  void didSave(ArticleReadingRecordModel record) {
    if (!mounted || record.ownerId != ownerId) return;
    final previous = _records[record.articleId];
    if (previous != null && previous.updatedAt.isAfter(record.updatedAt)) {
      return;
    }
    ++_revision;
    _records = {..._records, record.articleId: record};
    state = AsyncData(Map.unmodifiable(_records));
  }
}
