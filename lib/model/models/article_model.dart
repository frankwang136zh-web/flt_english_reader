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
}