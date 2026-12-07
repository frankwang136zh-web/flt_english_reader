import 'package:flutter_english_reader/services/network_service.dart';
import 'package:flutter_english_reader/model/riverpods/reading_progress_provider.dart';
import 'package:flutter_english_reader/model/riverpods/article_favorites_provider.dart';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_english_reader/model/models/article_model.dart';
import 'package:flutter_english_reader/utils/common_storage.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_english_reader/model/models/home_filter_model.dart';
import 'package:flutter_english_reader/model/models/home_list_article_display_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class HomeProvider {
  static final config = StateNotifierProvider<HomeStateNotifier, HomeState>(
    (ref) => HomeStateNotifier(HomeState.createDefault()),
  );

  /// 收藏状态批量载入后与首页文章拼装，不在每个列表条目里查询 SQL。
  static final displayCategoryList =
      Provider<List<HomeCategoryArticleListModel>>((ref) {
        final categories = ref.watch(config).categoryList;
        final favorites =
            ref.watch(articleFavoritesProvider).asData?.value ?? [];
        final records = ref.watch(readingRecordsProvider).asData?.value ?? {};
        final ids = favorites.map((article) => article.id).toSet();
        return categories
            .map(
              (category) => HomeCategoryArticleListModel(
                category: category.category,
                level: category.level,
                page: category.page,
                hasMore: category.hasMore,
                data: category.data
                    .map(
                      (item) => HomeArticleDisplayItem(
                        articleInfo: item.articleInfo,
                        recordModel: records[item.articleInfo.id],
                        isFavorite: ids.contains(item.articleInfo.id),
                      ),
                    )
                    .toList(),
              ),
            )
            .toList();
      });

  static final tabs = Provider<List<HomeFilterModel>>((ref) {
    return ref.watch(config).tabs;
  });
}

class HomeStateNotifier extends StateNotifier<HomeState> {
  HomeStateNotifier(super.state, {Future<bool> Function()? networkCheck})
    : _networkCheck = networkCheck ?? NetworkService.isConnected;
  final Future<bool> Function() _networkCheck;
  final Set<String> pendingCacheRefresh = {};

  String _cacheKey(String category) => 'home_articles_v1_$category';

