import 'package:flutter_english_reader/model/models/article_model.dart';
import 'package:flutter_english_reader/model/models/article_reading_record_model.dart';

class HomeArticleDisplayItem {
  ArticleReadingRecordModel? recordModel; // 阅读进度
  ArticleModel articleInfo;
  final bool isFavorite;

  HomeArticleDisplayItem({
    this.recordModel,
    this.isFavorite = false,
    required this.articleInfo,
  });
}
