class ArticleModel {
  final String id;
  final String category;
  final String level;
  final String title;
  final String content;
  final String? from;
  final int totalWords;
  final String posterLandscape;
  final String posterPortait;

  ArticleModel(
    this.id,
    this.category,
    this.level,
    this.title,
    this.content,
    this.from,
    this.totalWords,
    this.posterLandscape,
    this.posterPortait,
  );
  factory ArticleModel.fromJson(Map<String, dynamic> json) {
    return ArticleModel(
      json['id'] as String,
      json['category'] as String,
      json['level'] as String,
      json['title'] as String,
      json['content'] as String,
      json['from'] as String?,
      (json['total_words'] as num).toInt(),
      json['poster_landscape'] as String,
      json['poster_portrait'] as String,
    );
  }
}
