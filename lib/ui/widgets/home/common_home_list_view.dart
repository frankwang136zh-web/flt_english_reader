import 'package:flutter_english_reader/services/network_service.dart';
import 'dart:async';
import 'package:flutter_english_reader/services/app_event_bus.dart';
import 'package:flutter_english_reader/utils/common_storage.dart';
import 'package:flutter_english_reader/model/riverpods/home_provider.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter_english_reader/ui/widgets/article/article_transition.dart';
import 'package:flutter/material.dart';
import 'package:flutter_english_reader/model/models/home_list_article_display_model.dart';
import 'package:flutter_english_reader/model/riverpods/app_config.dart';
import 'package:flutter_english_reader/ui/pages/today/article_detail_page.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_opacity_button.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_scale_button.dart';
import 'package:flutter_english_reader/ui/widgets/home/article_item_view.dart';
import 'package:flutter_english_reader/utils/colors.dart';
import 'package:flutter_english_reader/utils/sizes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class CommonHomeListView extends ConsumerStatefulWidget {
  final List<HomeArticleDisplayItem> listData;
  final String category;
  final bool isActive;
  const CommonHomeListView({
    super.key,
    required this.listData,
    required this.category,
    this.isActive = true,
  });

  @override
  ConsumerState<CommonHomeListView> createState() => _CommonHomeListViewState();
}

