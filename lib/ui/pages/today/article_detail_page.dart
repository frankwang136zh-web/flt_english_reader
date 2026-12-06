import 'package:flutter_english_reader/model/models/home_list_article_display_model.dart';
import 'package:flutter_english_reader/ui/widgets/article/article_detail_view.dart';
import 'dart:ui';

import 'package:flutter_english_reader/ui/widgets/common/circle_progress_view.dart';
import 'package:flutter_english_reader/services/app_event_bus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_english_reader/model/reiverpod/app_config.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_circle_button.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_popup_view.dart';
import 'package:flutter_english_reader/ui/widgets/naviagtor/common_navigation_bar.dart';
import 'package:flutter_english_reader/utils/assets.dart';
import 'package:flutter_english_reader/utils/colors.dart';
import 'package:flutter_english_reader/utils/sizes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';

class ArticleDetailPage extends ConsumerStatefulWidget {
  final List<HomeArticleDisplayItem> articleList;
  final int initialIndex;

  const ArticleDetailPage({
    super.key,
    required this.articleList,
    this.initialIndex = 0,
  }) : assert(articleList.length > 0),
       assert(initialIndex >= 0 && initialIndex < articleList.length);

  @override
  ConsumerState<ArticleDetailPage> createState() => _ArticleDetailPageState();
}

class _ArticleDetailPageState extends ConsumerState<ArticleDetailPage> {
  final CircleProgressController _readingProgress = CircleProgressController();
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: _currentIndex);
  }

  void _onPageChanged(int index) {
    if (_currentIndex == index) return;
    _readingProgress.reset(animated: true);
    setState(() => _currentIndex = index);
  }

  void _switchPage(int delta) {
    if (!_pageController.hasClients) return;
    final target = _currentIndex + delta;
    if (target < 0 || target >= widget.articleList.length) return;
    _pageController.animateToPage(
      target,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    _readingProgress.dispose();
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
    final sizes = AppSizes.of(context);
    return Material(
      color: colors.card,
      child: Stack(
        children: [
          _main(colors, assets),
          Align(
            alignment: .bottomCenter,
            child: Padding(
              padding: .only(
                left: sizes.pageHorizontalPadding,
                right: sizes.pageHorizontalPadding,
                bottom: sizes.safeBottom + 10,
              ),
              child: Row(
                spacing: 15,
                children: [
                  _readingProgreesIndicator(),
                  Spacer(),
                  if (_currentIndex > 0)
                    CommonCircleButton(
                      onPressed: () => _switchPage(-1),
                      child: Icon(
                        Icons.chevron_left_rounded,
                        color: colors.textPrimary,
                        fontWeight: .bold,
                        size: 28,
                      ),
                    ),
                  if (_currentIndex < widget.articleList.length - 1)
                    CommonCircleButton(
                      onPressed: () => _switchPage(1),
                      child: Icon(
                        Icons.chevron_right_rounded,
                        color: colors.textPrimary,
                        fontWeight: .bold,
                        size: 28,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _readingProgreesIndicator() {
    final colors = AppColors.colorWithTheme(ref.watch(AppProvider.themeMode));
    return SizedBox.square(
      dimension: 48,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipOval(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
              child: ColoredBox(color: colors.card.withValues(alpha: 0.65)),
            ),
          ),
          // 圆环是模糊层的兄弟节点，绘制在其上方。
          IgnorePointer(
            child: CircleProgressView(
              controller: _readingProgress,
              radius: 24,
              strokeWidth: 4,
              backgroundColor: colors.textPrimary.withValues(alpha: 0.1),
              activeColor: colors.green,
              // 滚动本身已逐帧变化，直接跟随，避免重复插值导致滞后。
              duration: Duration.zero,
            ),
          ),
        ],
      ),
    );
  }

  Widget _main(AppColors colors, AppAssets assets) {
    final sizes = AppSizes.of(context);
    return SizedBox(
      width: sizes.screenWidth,
      height: sizes.screenHeight,
      child: Stack(
        children: [
          ScrollConfiguration(
            behavior: ScrollConfiguration.of(
              context,
            ).copyWith(overscroll: false),
            child: PageView.builder(
              controller: _pageController,
              physics: const ClampingScrollPhysics(),
              onPageChanged: _onPageChanged,
              itemCount: widget.articleList.length,
              itemBuilder: (context, index) => ArticleDetailView(
                key: ValueKey(index),
                articleModel: widget.articleList[index].articleInfo,
                isActive: index == _currentIndex,
                onProgressChanged: (progress) {
                  if (mounted && index == _currentIndex) {
                    _readingProgress.updateProgress(progress);
                  }
                },
              ),
            ),
          ),
          Align(
            alignment: .topCenter,
            child: LiquidGlassScrollEdge(
              height: sizes.navigationBarHeight + sizes.safeTop + 10,
              color: colors.card,
              edge: .top,
            ),
          ),
          Align(
            alignment: .topCenter,
            child: CommonNavigationBar(
              backType: .back,
              tralingChild: Row(
                spacing: 15,
                children: [
                  CommonCircleButton(
                    key: ValueKey("article_setting_button"),
                    onPressed: () {
                      _onPressedSettingButton();
                    },
                    child: Icon(
                      Icons.settings,
                      color: colors.textPrimary,
                      fontWeight: .w500,
                      size: 22,
                    ),
                  ),
                  CommonCircleButton(
                    onPressed: () =>
                        appEventBus.fire(const ShowFavoriteAnimationEvent()),
                    child: Icon(
                      Icons.favorite_border,
                      color: colors.textPrimary,
                      fontWeight: .w500,
                      size: 22,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _onPressedSettingButton() {
    CommonPopupView.present(Container(color: Colors.amber), type: .half);
  }
}
