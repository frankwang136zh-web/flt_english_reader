import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_english_reader/model/models/home_filter_model.dart';
import 'package:flutter_english_reader/model/reiverpod/app_config.dart';
import 'package:flutter_english_reader/model/reiverpod/home_privider.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_circle_button.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_popup_view.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_rounded_container.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_text.dart';
import 'package:flutter_english_reader/ui/widgets/home/common_home_list_view.dart';
import 'package:flutter_english_reader/ui/widgets/home/home_setting_popup.dart';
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
    with SingleTickerProviderStateMixin {
  late TabController tabController;

  @override
  void initState() {
    super.initState();
    tabController = TabController(length: 5, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadAllTabs();
    });
  }

  void _loadAllTabs() {
    ref.read(HomeProvider.config.notifier).fetchAllTabs();
  }

  @override
  void dispose() {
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
      child: Stack(
        children: [
          _main(colors, assets),
        ],
      )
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
            child: TabBarView(
              controller: tabController,
              children: [
                CommonHomeListView(
                  listData: ref.watch(HomeProvider.config).categoryList.first.data,
                ),
                Container(color: Colors.blue),
                Container(color: Colors.deepOrange),
                Container(color: Colors.pinkAccent),
                Container(color: Colors.green),
              ],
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
                    child: Icon(
                      Icons.settings,
                      color: colors.textPrimary,
                    )
                  )
                ],
              ),
            ),
            Stack(
              children: [
                AnimatedOpacity(
                  opacity: ref.watch(HomeProvider.tabs).isEmpty ? 1 : 0, 
                  duration: const Duration(milliseconds: 200),
                  child: _headerTabLoadingView(colors),
                ),
                AnimatedOpacity(
                  opacity: ref.watch(HomeProvider.tabs).isNotEmpty ? 1: 0, 
                  duration: const Duration(milliseconds: 200),
                  child: TabBar(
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
                    overlayColor: const WidgetStatePropertyAll(Colors.transparent),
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
      tabs.map((tab){
        tabList.add(Tab(height: sizes.tabBarHeight, text: tab.name,));
      }).toList();
      return tabList;
    } else {
      return [
        Container(width: .infinity, child: CommonText('data'),)
      ];
    }
  }

  Widget _headerTabLoadingView(AppColors colors) {
    final sizes = AppSizes.of(context);
    final width = (sizes.screenWidth - sizes.pageHorizontalPadding - 40 ) / 5;
    final height =  sizes.tabBarHeight - 10;
    List<Widget> placeholderList = [];
    int index = 0;
    while (index < 5) {
      index ++;
      placeholderList.add(
        CommonRoundedContainer(
          width: width,
          height: height,
          cornerRadius: height / 2,
          backgroundColor: colors.textPrimary.withAlpha(20),
        )
      );
    }
    return Container(
      width: sizes.screenWidth,
      height: sizes.tabBarHeight,
      alignment: .center,
      child: Wrap(
        spacing: 10,
        children: placeholderList,
      ),
    );
  }

  void _onPressedListSetting() {
    CommonPopupView.present(
      HomeSettingPopup(),
      type:.half
    );
  }
}
