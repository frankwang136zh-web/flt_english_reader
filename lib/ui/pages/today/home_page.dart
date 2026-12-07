import 'package:flutter_english_reader/services/network_service.dart';
import 'package:flutter_english_reader/ui/widgets/home/article_list_loading_view.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_english_reader/model/models/home_filter_model.dart';
import 'package:flutter_english_reader/model/riverpods/app_config.dart';
import 'package:flutter_english_reader/model/riverpods/home_provider.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_circle_button.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_popup_view.dart';
import 'package:flutter_english_reader/ui/widgets/home/common_home_list_view.dart';
import 'package:flutter_english_reader/ui/widgets/home/home_setting_popup.dart';
import 'package:flutter_english_reader/ui/widgets/home/tabs_loading_view.dart';
import 'package:flutter_english_reader/ui/widgets/naviagtor/common_navigation_bar.dart';
import 'package:flutter_english_reader/utils/assets.dart';
import 'package:flutter_english_reader/utils/colors.dart';
import 'package:flutter_english_reader/utils/sizes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage>
    with TickerProviderStateMixin {
  late TabController tabController;
  String? _loadError;
  int _activeIndex = 0;

  @override
  void initState() {
    super.initState();
    tabController = TabController(length: 0, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadAllTabs();
    });
  }

  Future<void> _loadAllTabs() async {
    try {
      final notifier = ref.read(HomeProvider.config.notifier);
      await notifier.fetchAllTabs();
      if (!mounted) return;
      final tabs = ref.read(HomeProvider.tabs);
      tabController.dispose();
      tabController = TabController(length: tabs.length, vsync: this)
        ..addListener(_onTabChanged);
      setState(() {
        _loadError = null;
        _activeIndex = 0;
      });
      if (tabs.isNotEmpty) await _loadCategory(tabs.first.id);
    } catch (error) {
      if (mounted) {
        setState(
          () => _loadError = error is NetworkDisconnectedException
              ? '网络连接断开，点击重试'
              : '加载失败，请重试',
        );
      }
    }
  }

  void _onTabChanged() {
    if (tabController.indexIsChanging) return;
    final tabs = ref.read(HomeProvider.tabs);
    if (tabController.index < tabs.length) {
      if (_activeIndex != tabController.index) {
        setState(() => _activeIndex = tabController.index);
      }
      _loadCategory(tabs[tabController.index].id);
    }
  }

  Future<void> _loadCategory(String category) async {
    try {
      await ref.read(HomeProvider.config.notifier).fetchArticleList(category);
      if (mounted && _loadError != null) setState(() => _loadError = null);
    } catch (error) {
      if (mounted) {
        setState(
          () => _loadError = error is NetworkDisconnectedException
              ? '网络连接断开，点击重试'
              : '加载失败，请重试',
        );
      }
    }
  }

  Widget _categoryPage(String category) {
    final categories = ref.watch(HomeProvider.displayCategoryList);
    final matches = categories.where((item) => item.category == category);
    if (matches.isNotEmpty) {
      return CommonHomeListView(
        key: ValueKey(category),
        listData: matches.first.data,
        category: category,
        isActive: ref.read(HomeProvider.tabs)[_activeIndex].id == category,
      );
    }
    return _listLoadingView(() => _loadCategory(category));
  }

  Widget _listLoadingView(VoidCallback onRetry) {
    if (_loadError == null) return const ArticleListLoadingView();
    return Center(
      child: TextButton(onPressed: onRetry, child: Text(_loadError!)),
    );
  }

  @override
  void dispose() {
    tabController.removeListener(_onTabChanged);
    tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    AppColors colors = AppColors.colorWithTheme(
      ref.watch(AppProvider.themeMode),
    );
    AppAssets assets = AppAssets.assetsWithTheme(
      ref.watch(AppProvider.themeMode),
    );
    return Material(
      color: colors.background,
      child: Stack(children: [_main(colors, assets)]),
    );
  }

  Widget _main(AppColors colors, AppAssets assets) {
    final sizes = AppSizes.of(context);
    return SizedBox(
      width: sizes.screenWidth,
      height: sizes.screenHeight,
      child: Column(
        children: [
          _pageHeader(colors),
          Expanded(
            child:
                ref.watch(HomeProvider.tabs).isEmpty ||
                    tabController.length == 0
                ? _listLoadingView(_loadAllTabs)
                : TabBarView(
                    controller: tabController,
                    children: ref
                        .watch(HomeProvider.tabs)
                        .map((tab) => _categoryPage(tab.id))
                        .toList(),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _pageHeader(AppColors colors) {
    final sizes = AppSizes.of(context);
    return Align(
      alignment: .topCenter,
      child: Container(
        color: colors.card,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CommonNavigationBar(
              leadingTitle: 'Today',
              isArtLeading: true,
              tralingChild: Row(
                children: [
                  CommonCircleButton(
                    onPressed: () {
                      _onPressedListSetting();
                    },
                    child: Icon(Icons.settings, color: colors.textPrimary),
                  ),
                ],
              ),
            ),
            Stack(
              children: [
                AnimatedOpacity(
                  opacity: ref.watch(HomeProvider.tabs).isEmpty ? 1 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: TabsLoadingView(),
                ),
                AnimatedOpacity(
                  opacity: ref.watch(HomeProvider.tabs).isNotEmpty ? 1 : 0,
                  duration: const Duration(milliseconds: 200),
                  child:
                      ref.watch(HomeProvider.tabs).isEmpty ||
                          tabController.length == 0
                      ? SizedBox(height: sizes.tabBarHeight)
                      : TabBar(
                          controller: tabController,
                          isScrollable: false,
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          labelPadding: EdgeInsets.zero,
                          indicatorSize: TabBarIndicatorSize.tab,
                          indicatorPadding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 5,
                          ),
                          indicator: BoxDecoration(
                            color: colors.textPrimary.withValues(alpha: 0.09),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          labelColor: colors.textPrimary,
                          unselectedLabelColor: colors.textPrimary,
                          labelStyle: const TextStyle(
                            fontFamily: 'MiSansVF',
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                          unselectedLabelStyle: const TextStyle(
                            fontFamily: 'MiSansVF',
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                          enableFeedback: false,
                          dividerColor: Colors.transparent,
                          splashFactory: NoSplash.splashFactory,
                          overlayColor: const WidgetStatePropertyAll(
                            Colors.transparent,
                          ),
                          tabs: _getHeaderTabList(ref.watch(HomeProvider.tabs)),
                        ),
                ),
              ],
            ),

            // ref.watch(HomeProvider.tabs).isEmpty ?
            Container(
              height: 1,
              width: .infinity,
              color: colors.textPrimary.withAlpha(10),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _getHeaderTabList(List<HomeFilterModel> tabs) {
    final sizes = AppSizes.of(context);
    List<Widget> tabList = [];
    if (tabs.isNotEmpty) {
      tabs.map((tab) {
        tabList.add(Tab(height: sizes.tabBarHeight, text: tab.name));
      }).toList();
      return tabList;
    } else {
      return const [];
    }
  }

  void _onPressedListSetting() {
    CommonPopupView.present(HomeSettingPopup(), type: .half);
  }
}
