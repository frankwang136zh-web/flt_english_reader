import 'package:flutter_english_reader/model/models/article_model.dart';
import 'package:flutter_english_reader/services/db_manager.dart';
import 'package:flutter_english_reader/utils/common_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final currentOwnerProvider = Provider<String>((ref) {
  final storage = CommonStorage.getInstance();
  void changed() => ref.invalidateSelf();
  storage.ownerChanges.addListener(changed);
  ref.onDispose(() => storage.ownerChanges.removeListener(changed));
  return storage.currentOwnerId();
});

final articleFavoritesDatabaseProvider = Provider<DBManager>(
  (ref) => DBManager.instance,
);
final articleFavoritesProvider =
    StateNotifierProvider<
      ArticleFavoritesNotifier,
      AsyncValue<List<ArticleModel>>
    >((ref) {
      return ArticleFavoritesNotifier(
        ref.watch(articleFavoritesDatabaseProvider),
        ref.watch(currentOwnerProvider),
      );
    });

class ArticleFavoritesNotifier
    extends StateNotifier<AsyncValue<List<ArticleModel>>> {
  ArticleFavoritesNotifier(this._db, this.ownerId)
    : super(const AsyncLoading()) {
    reload();
  }
  final DBManager _db;
  final String ownerId;
  final Set<String> _busy = {};
  int _version = 0;
  List<ArticleModel> _articles = [];

  Future<void> reload() async {
    final version = ++_version;
    try {
      final rows = await _db.getFavoriteArticles(ownerId: ownerId);
      if (mounted && version == _version) {
        _articles = rows;
        state = AsyncData(rows);
      }
    } catch (error, stack) {
      if (mounted && version == _version) state = AsyncError(error, stack);
    }
  }

  Future<bool?> toggle(ArticleModel article) async {
    if (!_busy.add(article.id)) return null;
    try {
      if (state is! AsyncData<List<ArticleModel>>) {
        await reload();
        if (!mounted || state is! AsyncData<List<ArticleModel>>) {
          throw StateError('收藏数据加载失败');
        }
      }
      final existed = _articles.any((item) => item.id == article.id);
      if (existed) {
        await _db.deleteArticleFavorite(article.id, ownerId: ownerId);
      } else {
        await _db.addArticleFavorite(ownerId: ownerId, article: article);
      }
      if (!mounted) return null;
      if (mounted) {
        ++_version; // 丢弃操作前发起的旧查询结果。
        final list = [..._articles]
          ..removeWhere((item) => item.id == article.id);
        if (!existed) list.insert(0, article);
        _articles = list;
        state = AsyncData(list);
      }
      return !existed;
    } finally {
      _busy.remove(article.id);
    }
  }
}
