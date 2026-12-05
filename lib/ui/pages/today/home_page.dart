import 'package:flutter/material.dart';
import 'package:flutter_english_reader/model/reiverpod/app_config.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_circle_button.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_opacity_button.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_rounded_container.dart';
import 'package:flutter_english_reader/ui/widgets/home/common_home_list_view.dart';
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
                CommonHomeListView(),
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CommonNavigationBar(
            leadingTitle: 'Today',
            isArtLeading: true,
            tralingChild: Row(
              children: [
                CommonCircleButton(
                  child: Icon(
                    Icons.settings,
                    color: colors.textPrimary,
                  )
                )
                // CommonOpacityButton(
                //   child: Container(
                //     width: 48,
                //     height: 48,
                //     decoration: BoxDecoration(
                //       color: colors.textPrimary.withAlpha(50),
                //       borderRadius: BorderRadius.circular(48/2),
                //     ),
                //     child: Icon(
                //       Icons.settings,
                //       color: colors.textPrimary,
                //     ),
                //   ),
                // )
              ],
            ),
          ),
          TabBar(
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
            tabs: [
              Tab(height: sizes.tabBarHeight, text: '全部'),
              Tab(height: sizes.tabBarHeight, text: '科技'),
              Tab(height: sizes.tabBarHeight, text: '商业'),
              Tab(height: sizes.tabBarHeight, text: '文化'),
              Tab(height: sizes.tabBarHeight, text: '日常'),
            ],
          ),
          Container(
            height: 1,
            width: .infinity,
            color: colors.textPrimary.withAlpha(10),
          ),
        ],
      ),
    );
  }
}
