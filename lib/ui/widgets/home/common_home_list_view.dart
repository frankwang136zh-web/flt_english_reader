import 'package:flutter/material.dart';
import 'package:flutter_english_reader/model/models/home_list_article_display_model.dart';
import 'package:flutter_english_reader/model/reiverpod/app_config.dart';
import 'package:flutter_english_reader/services/common_navigator_service.dart';
import 'package:flutter_english_reader/ui/pages/today/article_detail_page.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_opacity_button.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_scale_button.dart';
import 'package:flutter_english_reader/ui/widgets/home/article_item_view.dart';
import 'package:flutter_english_reader/utils/colors.dart';
import 'package:flutter_english_reader/utils/sizes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class CommonHomeListView extends ConsumerStatefulWidget {
  final List<HomeArticleDisplayItem> listData;
  const CommonHomeListView({super.key, required this.listData});

  @override
  ConsumerState<CommonHomeListView> createState() => _CommonHomeListViewState();
}

class _CommonHomeListViewState extends ConsumerState<CommonHomeListView> {
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<bool> _showScrollToTop = ValueNotifier(false);

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_updateScrollToTopVisibility);
  }

  void _updateScrollToTopVisibility() {
    if (!_scrollController.hasClients) return;
    _showScrollToTop.value =
        _scrollController.offset > MediaQuery.sizeOf(context).height / 3;
  }

  void _scrollToTop() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _scrollController.removeListener(_updateScrollToTopVisibility);
    _scrollController.dispose();
    _showScrollToTop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    AppColors colors = AppColors.colorWithTheme(
      ref.watch(AppProvider.themeMode),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        return Stack(
          children: [
            ListView.builder(
              controller: _scrollController,
              padding: .only(
                left: sizes.pageHorizontalPadding,
                right: sizes.pageHorizontalPadding,
                // top: sizes.navigationBarHeight + sizes.tabBarHeight,
                top: 10,
                bottom: sizes.safeBottom + sizes.bottomNavigationBarHeight + 10,
              ),
              itemCount: widget.listData.length,
              itemBuilder: (context, index) {
                final displayArticle = widget.listData[index];
                return Container(
                  margin: EdgeInsets.only(top: index != 0 ? 10 : 0),
                  child: CommonScaleButton(
                    onPress: () {
                      CommonNavigatorService.instance.push(
                        ArticleDetailPage(
                          articleList: widget.listData,
                          initialIndex: index,
                        ),
                      );
                    },
                    child: ArticleItemView(
                      articleModel: displayArticle.articleInfo,
                    ),
                  ),
                );
              },
            ),
            ValueListenableBuilder<bool>(
              valueListenable: _showScrollToTop,
              builder: (context, visible, child) => IgnorePointer(
                ignoring: !visible,
                child: ExcludeSemantics(
                  excluding: !visible,
                  child: AnimatedSlide(
                    offset: visible ? Offset.zero : const Offset(0, 0.2),
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    child: AnimatedOpacity(
                      opacity: visible ? 1 : 0,
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      child: child,
                    ),
                  ),
                ),
              ),
              child: Align(
                alignment: .bottomRight,
                child: CommonOpacityButton(
                  onPress: _scrollToTop,
                  child: Container(
                    margin: .only(
                      right: 10,
                      bottom:
                          sizes.safeBottom +
                          10 +
                          sizes.bottomNavigationBarHeight,
                    ),
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: colors.card,
                      borderRadius: BorderRadius.circular(60 / 2),
                      border: Border.all(
                        color: colors.textSecondary.withAlpha(50),
                      ),
                    ),
                    child: Icon(
                      Icons.arrow_upward_rounded,
                      color: colors.textPrimary,
                      fontWeight: .bold,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
