import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_english_reader/model/models/home_filter_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class HomeProvider {
  static final config = StateNotifierProvider<HomeStateNotifier, HomeState>((ref) => HomeStateNotifier(HomeState.createDefault()));

  static final tabs = Provider<List<HomeFilterModel>>((ref) {
    return ref.watch(config).tabs;
  });
}

class HomeStateNotifier extends StateNotifier<HomeState> {
  HomeStateNotifier(super.state);

  Future<void> fetchAllTabs() async {
    state = state.copyWith(
      loading: true,
    );
    //先去检查缓存，有缓存则直接先拿缓存内容
    await Future.delayed(const Duration(seconds: 2));
    final tabs = [
      HomeFilterModel(name: "全部", type: "all"),
      HomeFilterModel(name: "科技", type: "tech"),
      HomeFilterModel(name: "商业", type: "business"),
      HomeFilterModel(name: "文化", type: "culture"),
      HomeFilterModel(name: "日常", type: "daily"),
    ];
    state = state.copyWith(
      tabs: tabs,
      loading: false,
    );
  }

  Future<void> fetchArticleList(String type, String level, int pages) async {
    state = state.copyWith(
      loading: true,
    );
    await Future.delayed(const Duration(seconds: 1));
    //去json 中jie
  }

}

class HomeState extends Equatable {
  final bool loading;
  final List<HomeFilterModel> tabs;

  const HomeState(this.loading, this.tabs);

  factory HomeState.createDefault() => HomeState(false, []);

  HomeState copyWith({
    bool? loading,
    List<HomeFilterModel>? tabs,
  }) {
    return HomeState(
      loading ?? this.loading,
      tabs ?? this.tabs,
    );
  }

  @override
  List<Object?> get props => [tabs];
}


