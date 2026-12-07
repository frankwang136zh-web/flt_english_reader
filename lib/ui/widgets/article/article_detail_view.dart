import 'package:flutter_english_reader/services/analytics/analytics_service.dart';
import 'package:flutter_english_reader/services/analytics/reading_tracker.dart';
import 'package:flutter_english_reader/utils/article_settings_storage.dart';
import 'package:flutter_english_reader/model/models/article_reading_record_model.dart';
import 'package:flutter_english_reader/utils/article_reading_progress_reporter.dart';
import 'package:flutter_english_reader/model/riverpods/article_favorites_provider.dart';
import 'package:flutter_english_reader/model/riverpods/reading_progress_provider.dart';
import 'dart:async';
import 'package:flutter/rendering.dart';
import 'package:flutter_english_reader/ui/widgets/article/article_transition.dart';
import 'package:flutter/material.dart';
import 'package:flutter_english_reader/model/models/article_model.dart';
import 'package:flutter_english_reader/model/riverpods/app_config.dart';
import 'package:flutter_english_reader/ui/widgets/article/exam_popup.dart';
import 'package:flutter_english_reader/ui/widgets/article/translate_popup.dart';
import 'package:flutter_english_reader/ui/widgets/common/art_text.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_opacity_button.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_text.dart';
import 'package:flutter_english_reader/utils/assets.dart';
import 'package:flutter_english_reader/utils/colors.dart';
import 'package:flutter_english_reader/utils/sizes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ArticleDetailView extends ConsumerStatefulWidget {
  const ArticleDetailView({
    super.key,
    required this.articleModel,
    this.onProgressChanged,
    this.analyticsSource = 'unknown',
    this.onContinueAvailable,
    this.onUserScrolled,
    this.recordModel,
    this.isActive = true,
    this.heroScope,
    this.heroIndex = 0,
    this.initialParagraphIndex,
  });

  final ArticleModel articleModel;
  final String analyticsSource;
  final ArticleReadingRecordModel? recordModel;
  final Object? heroScope;
  final int heroIndex;
  final int? initialParagraphIndex;
  final bool isActive;
  final ValueChanged<double>? onProgressChanged;
  final ValueChanged<VoidCallback>? onContinueAvailable;
  final VoidCallback? onUserScrolled;

  @override
  ConsumerState<ArticleDetailView> createState() => _ArticleDetailViewState();
}

