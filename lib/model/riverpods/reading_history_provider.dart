import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_english_reader/model/models/article_model.dart';
import 'package:flutter_english_reader/model/models/home_list_article_display_model.dart';
import 'package:flutter_english_reader/model/riverpods/article_favorites_provider.dart';
import 'package:flutter_english_reader/model/riverpods/reading_progress_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 正文只在账号或文章集合改变时重新查询；进度保存不会重载正文。
final readingHistoryArticlesProvider =
    FutureProvider<Map<String, ArticleModel>>((ref) async {
      final ownerId = ref.watch(currentOwnerProvider);
      final database = ref.watch(readingProgressDatabaseProvider);
      final idsJson = ref.watch(
        readingRecordsProvider.select((state) {
          final ids = state.asData?.value.keys.toList() ?? <String>[];
          ids.sort();
          return jsonEncode(ids);
        }),
      );
      final ids = (jsonDecode(idsJson) as List).cast<String>();
      if (ids.isEmpty) return {};
      final cached = await database.getReadingHistoryArticles(ownerId: ownerId);
      final articles = {for (final article in cached) article.id: article};
      final missing = ids.toSet()..removeAll(articles.keys);
      // 兼容此前只有阅读记录、尚未缓存正文的本地种子文章。
      if (missing.isNotEmpty) {
        for (final level in ['a1', 'a2', 'b1', 'b2', 'c1', 'c2']) {
          final source = await rootBundle.loadString(
            'assets/files/articles/${level}_article.json',
          );
          for (final json
              in (jsonDecode(source) as List).cast<Map<String, dynamic>>()) {
            if (!missing.contains(json['id'])) continue;
            final article = ArticleModel.fromJson(json);
            await database.cacheArticle(article);
            articles[article.id] = article;
            missing.remove(article.id);
          }
          if (missing.isEmpty) break;
        }
      }
      return articles;
    });

/// 进度和排序同步更新，保留已载入正文及卡片状态。
final readingHistoryProvider =
    Provider<AsyncValue<List<HomeArticleDisplayItem>>>((ref) {
      final recordsState = ref.watch(readingRecordsProvider);
      final articlesState = ref.watch(readingHistoryArticlesProvider);
      return recordsState.when(
        loading: () => const AsyncLoading(),
        error: (error, stack) => AsyncError(error, stack),
        data: (records) => articlesState.whenData((articles) {
          final sorted =
              records.values
                  .where((record) => articles.containsKey(record.articleId))
                  .toList()
                ..sort((a, b) {
                  final time = b.lastReadAt.compareTo(a.lastReadAt);
                  return time == 0 ? a.articleId.compareTo(b.articleId) : time;
                });
          return sorted
              .map(
                (record) => HomeArticleDisplayItem(
                  articleInfo: articles[record.articleId]!,
                  recordModel: record,
                ),
              )
              .toList();
        }),
      );
    });
