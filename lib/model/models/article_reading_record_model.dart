/// 阅读记录的同步状态。
enum ReadingSyncStatus { pending, synced }

/// 用户或本机游客的文章阅读记录。
/// ownerId 与 articleId 共同标识一条记录。
class ArticleReadingRecordModel {
  /// 所属用户或本机游客的标识。
  final String ownerId;

  /// 文章 ID。
  final String articleId;

  /// 最近阅读段落的索引，从 0 开始。
  final int paragraphIndex;

  /// 段落内字符偏移，从 0 开始。
  final int characterOffset;

  /// 最远阅读进度，范围 0 到 1。
  final double maxProgress;

  /// 是否已读完。
  final bool hasFinished;

  /// 最近阅读时间。
  final DateTime lastReadAt;

  /// 最近修改时间。
  final DateTime updatedAt;

  /// 软删除标记，保留记录以供同步和后续清理。
  final bool isDeleted;

  /// 待同步或已同步。
  final ReadingSyncStatus syncStatus;

  const ArticleReadingRecordModel({
    required this.ownerId,
    required this.articleId,
    this.paragraphIndex = 0,
    this.characterOffset = 0,
    this.maxProgress = 0,
    this.hasFinished = false,
    required this.lastReadAt,
    required this.updatedAt,
    this.syncStatus = ReadingSyncStatus.pending,
    this.isDeleted = false,
  }) : assert(paragraphIndex >= 0),
       assert(characterOffset >= 0),
       assert(maxProgress >= 0 && maxProgress <= 1);
}