class _ArticleDetailViewState extends ConsumerState<ArticleDetailView>
    with WidgetsBindingObserver {
  late ArticleReadingProgressReporter _reporter;
  ReadingTracker? _analyticsTracker;

  void _createAnalyticsTracker() {
    _analyticsTracker?.close();
    final analytics = ref.read(analyticsProvider);
    _analyticsTracker = analytics == null
        ? null
        : ReadingTracker(
            analytics: analytics,
            articleId: widget.articleModel.id,
            source: widget.analyticsSource,
          );
  }

  void _updateAnalyticsDepth() {
    if (!mounted || !widget.isActive || _paragraphKeys.isEmpty) return;
    final first = _paragraphKeys.first.currentContext?.findRenderObject();
    final last = _paragraphKeys.last.currentContext?.findRenderObject();
    final root = context.findRenderObject();
    if (first is! RenderBox ||
        last is! RenderBox ||
        root is! RenderBox ||
        !first.attached ||
        !last.attached ||
        !root.attached ||
        !first.hasSize ||
        !last.hasSize ||
        !root.hasSize) {
      return;
    }
    final start = first.localToGlobal(Offset.zero).dy + 10;
    final end = last.localToGlobal(Offset(0, last.size.height)).dy;
    final bottom =
        root.localToGlobal(Offset(0, root.size.height)).dy -
        AppSizes.of(context).safeBottom -
        68;
    if (end > start) {
      _analyticsTracker?.updateDepth((bottom - start) / (end - start));
    }
  }

  NavigatorState? _gestureNavigator;
  ArticleExpandRoute<dynamic>? _gestureRoute;
  double? _backGestureOffset;
  bool _restoringBackGesturePosition = false;

  Future<void> _prepareAnimatedBackGesture() async {
    if (!mounted ||
        _deactivated ||
        !widget.isActive ||
        _backGestureOffset != null ||
        !_scrollController.hasClients) {
      return;
    }
    // 临时回顶不更新阅读记录；只让 Hero 平滑回到可见区域。
    _reporter.setActive(false);
    _analyticsTracker?.setActive(false);
    _backGestureOffset = _scrollController.offset;
    _restoreTimer?.cancel();
    _restoreTimer = null;
    final top = _scrollController.position.minScrollExtent;
    if (_scrollController.offset != top) {
      await _scrollController.animateTo(
        top,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    }
    // animateTo 完成后再等布局结束，保证 HeroController 读取的是顶部坐标。
    if (mounted && !_deactivated) await WidgetsBinding.instance.endOfFrame;
  }

  Future<void> _restoreBackGesturePosition() async {
    final offset = _backGestureOffset;
    if (!mounted ||
        _deactivated ||
        offset == null ||
        _restoringBackGesturePosition) {
      return;
    }
    _restoringBackGesturePosition = true;
    try {
      if (_scrollController.hasClients) {
        final position = _scrollController.position;
        final target = offset.clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        );
        if (position.pixels != target) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
          if (!mounted ||
              _deactivated ||
              !widget.isActive ||
              !_scrollController.hasClients ||
              _gestureRoute?.isCurrent != true) {
            return;
          }
          await _scrollController.animateTo(
            target,
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
          );
        }
      }
    } finally {
      _restoringBackGesturePosition = false;
      _backGestureOffset = null;
      if (mounted && !_deactivated) _syncReadingActivity();
    }
  }

  void _onBackGestureChanged() {
    if (_gestureNavigator?.userGestureInProgress == false &&
        _gestureRoute?.isCurrent == true) {
      _restoreBackGesturePosition();
    }
  }

  void _bindBackGesturePreparation() {
    final route = _gestureRoute;
    if (route == null) return;
    if (widget.isActive && widget.heroScope != null) {
      route.prepareBackGesture = _prepareAnimatedBackGesture;
      route.cancelBackGesturePreparation = _restoreBackGesturePosition;
    } else if (route.prepareBackGesture == _prepareAnimatedBackGesture) {
      route.prepareBackGesture = null;
      route.cancelBackGesturePreparation = null;
    }
  }

  bool _deactivated = false;
  bool _hasReadSession = false;
  bool _userScrollInProgress = false;
  bool _foreground =
      WidgetsBinding.instance.lifecycleState == null ||
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  double _readingTopInset = 60;

  void _createReporter() {
    _createAnalyticsTracker();
    _hasReadSession = false;
    _userScrollInProgress = false;
    final records = ref.read(readingRecordsProvider.notifier);
    _reporter = ArticleReadingProgressReporter(
      articleId: widget.articleModel.id,
      article: widget.articleModel,
      ownerId: ref.read(currentOwnerProvider),
      database: ref.read(readingProgressDatabaseProvider),
      initialRecord: widget.recordModel,
      onSaved: records.didSave,
      onSample: _sampleReadingPosition,
      onError: _reportError,
    );
  }

  void _reportError(Object error, StackTrace stack) {
    debugPrint('Reading progress save failed: $error');
  }

  void _sampleReadingPosition() {
    if (!mounted ||
        !_hasReadSession ||
        _backGestureOffset != null ||
        _deactivated ||
        !_scrollController.hasClients ||
        !_scrollController.position.hasContentDimensions) {
      return;
    }
    final position = _scrollController.position;
    final extent = position.maxScrollExtent - position.minScrollExtent;
    final progress = extent > 0
        ? ((position.pixels - position.minScrollExtent) / extent).clamp(
            0.0,
            1.0,
          )
        : 1.0;
    final root = context.findRenderObject();
    if (root is! RenderBox || !root.attached || !root.hasSize) return;
    final top = root.localToGlobal(Offset.zero).dy + _readingTopInset;
    var paragraphIndex = 0;
    for (var index = 0; index < _paragraphKeys.length; index++) {
      final box = _paragraphKeys[index].currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize || !box.attached) continue;
      paragraphIndex = index;
      final bottom = box.localToGlobal(Offset(0, box.size.height)).dy;
      // 段落容器包含 10px 顶部间距；避开上一段露出的尾部和布局误差。
      if (bottom > top + 10 + 1) break;
    }
    _reporter.updatePosition(
      progress: progress,
      paragraphIndex: paragraphIndex,
    );
  }

  void _syncReadingActivity() {
    if (_deactivated) return;
    final route = ModalRoute.of(context);
    final ready =
        _routeAnimation == null ||
        _routeAnimation!.status == AnimationStatus.completed;
    final active =
        widget.isActive &&
        _foreground &&
        (route?.isCurrent ?? true) &&
        ready &&
        _backGestureOffset == null;
    if (active && !_hasReadSession) {
      _hasReadSession = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_deactivated && widget.isActive && _foreground) {
          _saveReadingPosition();
        }
      });
    }
    _reporter.setActive(active);
    _analyticsTracker?.setActive(active);
    if (active) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_deactivated) _updateAnalyticsDepth();
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncReadingActivity();
  }

  void _saveReadingPosition() {
    _sampleReadingPosition();
    unawaited(_reporter.save().catchError(_reportError));
  }

  final ScrollController _scrollController = ScrollController(
    keepScrollOffset: false,
  );
  List<String> aritcleParagraphs = [];
  String _selectedText = '';
  double? _lastProgress;
  bool _metricsUpdateScheduled = false;
  List<GlobalKey> _paragraphKeys = [];
  Animation<double>? _routeAnimation;
  bool _offeredContinue = false;

  void _offerContinue() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.isActive || _offeredContinue) return;
      final record = widget.recordModel;
      if (record == null || record.progress <= 0 || record.isDeleted) return;
      _offeredContinue = true;
      widget.onContinueAvailable?.call(() {
        if (!mounted || !widget.isActive || !_scrollController.hasClients) {
          return;
        }
        final position = _scrollController.position;
        _scrollController.animateTo(
          position.minScrollExtent +
              (position.maxScrollExtent - position.minScrollExtent) *
                  record.progress,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
        );
      });
    });
  }

  Timer? _restoreTimer;
  bool _restoredParagraph = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final sizes = AppSizes.of(context);
    _readingTopInset = sizes.safeTop + sizes.navigationBarHeight + 10;
    final route = ModalRoute.of(context);
    final navigator = route is ArticleExpandRoute ? route.navigator : null;
    if (_gestureNavigator != navigator) {
      _gestureNavigator?.userGestureInProgressNotifier.removeListener(
        _onBackGestureChanged,
      );
      _gestureNavigator = navigator;
      navigator?.userGestureInProgressNotifier.addListener(
        _onBackGestureChanged,
      );
    }
    _gestureRoute = route is ArticleExpandRoute ? route : null;
    _bindBackGesturePreparation();
    final animation = route?.animation;
    if (_routeAnimation != animation) {
      _routeAnimation?.removeStatusListener(_onRouteStatus);
      _routeAnimation = animation;
      animation?.addStatusListener(_onRouteStatus);
    }
    if (animation == null || animation.status == AnimationStatus.completed) {
      _scheduleParagraphRestore();
    }
    _syncReadingActivity();
  }

  void _onRouteStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) _scheduleParagraphRestore();
    _syncReadingActivity();
  }

  void _scheduleParagraphRestore() {
    final index = widget.initialParagraphIndex;
    if (_restoredParagraph ||
        _restoreTimer != null ||
        !widget.isActive ||
        index == null ||
        index < 0 ||
        index >= _paragraphKeys.length) {
      return;
    }
    _restoreTimer = Timer(const Duration(milliseconds: 500), () {
      _restoreTimer = null;
      if (!mounted || !widget.isActive || !_scrollController.hasClients) return;
      final target = _paragraphKeys[index].currentContext?.findRenderObject();
      if (target is! RenderBox || !target.hasSize || !target.attached) return;
      final sizes = AppSizes.of(context);
      final viewport = RenderAbstractViewport.of(target);
      final offset =
          viewport.getOffsetToReveal(target, 0).offset -
          sizes.safeTop -
          sizes.navigationBarHeight -
          10;
      final position = _scrollController.position;
      _restoredParagraph = true;
      _scrollController.animateTo(
        offset.clamp(position.minScrollExtent, position.maxScrollExtent),
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  void initState() {
    super.initState();
    _createReporter();
    _offerContinue();
    WidgetsBinding.instance.addObserver(this);
    aritcleParagraphs = widget.articleModel.paragraphs;
    _paragraphKeys = List.generate(
      aritcleParagraphs.length,
      (_) => GlobalKey(),
    );
    _scrollController.addListener(_updateReadingProgress);
    _scheduleReadingProgressUpdate();
  }

  @override
  void didUpdateWidget(covariant ArticleDetailView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _bindBackGesturePreparation();
    if (oldWidget.articleModel.id != widget.articleModel.id ||
        (!oldWidget.isActive && widget.isActive)) {
      _offeredContinue = false;
    }
    _offerContinue();
    if (oldWidget.articleModel.id != widget.articleModel.id) {
      _sampleReadingPosition();
      unawaited(_reporter.dispose().catchError(_reportError));
      _createReporter();
    }
    if (oldWidget.articleModel.id == widget.articleModel.id &&
        oldWidget.isActive != widget.isActive) {
      // 切换文章后再次返回算新的阅读访问，预加载页面不发送打开事件。
      _createAnalyticsTracker();
    }
    _syncReadingActivity();
    if (oldWidget.articleModel != widget.articleModel ||
        (!oldWidget.isActive && widget.isActive)) {
      aritcleParagraphs = widget.articleModel.paragraphs;
      _paragraphKeys = List.generate(
        aritcleParagraphs.length,
        (_) => GlobalKey(),
      );
      _restoreTimer?.cancel();
      _restoreTimer = null;
      _restoredParagraph = false;
      _selectedText = '';
      _lastProgress = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_scrollController.hasClients) _scrollController.jumpTo(0);
        _updateReadingProgress();
        _scheduleParagraphRestore();
      });
    }
  }

  void _updateReadingProgress() {
    if (!mounted || !widget.isActive || !_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (!position.hasContentDimensions) return;
    _updateAnalyticsDepth();
    final extent = position.maxScrollExtent - position.minScrollExtent;
    final progress = extent > 0
        ? ((position.pixels - position.minScrollExtent) / extent).clamp(
            0.0,
            1.0,
          )
        : 1.0;
    if (_lastProgress == progress) return;
    _lastProgress = progress;
    widget.onProgressChanged?.call(progress);
    // 只更新内存；实际 SQL 保存由停滚、定时器或完成条件触发。
    final atEnd = progress >= 1;
    if (atEnd) _saveReadingPosition();
  }

  void _scheduleReadingProgressUpdate() {
    if (_metricsUpdateScheduled) return;
    _metricsUpdateScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _metricsUpdateScheduled = false;
      _updateReadingProgress();
      if (_routeAnimation == null ||
          _routeAnimation!.status == AnimationStatus.completed) {
        _scheduleParagraphRestore();
      }
    });
  }

  @override
  void deactivate() {
    _sampleReadingPosition();
    _reporter.setActive(false);
    _analyticsTracker?.setActive(false);
    _deactivated = true;
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _deactivated = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_deactivated) _syncReadingActivity();
    });
  }

  @override
  void dispose() {
    _analyticsTracker?.close();
    unawaited(_reporter.dispose().catchError(_reportError));
    WidgetsBinding.instance.removeObserver(this);
    _restoreTimer?.cancel();
    _routeAnimation?.removeStatusListener(_onRouteStatus);
    _gestureNavigator?.userGestureInProgressNotifier.removeListener(
      _onBackGestureChanged,
    );
    if (_gestureRoute?.prepareBackGesture == _prepareAnimatedBackGesture) {
      _gestureRoute?.prepareBackGesture = null;
      _gestureRoute?.cancelBackGesturePreparation = null;
    }
    _scrollController.removeListener(_updateReadingProgress);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String>(currentOwnerProvider, (previous, next) {
      if (previous == next) return;
      _sampleReadingPosition();
      unawaited(_reporter.dispose().catchError(_reportError));
      _createReporter();
      _syncReadingActivity();
    });
    ref.watch(articleSettingsProvider);
    final theme = ref.watch(AppProvider.themeMode);
    final colors = AppColors.colorWithTheme(theme);
    final assets = AppAssets.assetsWithTheme(theme);
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (_) {
        _scheduleReadingProgressUpdate();
        return false;
      },
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          if (notification.depth == 0 &&
              notification.metrics.axis == Axis.vertical &&
              widget.isActive) {
            if (notification is UserScrollNotification) {
              _userScrollInProgress =
                  notification.direction != ScrollDirection.idle;
            }
            if (notification is ScrollUpdateNotification &&
                (notification.dragDetails != null || _userScrollInProgress) &&
                (notification.scrollDelta ?? 0) != 0) {
              _offeredContinue = true;
              widget.onUserScrolled?.call();
              _reporter.markUserScrolled();
              _analyticsTracker?.interact();
            }
            if (notification is ScrollEndNotification) {
              _userScrollInProgress = false;
              _saveReadingPosition();
            }
          }
          return false;
        },
        child: CustomScrollView(
          controller: _scrollController,
          slivers: _getSlivers(colors, assets),
        ),
      ),
    );
  }

  List<Widget> _getSlivers(AppColors colors, AppAssets assets) {
    final sizes = AppSizes.of(context);
    List<Widget> list = [];
    list.add(
      SliverToBoxAdapter(
        child: SizedBox(height: sizes.navigationBarHeight + sizes.safeTop + 10),
      ),
    );
    list.add(SliverToBoxAdapter(child: _articleTitleSection(colors, assets)));
    for (var index = 0; index < aritcleParagraphs.length; index++) {
      list.add(
        SliverToBoxAdapter(
          child: ArticleContentFade(
            child: _articleParagraphView(
              colors,
              assets,
              content: aritcleParagraphs[index],
              paragraphIndex: index,
            ),
          ),
        ),
      );
    }

    list.add(
      SliverToBoxAdapter(
        child: ArticleContentFade(
          child: Container(
            margin: .symmetric(horizontal: sizes.pageHorizontalPadding),
            child: Column(
              children: [
                Container(
                  height: 1,
                  margin: .symmetric(vertical: 10),
                  width: .infinity,
                  color: colors.textPrimary.withAlpha(20),
                ),
                CommonOpacityButton(
                  onPress: () {
                    _onPressedExamMenuu();
                  },
                  child: Row(
                    spacing: 10,
                    children: [
                      Icon(Icons.coffee, color: colors.blue, fontWeight: .w500),
                      CommonText(
                        "趁热拿铁，来做个小测验吧~",
                        type: .large,
                        color: colors.blue,
                      ),
                      Spacer(),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: colors.blue,
                        fontWeight: .bold,
                        size: 22,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    list.add(
      SliverToBoxAdapter(child: SizedBox(height: sizes.safeBottom + 15)),
    );

    list.add(SliverToBoxAdapter(child: SizedBox(height: 48 + 20)));

    return list;
  }

  Widget _articleTitleSection(AppColors colors, AppAssets assets) {
    final sizes = AppSizes.of(context);
    double imageWidth = sizes.screenWidth - sizes.pageHorizontalPadding * 2;
    double imageHeight = imageWidth * 0.6;
    return LayoutBuilder(
      builder: (context, constraints) {
        return Container(
          padding: .symmetric(horizontal: sizes.pageHorizontalPadding),
          child: Column(
            crossAxisAlignment: .start,
            children: [
              ArticleImageHero(
                scope: widget.heroScope,
                index: widget.heroIndex,
                imageUrl: widget.articleModel.posterLandscape,
                width: imageWidth,
                height: imageHeight,
                backgroundColor: colors.textPrimary.withAlpha(20),
                isDetail: true,
              ),
              SizedBox(height: 10),
              SelectionArea(
                child: ArticleHero(
                  scope: widget.heroScope,
                  index: widget.heroIndex,
                  part: 'title',
                  child: ArtText(
                    widget.articleModel.title,
                    maxLines: 10,
                    color: colors.textPrimary,
                    fontWeight: .w500,
                    lineHeight: 1.2,
                    type: .xxlarge,
                  ),
                ),
                contextMenuBuilder: (context, selectableState) {
                  return AdaptiveTextSelectionToolbar.buttonItems(
                    anchors: selectableState.contextMenuAnchors,
                    buttonItems: [
                      ...selectableState.contextMenuButtonItems,
                      ContextMenuButtonItem(
                        label: '翻译',
                        onPressed: () {
                          ContextMenuController.removeAny();
                          // 使用 selectedText 执行翻译
                        },
                      ),
                    ],
                  );
                },
              ),

              SizedBox(height: 12),
              ArticleContentFade(
                child: Row(
                  mainAxisAlignment: .center,
                  textBaseline: .alphabetic,
                  children: [
                    CommonText(
                      '${widget.articleModel.totalWords} words',
                      color: colors.textPrimary,
                      fontWeight: .w500,
                      type: .medium,
                    ),
                    Spacer(),
                    CommonText(
                      'level · ${widget.articleModel.level}',
                      color: colors.textPrimary,
                      fontWeight: .w500,
                      type: .medium,
                    ),
                  ],
                ),
              ),
              Container(
                margin: .only(top: 15),
                height: 1,
                width: .infinity,
                color: colors.textPrimary.withAlpha(10),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _articleParagraphView(
    AppColors color,
    AppAssets assets, {
    required String content,
    required int paragraphIndex,
  }) {
    final sizes = AppSizes.of(context);
    return Container(
      key: _paragraphKeys[paragraphIndex],
      width: sizes.screenWidth - sizes.pageHorizontalPadding * 2,
      margin: EdgeInsets.only(
        top: 10,
        left: sizes.pageHorizontalPadding,
        right: sizes.pageHorizontalPadding,
      ),
      child: SelectionArea(
        child: CommonText(
          content,
          color: color.textPrimary,
          fontWeight: .w300,
          maxLines: 9999,
          lineHeight: ref.watch(articleSettingsProvider).lineHeight,
          type: const [
            CommonTextType.medium,
            CommonTextType.large,
            CommonTextType.xlarge,
            CommonTextType.xxlarge,
          ][ref.watch(articleSettingsProvider).fontSizeIndex],
        ),
        onSelectionChanged: (value) {
          _selectedText = value?.plainText ?? '';
        },
        contextMenuBuilder: (context, selectableState) {
          return AdaptiveTextSelectionToolbar.buttonItems(
            anchors: selectableState.contextMenuAnchors,
            buttonItems: [
              ...selectableState.contextMenuButtonItems,
              ContextMenuButtonItem(
                label: '翻译',
                onPressed: () {
                  final selectedText = _selectedText;
                  ContextMenuController.removeAny();
                  _onPressedTranslateMenu(selectedText, paragraphIndex);
                },
              ),
            ],
          );
        },
      ),
    );
  }

  void _onPressedTranslateMenu(String word, int paragraphIndex) {
    if (word.trim().isEmpty) return;
    _analyticsTracker?.lookup(word);
    TranslatePopup.present(
      word,
      articleModel: widget.articleModel,
      paragraphIndex: paragraphIndex,
    );
  }

  void _onPressedExamMenuu() {
    _sampleReadingPosition();
    final reporter = _reporter;
    ExamPopup.present(
      widget.articleModel,
      onCompleted: () {
        unawaited(reporter.markQuizCompleted().catchError(_reportError));
      },
    );
  }
}
