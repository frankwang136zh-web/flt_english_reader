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

  static final tabs = Provider<List<HomeFilterModel>>((ref) {
    return ref.watch(config).tabs;
  });
}

class HomeStateNotifier extends StateNotifier<HomeState> {
  HomeStateNotifier(super.state);

  Future<void> fetchAllTabs() async {
    state = state.copyWith(loading: true);
    //先去检查缓存，有缓存则直接先拿缓存内容
    await Future.delayed(const Duration(seconds: 2));
    final tabs = [
      HomeFilterModel(name: "全部", id: "all"),
      HomeFilterModel(name: "科技", id: "tech"),
      HomeFilterModel(name: "商业", id: "business"),
      HomeFilterModel(name: "文化", id: "culture"),
      HomeFilterModel(name: "日常", id: "daily"),
    ];
    state = state.copyWith(tabs: tabs, loading: false, categoryList: []);
    fetchArticleList('all');
  }

  Future<void> fetchArticleList(String category, {int page = 0}) async {
    state = state.copyWith(loading: true);
    try {
      final level = CommonStorage.getInstance().currentArticleLevel();
      final source = await rootBundle.loadString(
        'assets/files/articles/${level.toLowerCase()}_article.json',
      );
      final items = (jsonDecode(source) as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .where((item) => category == 'all' || item['category'] == category)
          .take(5)
          .map(ArticleModel.fromJson)
          .map(
            (article) => HomeArticleDisplayItem(
              recordModel: null,
              articleInfo: article,
            ),
          )
          .toList();
      if (!mounted) return;

      final categoryList = List<HomeCategoryArticleListModel>.of(
        state.categoryList,
      );
      final result = HomeCategoryArticleListModel(
        category: category,
        data: items,
      );
      final index = categoryList.indexWhere(
        (item) => item.category == category,
      );
      if (index == -1) {
        categoryList.add(result);
      } else {
        categoryList[index] = result;
      }
      state = state.copyWith(categoryList: categoryList);
    } finally {
      // 解析失败时保留原列表并结束 loading，异常交由调用方处理。
      if (mounted) state = state.copyWith(loading: false);
    }
  }
}

class HomeState extends Equatable {
  final bool loading;
  final List<HomeFilterModel> tabs;
  final List<HomeCategoryArticleListModel> categoryList;

  const HomeState(this.loading, this.tabs, this.categoryList);

  factory HomeState.createDefault() => HomeState(false, [], []);

  HomeState copyWith({
    bool? loading,
    List<HomeFilterModel>? tabs,
    List<HomeCategoryArticleListModel>? categoryList,
  }) {
    return HomeState(
      loading ?? this.loading,
      tabs ?? this.tabs,
      categoryList ?? this.categoryList,
    );
  }

  @override
  List<Object?> get props => [loading, tabs, categoryList];
}

class HomeCategoryArticleListModel {
  final String category;
  List<HomeArticleDisplayItem> data;

  HomeCategoryArticleListModel({required this.category, required this.data});
}
