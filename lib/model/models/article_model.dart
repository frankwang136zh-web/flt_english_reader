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

  /// 阅读恢复和收藏来源共用从 0 开始的段落索引。
  List<String> get paragraphs => content
      .split(RegExp(r'(?:\r?\n)+|/n'))
      .where((paragraph) => paragraph.trim().isNotEmpty)
      .toList();

  Map<String, dynamic> toJson() => {
    'id': id,
    'category': category,
    'level': level,
    'title': title,
    'content': content,
    'from': from,
    'total_words': totalWords,
    'poster_landscape': posterLandscape,
    'poster_portrait': posterPortait,
  };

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
