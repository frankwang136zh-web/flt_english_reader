import 'package:flutter_english_reader/services/deepseek_service.dart';

enum WordFavoriteSyncStatus { pending, synced }

/// 用户的单词收藏，释义与本地词典及 DeepSeek 返回格式一致。
class WordFavoriteModel {
  final String ownerId;

  /// 旧版本收藏来源未知，迁移后允许为空。
  final String? articleId;
  final int? paragraphIndex;
  final WordTranslation word;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isDeleted;
  final WordFavoriteSyncStatus syncStatus;
  final int revision;

  String get en => word.en;

  const WordFavoriteModel({
    required this.ownerId,
    this.articleId,
    this.paragraphIndex,
    required this.word,
    required this.createdAt,
    required this.updatedAt,
    this.isDeleted = false,
    this.syncStatus = WordFavoriteSyncStatus.pending,
    this.revision = 1,
  });
}
