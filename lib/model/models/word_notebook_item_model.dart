import 'package:flutter_english_reader/model/models/article_model.dart';
import 'package:flutter_english_reader/model/models/word_favorite_model.dart';

/// 收藏释义与离线文章拼装的生词本展示数据。
class WordNotebookItemModel {
  final WordFavoriteModel favorite;
  final ArticleModel? article;

  const WordNotebookItemModel({required this.favorite, this.article});

  String? get paragraph {
    final index = favorite.paragraphIndex;
    final paragraphs = article?.paragraphs;
    if (index == null ||
        paragraphs == null ||
        index < 0 ||
        index >= paragraphs.length) {
      return null;
    }
    return paragraphs[index];
  }
}
