import 'package:flutter/material.dart';
import 'package:flutter_english_reader/model/models/article_model.dart';
import 'package:flutter_english_reader/model/reiverpod/app_config.dart';
import 'package:flutter_english_reader/ui/widgets/article/exam_popup.dart';
import 'package:flutter_english_reader/ui/widgets/article/translate_popup.dart';
import 'package:flutter_english_reader/ui/widgets/common/art_text.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_opacity_button.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_rounded_container.dart';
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
    this.isActive = true,
  });

  final ArticleModel articleModel;
  final bool isActive;
  final ValueChanged<double>? onProgressChanged;

  @override
  ConsumerState<ArticleDetailView> createState() => _ArticleDetailViewState();
}

class _ArticleDetailViewState extends ConsumerState<ArticleDetailView> {
  final ScrollController _scrollController = ScrollController(
    keepScrollOffset: false,
  );
  List<String> aritcleParagraphs = [];
  String _selectedText = '';
  double? _lastProgress;
  bool _metricsUpdateScheduled = false;

  @override
  void initState() {
    super.initState();
    aritcleParagraphs = widget.articleModel.content.split('/n');
    _scrollController.addListener(_updateReadingProgress);
    _scheduleReadingProgressUpdate();
  }

  @override
  void didUpdateWidget(covariant ArticleDetailView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.articleModel != widget.articleModel ||
        (!oldWidget.isActive && widget.isActive)) {
      aritcleParagraphs = widget.articleModel.content.split('/n');
      _selectedText = '';
      _lastProgress = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_scrollController.hasClients) _scrollController.jumpTo(0);
        _updateReadingProgress();
      });
    }
  }

  void _updateReadingProgress() {
    if (!mounted || !widget.isActive || !_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (!position.hasContentDimensions) return;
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
  }

  void _scheduleReadingProgressUpdate() {
    if (_metricsUpdateScheduled) return;
    _metricsUpdateScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _metricsUpdateScheduled = false;
      _updateReadingProgress();
    });
  }

  @override
  void dispose() {
    _scrollController.removeListener(_updateReadingProgress);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(AppProvider.themeMode);
    final colors = AppColors.colorWithTheme(theme);
    final assets = AppAssets.assetsWithTheme(theme);
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (_) {
        _scheduleReadingProgressUpdate();
        return false;
      },
      child: CustomScrollView(
        controller: _scrollController,
        slivers: _getSlivers(colors, assets),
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
    aritcleParagraphs
        .map(
          (el) => {
            list.add(
              SliverToBoxAdapter(
                child: _articleParagraphView(colors, assets, content: el),
              ),
            ),
          },
        )
        .toList();

    list.add(
      SliverToBoxAdapter(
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
            children: [
              CommonRoundedContainer(
                width: imageWidth,
                height: imageHeight,
                cornerRadius: 16,
                backgroundColor: colors.textPrimary.withAlpha(20),
                child: Image.network(
                  widget.articleModel.posterLandscape,
                  fit: .cover,
                ),
              ),
              SizedBox(height: 10),
              SelectionArea(
                child: ArtText(
                  widget.articleModel.title,
                  maxLines: 10,
                  color: colors.textPrimary,
                  fontWeight: .w500,
                  lineHeight: 1.2,
                  type: .xxlarge,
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
              Row(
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
  }) {
    final sizes = AppSizes.of(context);
    return Container(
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
          type: .large,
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
                  ContextMenuController.removeAny();
                  // 使用 selectedText 执行翻译
                  _onPressedTranslateMenu(_selectedText);
                },
              ),
            ],
          );
        },
      ),
    );
  }

  void _onPressedTranslateMenu(String word) {
    TranslatePopup.present(word);
  }

  void _onPressedExamMenuu() {
    ExamPopup.present(widget.articleModel);
  }
}