  HomeCategoryArticleListModel? _readCache(String category) {
    try {
      final raw = CommonStorage.getInstance().get<String>(_cacheKey(category));
      if (raw == null) return null;
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return HomeCategoryArticleListModel(
        category: category,
        level: json['level'] as String,
        page: json['page'] as int,
        hasMore: json['hasMore'] as bool,
        updatedAt: DateTime.parse(json['updatedAt'] as String),
        data: (json['data'] as List)
            .map(
              (item) => HomeArticleDisplayItem(
                articleInfo: ArticleModel.fromJson(
                  Map<String, dynamic>.from(item),
                ),
                recordModel: null,
              ),
            )
            .toList(),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _cache(HomeCategoryArticleListModel result) async {
    final storage = await CommonStorage.preInit();
    await storage.prefs!.setString(
      _cacheKey(result.category),
      jsonEncode({
        'level': result.level,
        'page': result.page,
        'hasMore': result.hasMore,
        'updatedAt': result.updatedAt!.toIso8601String(),
        'data': result.data.map((item) => item.articleInfo.toJson()).toList(),
      }),
    );
  }

  Future<void> fetchAllTabs() async {
    state = state.copyWith(loading: true);
    //先去检查缓存，有缓存则直接先拿缓存内容
    await CommonStorage.preInit();
    if (!mounted) return;
    final tabs = [
      HomeFilterModel(name: "全部", id: "all"),
      HomeFilterModel(name: "科技", id: "tech"),
      HomeFilterModel(name: "商业", id: "business"),
      HomeFilterModel(name: "文化", id: "culture"),
      HomeFilterModel(name: "日常", id: "daily"),
    ];
    final cached = <HomeCategoryArticleListModel>[];
    for (final tab in tabs) {
      final item = categoryData(tab.id) ?? _readCache(tab.id);
      if (item != null) {
        cached.add(item);
        pendingCacheRefresh.add(tab.id);
      }
    }
    state = state.copyWith(tabs: tabs, loading: false, categoryList: cached);
  }

  HomeCategoryArticleListModel? categoryData(String category) {
    for (final item in state.categoryList) {
      if (item.category == category) return item;
    }
    return null;
  }

  final Map<String, Future<void>> _requests = {};

  /// page 从 0 开始；普通首次加载复用缓存，refresh 强制重取第一页。
  Future<void> fetchArticleList(
    String category, {
    int page = 0,
    bool refresh = false,
  }) async {
    final pending = _requests[category];
    if (pending != null) {
      await pending;
      if (!mounted) return;
      if (!refresh) return;
      return fetchArticleList(category, refresh: true);
    }
    final old = categoryData(category);
    if (!refresh && page == 0 && old != null) return;
    if (!refresh && page > 0 && (old == null || !old.hasMore)) return;
    final level = CommonStorage.getInstance().currentArticleLevel();
    // 旧难度列表必须通过可见的下拉刷新更新，不允许加载更多混入新难度。
    if (!refresh && old != null && old.level != level) return;
    final nextPage = refresh ? 0 : page;
    if (nextPage < 0 || nextPage > 1) return;
    if (nextPage > 0 && nextPage != old!.page + 1) return;
    final request = _loadArticleList(category, level, nextPage);
    _requests[category] = request;
    try {
      await request;
    } finally {
      _requests.remove(category);
    }
  }

  Future<void> _loadArticleList(String category, String level, int page) async {
    state = state.copyWith(
      loadingCategories: {...state.loadingCategories, category},
    );
    try {
      if (!await _networkCheck()) throw NetworkDisconnectedException();
      if (!mounted) return;
      final source = await rootBundle.loadString(
        'assets/files/articles/${level.toLowerCase()}_article.json',
      );
      final matches = (jsonDecode(source) as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .where((item) => category == 'all' || item['category'] == category)
          .take(10)
          .toList();
      final items = matches
          .skip(page * 5)
          .take(5)
          .map(ArticleModel.fromJson)
          .map(
            (article) =>
                HomeArticleDisplayItem(recordModel: null, articleInfo: article),
          )
          .toList();
      if (!mounted) return;
      final old = categoryData(category);
      final result = HomeCategoryArticleListModel(
        category: category,
        updatedAt: page == 0 ? DateTime.now() : old?.updatedAt,
        level: level,
        page: page,
        hasMore: page < 1 && matches.length > (page + 1) * 5,
        data: page == 0 ? items : [...old!.data, ...items],
      );
      final list = List<HomeCategoryArticleListModel>.of(state.categoryList);
      final index = list.indexWhere((item) => item.category == category);
      if (index < 0) {
        list.add(result);
      } else {
        list[index] = result;
      }
      // 模拟数据加载期间也可能断网，提交缓存和成功时间前再次确认。
      if (!await _networkCheck()) throw NetworkDisconnectedException();
      if (!mounted) return;
      await _cache(result);
      if (!mounted) return;
      state = state.copyWith(categoryList: list);
    } finally {
      if (mounted) {
        state = state.copyWith(
          loadingCategories: {...state.loadingCategories}..remove(category),
        );
      }
    }
  }
}

class HomeState extends Equatable {
  /// tabs 加载状态，与各分类文章的加载分开。
  final bool loading;
  final Set<String> loadingCategories;
  final List<HomeFilterModel> tabs;
  final List<HomeCategoryArticleListModel> categoryList;

  const HomeState(
    this.loading,
    this.tabs,
    this.categoryList, {
    this.loadingCategories = const {},
  });

  factory HomeState.createDefault() => HomeState(false, [], []);

  HomeState copyWith({
    bool? loading,
    Set<String>? loadingCategories,
    List<HomeFilterModel>? tabs,
    List<HomeCategoryArticleListModel>? categoryList,
  }) {
    return HomeState(
      loading ?? this.loading,
      tabs ?? this.tabs,
      categoryList ?? this.categoryList,
      loadingCategories: loadingCategories ?? this.loadingCategories,
    );
  }

  @override
  List<Object?> get props => [loading, tabs, categoryList, loadingCategories];
}

class HomeCategoryArticleListModel {
  final String category;
  final List<HomeArticleDisplayItem> data;
  final String level;
  final int page;
  final bool hasMore;
  final DateTime? updatedAt;

  HomeCategoryArticleListModel({
    this.updatedAt,
    required this.category,
    required this.data,
    this.level = 'A1',
    this.page = 0,
    this.hasMore = true,
  });
}
