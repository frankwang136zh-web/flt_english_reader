import 'package:flutter_english_reader/model/models/article_model.dart';
import 'dart:async';

import 'package:flutter_english_reader/model/models/article_reading_record_model.dart';
import 'package:flutter_english_reader/services/db_manager.dart';
import 'package:flutter_english_reader/utils/common_storage.dart';

/// 一个实例固定维护一个账号的一篇文章；切换文章或账号应创建新实例。
/// updatePosition 只更新内存，save/定时器/完成条件才写 SQL。
class ArticleReadingProgressReporter {
  ArticleReadingProgressReporter({
    required this.articleId,
    this.article,
    String? ownerId,
    DBManager? database,
    this.onSample,
    this.onSaved,
    ArticleReadingRecordModel? initialRecord,
    this.onError,
    this.saveInterval = const Duration(seconds: 10),
    this.minimumReadingTime = const Duration(seconds: 30),
  }) : ownerId = ownerId ?? CommonStorage.getInstance().currentOwnerId(),
       _database = database ?? DBManager.instance {
    if ((article != null && article!.id != articleId) ||
        articleId.trim().isEmpty ||
        this.ownerId.trim().isEmpty ||
        saveInterval <= Duration.zero ||
        minimumReadingTime < Duration.zero) {
      throw ArgumentError('文章、用户标识或计时配置无效');
    }
    if (initialRecord != null &&
        initialRecord.ownerId == this.ownerId &&
        initialRecord.articleId == articleId) {
      _lastVersion = initialRecord.updatedAt.microsecondsSinceEpoch;
      _finished = !initialRecord.isDeleted && initialRecord.hasFinished;
      _hasExistingRecord = !initialRecord.isDeleted;
    }
    _ready = _loadPrevious();
  }

  final String articleId;
  final ArticleModel? article;
  bool _articleCached = false;
  final String ownerId;
  final DBManager _database;
  final void Function()? onSample;
  final void Function(ArticleReadingRecordModel)? onSaved;
  final void Function(Object, StackTrace)? onError;
  final Duration saveInterval;
  final Duration minimumReadingTime;
  final Stopwatch _visibleTime = Stopwatch();
  late final Future<void> _ready;
  Future<void> _writes = Future.value();
  Timer? _saveTimer;
  Timer? _finishTimer;
  bool _active = false;
  bool _closed = false;
  bool _hasPosition = false;
  bool _hasExistingRecord = false;
  bool _hasUserScrolled = false;
  bool _finished = false;
  bool _quizCompleted = false;
  double _progress = 0;
  int _paragraphIndex = 0;
  int _lastVersion = 0;

  Duration get visibleReadingTime => _visibleTime.elapsed;

  Future<void> _loadPrevious() async {
    try {
      final previous = await _database.getReadingRecord(
        articleId,
        ownerId: ownerId,
        includeDeleted: true,
      );
      if (previous != null &&
          previous.updatedAt.microsecondsSinceEpoch >= _lastVersion) {
        _lastVersion = previous.updatedAt.microsecondsSinceEpoch;
        _hasExistingRecord = !previous.isDeleted;
        if (!previous.isDeleted) _finished = previous.hasFinished;
      }
    } catch (error, stack) {
      onError?.call(error, stack);
    }
  }

  void updatePosition({required double progress, required int paragraphIndex}) {
    if (_closed) return;
    if (!progress.isFinite || paragraphIndex < 0) throw ArgumentError('阅读位置无效');
    _progress = progress.clamp(0.0, 1.0);
    _paragraphIndex = paragraphIndex;
    _hasPosition = true;
  }

  /// 只由用户实际滚动解锁；程序恢复段落、布局变化不算滚动阅读。
  void markUserScrolled() {
    if (!_closed) _hasUserScrolled = true;
  }

  void setActive(bool active) {
    if (_closed || active == _active) return;
    if (!active) {
      onSample?.call();
      _visibleTime.stop();
      _saveTimer?.cancel();
      _finishTimer?.cancel();
      _active = false;
      _saveQuietly();
      return;
    }
    _active = true;
    _visibleTime.start();
    _saveTimer = Timer.periodic(saveInterval, (_) {
      onSample?.call();
      _saveQuietly();
    });
    final remaining = minimumReadingTime - _visibleTime.elapsed;
    if (remaining > Duration.zero) {
      // 向上留出一个计时精度单位，避免临界时刻略早于 minimumReadingTime。
      _finishTimer = Timer(remaining + const Duration(milliseconds: 1), () {
        onSample?.call();
        if (_hasPosition && _progress >= 1) _saveQuietly();
      });
    } else if (_hasPosition && _progress >= 1) {
      _saveQuietly();
    }
  }

  /// 达到 100% 且提交过测验即可读完，不要求答对。
  Future<void> markQuizCompleted() {
    if (_closed) return Future.value();
    _quizCompleted = true;
    onSample?.call();
    return _hasPosition && _progress >= 1 ? save() : Future.value();
  }

  Future<void> save() {
    if (_closed || !_hasPosition) return Future.value();
    final hasUserScrolled = _hasUserScrolled;
    final progress = _progress;
    final paragraphIndex = _paragraphIndex;
    final readAt = DateTime.now().toUtc();
    final qualifies =
        progress >= 1 &&
        (_quizCompleted || _visibleTime.elapsed >= minimumReadingTime);
    final write = _writes.catchError((Object _, StackTrace _) {}).then((
      _,
    ) async {
      await _ready;
      // 等查询完成后再判断，防止页面比 SQL 查询更早触发初始保存。
      // 使用采样时的滚动状态，不能让滚动前排队的旧位置在解锁后写入。
      if (_hasExistingRecord && !hasUserScrolled) return;
      final now = DateTime.now().toUtc().microsecondsSinceEpoch;
      final version = now > _lastVersion ? now : _lastVersion + 1;
      final finished = _finished || qualifies;
      final record = ArticleReadingRecordModel(
        ownerId: ownerId,
        articleId: articleId,
        paragraphIndex: paragraphIndex,
        progress: progress,
        hasFinished: finished,
        lastReadAt: readAt,
        updatedAt: DateTime.fromMicrosecondsSinceEpoch(version, isUtc: true),
      );
      if (!_articleCached && article != null) {
        await _database.cacheArticle(article!);
        _articleCached = true;
      }
      await _database.insertReadingRecord(record);
      _lastVersion = version;
      _finished = finished;
      onSaved?.call(record);
    });
    // 队列自身处理错误，调用方仍可 await write 获知本次写入失败。
    _writes = write.catchError((Object _, StackTrace _) {});
    return write;
  }

  void _saveQuietly() {
    unawaited(
      save().catchError((Object error, StackTrace stack) {
        onError?.call(error, stack);
      }),
    );
  }

  /// 停止计时并等待最后一笔 SQL 写入；重复关闭不再新增记录。
  Future<void> dispose() {
    if (_closed) return _writes;
    _visibleTime.stop();
    _saveTimer?.cancel();
    _finishTimer?.cancel();
    final lastSave = save();
    _closed = true;
    _active = false;
    return lastSave;
  }
}