class _CommonHomeListViewState extends ConsumerState<CommonHomeListView>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  final EasyRefreshController _refreshController = EasyRefreshController(
    controlFinishRefresh: true,
  );
  late final StreamSubscription<ArticleLevelChangedEvent> _levelSubscription;
  bool _refreshingForLevel = false;

  HomeCategoryArticleListModel? get _data =>
      ref.read(HomeProvider.config.notifier).categoryData(widget.category);
  bool get _levelChanged =>
      _data != null &&
      _data!.level != CommonStorage.getInstance().currentArticleLevel();

  void _checkCachedRefresh() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.isActive) return;
      final notifier = ref.read(HomeProvider.config.notifier);
      if (notifier.pendingCacheRefresh.remove(widget.category)) {
        _refreshController.callRefresh(scrollController: _scrollController);
      } else {
        _checkLevel();
      }
    });
  }

  void _showError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error is NetworkDisconnectedException ? '网络连接断开' : '加载失败，请重试',
        ),
      ),
    );
  }

  String get _updateMessage {
    final time = _data?.updatedAt?.toLocal();
    if (time == null) return '尚未更新';
    String two(int value) => value.toString().padLeft(2, '0');
    return '上次更新于: ${time.year}-${two(time.month)}-${two(time.day)} ${two(time.hour)}:${two(time.minute)}';
  }

  void _checkLevel() {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted ||
          !widget.isActive ||
          !_levelChanged ||
          _refreshingForLevel) {
        return;
      }
      _refreshingForLevel = true;
      try {
        if (_scrollController.hasClients) {
          await _scrollController.animateTo(
            0,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
          );
        }
        if (!mounted || !widget.isActive) return;
        _refreshController.resetFooter();
        await _refreshController.callRefresh(
          scrollController: _scrollController,
        );
      } finally {
        _refreshingForLevel = false;
      }
    });
  }

  Future<void> _refresh() async {
    var result = IndicatorResult.fail;
    try {
      // 在刷新入口拦截，离线时不进入列表加载流程。
      if (!await NetworkService.isConnected()) {
        throw NetworkDisconnectedException();
      }
      await ref
          .read(HomeProvider.config.notifier)
          .fetchArticleList(widget.category, refresh: true);
      if (mounted) _refreshController.resetFooter();
      result = IndicatorResult.success;
    } catch (error) {
      _showError(error);
    } finally {
      if (mounted) _refreshController.finishRefresh(result);
    }
  }

  Future<IndicatorResult> _loadMore() async {
    if (_levelChanged) {
      _checkLevel();
      return IndicatorResult.success;
    }
    final data = _data;
    if (data == null || !data.hasMore) return IndicatorResult.noMore;
    try {
      await ref
          .read(HomeProvider.config.notifier)
          .fetchArticleList(widget.category, page: data.page + 1);
      return _data?.hasMore == false
          ? IndicatorResult.noMore
          : IndicatorResult.success;
    } catch (error) {
      _showError(error);
      return IndicatorResult.fail;
    }
  }

  @override
  void didUpdateWidget(covariant CommonHomeListView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive &&
        (!oldWidget.isActive || oldWidget.listData != widget.listData)) {
      _checkCachedRefresh();
    }
  }

  final Object _heroScope = Object();
  final Map<int, GlobalKey> _cardKeys = {};
  final Map<int, GlobalKey> _metadataKeys = {};
  int? _openingIndex;
  ArticleExpandRoute<void>? _openingRoute;
  bool _navigating = false;

  Future<void> _openArticle(int index) async {
    if (_navigating) return;
    final box = _cardKeys[index]?.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final sourceRect = box.localToGlobal(Offset.zero) & box.size;
    final metadataBox = _metadataKeys[index]?.currentContext
        ?.findRenderObject();
    final metadataRect = metadataBox is RenderBox && metadataBox.hasSize
        ? metadataBox.localToGlobal(Offset.zero) & metadataBox.size
        : null;
    final viewport = context.findRenderObject();
    final viewportRect = viewport is RenderBox && viewport.hasSize
        ? viewport.localToGlobal(Offset.zero) & viewport.size
        : null;
    final route = ArticleExpandRoute<void>(
      sourceRect: sourceRect,
      sourceCardContentRect: metadataRect,
      sourceCardContentViewport: viewportRect,
      sourceCardContent: metadataRect == null
          ? null
          : ArticleCardMetadata(article: widget.listData[index].articleInfo),
      page: ArticleDetailPage(
        articleList: List.of(widget.listData),
        initialIndex: index,
        heroScope: _heroScope,
      ),
    );
    _navigating = true;
    setState(() {
      _openingIndex = index;
      _openingRoute = route;
    });
    try {
      await Navigator.of(context).push(route);
      // push 的 Future 在 pop 被接受时就完成；保留绑定直到退场真正结束，
      // 避免松手后辅助内容突然切回全不透明。
      await route.completed;
    } finally {
      _navigating = false;
      if (mounted) {
        setState(() {
          _openingIndex = null;
          _openingRoute = null;
        });
      }
    }
  }

  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<bool> _showScrollToTop = ValueNotifier(false);

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_updateScrollToTopVisibility);
    _levelSubscription = appEventBus.on<ArticleLevelChangedEvent>().listen(
      (_) => _checkLevel(),
    );
    _checkCachedRefresh();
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
    _levelSubscription.cancel();
    _refreshController.dispose();
    _scrollController.removeListener(_updateScrollToTopVisibility);
    _scrollController.dispose();
    _showScrollToTop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final sizes = AppSizes.of(context);
    AppColors colors = AppColors.colorWithTheme(
      ref.watch(AppProvider.themeMode),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        return Stack(
          children: [
            EasyRefresh(
              controller: _refreshController,
              onRefresh: _refresh,
              onLoad: _loadMore,
              header: ClassicHeader(
                safeArea: false,
                dragText: '下拉刷新',
                armedText: '松开刷新',
                readyText: '准备刷新',
                processingText: '正在刷新…',
                processedText: '刷新完成',
                failedText: '刷新失败',
                noMoreText: '没有更多内容',
                messageText: _updateMessage,
              ),
              footer: const ClassicFooter(
                position: IndicatorPosition.locator,
                safeArea: false,
                dragText: '上拉加载更多',
                armedText: '松开加载',
                readyText: '准备加载',
                processingText: '正在加载…',
                processedText: '加载完成',
                failedText: '加载失败',
                noMoreText: '没有更多文章了',
                showMessage: false,
              ),
              child: CustomScrollView(
                controller: _scrollController,
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.only(
                      left: sizes.pageHorizontalPadding,
                      right: sizes.pageHorizontalPadding,
                      top: 10,
                    ),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate((context, index) {
                        final displayArticle = widget.listData[index];
                        return Container(
                          key: _cardKeys.putIfAbsent(index, () => GlobalKey()),
                          margin: EdgeInsets.only(top: index != 0 ? 10 : 0),
                          child: CommonScaleButton(
                            onPress: () => _openArticle(index),
                            child: ArticleItemView(
                              articleModel: displayArticle.articleInfo,
                              heroScope: _heroScope,
                              heroIndex: index,
                              metadataKey: _metadataKeys.putIfAbsent(
                                index,
                                () => GlobalKey(),
                              ),
                              transitionAnimation: index == _openingIndex
                                  ? _openingRoute?.animation
                                  : null,
                            ),
                          ),
                        );
                      }, childCount: widget.listData.length),
                    ),
                  ),
                  const FooterLocator.sliver(),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height:
                          sizes.safeBottom +
                          sizes.bottomNavigationBarHeight +
                          10,
                    ),
                  ),
                ],
              ),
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
