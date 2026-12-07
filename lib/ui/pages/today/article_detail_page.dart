import 'dart:async';
import 'package:flutter_english_reader/ui/widgets/common/common_scale_button.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_rounded_container.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_text.dart';
import 'package:flutter_english_reader/utils/article_settings_storage.dart';
import 'package:flutter_english_reader/model/riverpods/reading_progress_provider.dart';
import 'package:flutter_english_reader/model/riverpods/article_favorites_provider.dart';
import 'package:flutter_english_reader/ui/widgets/article/article_setting_popup.dart';
import 'package:flutter_english_reader/ui/widgets/common/article_favorite_button.dart';
import 'package:flutter_english_reader/ui/widgets/article/article_transition.dart';
import 'package:flutter_english_reader/model/models/home_list_article_display_model.dart';
import 'package:flutter_english_reader/ui/widgets/article/article_detail_view.dart';
import 'dart:ui';

import 'package:flutter_english_reader/ui/widgets/common/circle_progress_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_english_reader/model/riverpods/app_config.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_circle_button.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_popup_view.dart';
import 'package:flutter_english_reader/ui/widgets/naviagtor/common_navigation_bar.dart';
import 'package:flutter_english_reader/utils/assets.dart';
import 'package:flutter_english_reader/utils/colors.dart';
import 'package:flutter_english_reader/utils/sizes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';

enum ArticleDetailSource { home, newWordsNotebook, favorites, readingHistory }

class ArticleDetailPage extends ConsumerStatefulWidget {
  final List<HomeArticleDisplayItem> articleList;
  final int initialIndex;
  final Object? heroScope;
  final ArticleDetailSource source;
  final int? initialParagraphIndex;

  const ArticleDetailPage({
    super.key,
    required this.articleList,
    this.initialIndex = 0,
    this.heroScope,
    this.source = ArticleDetailSource.home,
    this.initialParagraphIndex,
  }) : assert(articleList.length > 0),
       assert(initialIndex >= 0 && initialIndex < articleList.length);

  ArticleDetailPage.single({
    super.key,
    required HomeArticleDisplayItem article,
    this.source = ArticleDetailSource.home,
    this.initialParagraphIndex,
  }) : articleList = [article],
       initialIndex = 0,
       heroScope = null;

  bool get canSwitchArticles =>
      articleList.length > 1 &&
      source != ArticleDetailSource.newWordsNotebook &&
      source != ArticleDetailSource.readingHistory;

  @override
  ConsumerState<ArticleDetailPage> createState() => _ArticleDetailPageState();
}

class _ArticleDetailPageState extends ConsumerState<ArticleDetailPage> {
  final CircleProgressController _readingProgress = CircleProgressController();
  late final PageController _pageController;
  late int _currentIndex;
  Timer? _continueTimer;
  VoidCallback? _resumeReading;

  void _hideContinue() {
    _continueTimer?.cancel();
    if (mounted && _resumeReading != null) {
      setState(() => _resumeReading = null);
    }
  }

  void _showContinue(VoidCallback resume) {
    _continueTimer?.cancel();
    setState(() => _resumeReading = resume);
    _continueTimer = Timer(const Duration(seconds: 3), _hideContinue);
  }

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: _currentIndex);
  }

  void _onPageChanged(int index) {
    if (_currentIndex == index) return;
    _hideContinue();
    _readingProgress.reset(animated: true);
    setState(() => _currentIndex = index);
    // PageView 在布局阶段发出回调，下一帧更新祖先路由的转场模式。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final route = ModalRoute.of(context);
      if (route is ArticleExpandRoute) {
        route.setCardReturnEnabled(_currentIndex == widget.initialIndex);
      }
    });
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
    _continueTimer?.cancel();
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
      color: ref.watch(articleSettingsProvider).eyeProtection
          ? colors.eyeProtectionBackground
          : colors.card,
      child: Stack(
        children: [
          _main(colors, assets),
          ArticleContentFade(
            child: Align(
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
                    AnimatedSize(
                      duration: const Duration(milliseconds: 250),
                      alignment: Alignment.centerLeft,
                      child: _resumeReading == null
                          ? _readingProgreesIndicator()
                          : CommonScaleButton(
                              onPress: () {
                                final resume = _resumeReading;
                                _hideContinue();
                                resume?.call();
                              },
                              child: CommonRoundedContainer(
                                height: 48,
                                cornerRadius: 24,
                                backgroundColor: colors.card,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                  ),
                                  child: Center(
                                    child: CommonText(
                                      '继续阅读',
                                      color: colors.textPrimary,
                                      type: .large,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                    ),
                    Spacer(),
                    if (widget.canSwitchArticles && _currentIndex > 0)
                      CommonCircleButton(
                        onPressed: () => _switchPage(-1),
                        child: Icon(
                          Icons.chevron_left_rounded,
                          color: colors.textPrimary,
                          fontWeight: .bold,
                          size: 28,
                        ),
                      ),
                    if (widget.canSwitchArticles &&
                        _currentIndex < widget.articleList.length - 1)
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
    final records = ref.watch(readingRecordsProvider).asData?.value;
    final ownerId = ref.watch(currentOwnerProvider);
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
              physics: widget.canSwitchArticles
                  ? const ClampingScrollPhysics()
                  : const NeverScrollableScrollPhysics(),
              onPageChanged: _onPageChanged,
              itemCount: widget.articleList.length,
              itemBuilder: (context, index) => ArticleDetailView(
                key: ValueKey(index),
                articleModel: widget.articleList[index].articleInfo,
                analyticsSource: widget.source.name,
                recordModel: records != null
                    ? records[widget.articleList[index].articleInfo.id]
                    : widget.articleList[index].recordModel?.ownerId == ownerId
                    ? widget.articleList[index].recordModel
                    : null,
                isActive: index == _currentIndex,
                initialParagraphIndex:
                    widget.source == ArticleDetailSource.newWordsNotebook &&
                        index == widget.initialIndex
                    ? widget.initialParagraphIndex
                    : null,
                heroScope: _currentIndex == widget.initialIndex
                    ? widget.heroScope
                    : null,
                heroIndex: index,
                onContinueAvailable: (resume) {
                  if (mounted && index == _currentIndex) _showContinue(resume);
                },
                onUserScrolled: () {
                  if (index == _currentIndex) _hideContinue();
                },
                onProgressChanged: (progress) {
                  if (mounted && index == _currentIndex) {
                    _readingProgress.updateProgress(progress);
                  }
                },
              ),
            ),
          ),
          ArticleContentFade(
            child: Align(
              alignment: .topCenter,
              child: LiquidGlassScrollEdge(
                height: sizes.navigationBarHeight + sizes.safeTop + 10,
                color: ref.watch(articleSettingsProvider).eyeProtection
                    ? colors.eyeProtectionBackground
                    : colors.card,
                edge: .top,
              ),
            ),
          ),
          ArticleContentFade(
            child: Align(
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
                    ArticleFavoriteButton(
                      key: ValueKey(
                        widget.articleList[_currentIndex].articleInfo.id,
                      ),
                      article: widget.articleList[_currentIndex].articleInfo,
                      color: colors.textPrimary,
                      activeColor: colors.red,
                      size: 22,
                      circular: true,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _onPressedSettingButton() {
    CommonPopupView.present(ArticleSettingPopup(), type: .half);
  }
}
