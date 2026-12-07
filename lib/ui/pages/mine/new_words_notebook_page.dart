import 'package:flutter_english_reader/model/riverpods/reading_progress_provider.dart';
import 'package:flutter_english_reader/model/models/home_list_article_display_model.dart';
import 'package:flutter_english_reader/services/common_navigator_service.dart';
import 'package:flutter_english_reader/ui/pages/today/article_detail_page.dart';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_english_reader/model/models/user_model.dart';
import 'package:flutter_english_reader/model/models/word_notebook_item_model.dart';
import 'package:flutter_english_reader/model/riverpods/app_config.dart';
import 'package:flutter_english_reader/services/db_manager.dart';
import 'package:flutter_english_reader/ui/widgets/common/art_text.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_rounded_container.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_scale_button.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_text.dart';
import 'package:flutter_english_reader/ui/widgets/naviagtor/common_navigation_bar.dart';
import 'package:flutter_english_reader/utils/colors.dart';
import 'package:flutter_english_reader/utils/common_storage.dart';
import 'package:flutter_english_reader/utils/sizes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_swipe_action_cell/flutter_swipe_action_cell.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';

class NewWordsNotebookPage extends ConsumerStatefulWidget {
  const NewWordsNotebookPage({super.key, this.database});

  final DBManager? database;

  @override
  ConsumerState<NewWordsNotebookPage> createState() =>
      _NewWordsNotebookPageState();
}

class _NewWordsNotebookPageState extends ConsumerState<NewWordsNotebookPage> {
  List<WordNotebookItemModel> _items = [];
  final Set<String> _deleting = {};
  final Set<(String, String)> _expandedWords = {};
  bool _loading = true;
  String? _error;
  final FlutterTts _tts = FlutterTts();
  Future<void>? _ttsReady;
  bool _startingSpeech = false;

  String _currentOwnerId() {
    final saved = CommonStorage.getInstance().loginUser();
    if (saved != null) {
      try {
        final user = UserModel.fromJson(
          jsonDecode(saved) as Map<String, dynamic>,
        );
        if (user.userId.trim().isNotEmpty) return user.userId;
      } catch (_) {
        // 与翻译弹窗保持同一游客身份规则。
      }
    }
    return 'guest:local';
  }

  @override
  void initState() {
    super.initState();
    _loadWords();
  }

  Future<void> _loadWords() async {
    if (_deleting.isNotEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await (widget.database ?? DBManager.instance)
          .getWordNotebookItems(ownerId: _currentOwnerId());
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '生词本加载失败，请重试';
      });
    }
  }

  Future<void> _cancelFavorite(
    WordNotebookItemModel item,
    CompletionHandler handler,
  ) async {
    if (_loading) {
      await handler(false);
      return;
    }
    final favorite = item.favorite;
    final key = '${favorite.ownerId}/${favorite.en}';
    if (!_deleting.add(key)) return;
    try {
      await (widget.database ?? DBManager.instance).deleteWordFavorites(
        ownerId: favorite.ownerId,
        en: favorite.en,
      );
      if (!mounted) return;
      await handler(true);
      if (!mounted) return;
      _expandedWords.remove((favorite.ownerId, favorite.en));
      setState(
        () => _items.removeWhere(
          (entry) =>
              entry.favorite.ownerId == favorite.ownerId &&
              entry.favorite.en == favorite.en,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      await handler(false);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('取消收藏失败，请重试')));
    } finally {
      _deleting.remove(key);
    }
  }

  Future<void> _configureTts() async {
    await _tts.setLanguage('en-US');
    await _tts.setSpeechRate(0.45);
    await _tts.setVolume(1);
    await _tts.setPitch(1);
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      await _tts.setSharedInstance(true);
      await _tts.setIosAudioCategory(IosTextToSpeechAudioCategory.playback, [
        IosTextToSpeechAudioCategoryOptions.duckOthers,
      ]);
    }
  }

  Future<void> _speak(String word) async {
    if (_startingSpeech) return;
    _startingSpeech = true;
    try {
      await (_ttsReady ??= _configureTts());
      if (!mounted) return;
      await _tts.stop();
      if (!mounted) return;
      await _tts.speak(word);
    } catch (_) {
      _ttsReady = null;
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('朗读失败，请重试')));
      }
    } finally {
      _startingSpeech = false;
    }
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.colorWithTheme(ref.watch(AppProvider.themeMode));
    final sizes = AppSizes.of(context);
    return Material(
      color: colors.background,
      child: Stack(
        children: [
          _wordsList(colors),
          Align(
            alignment: .topCenter,
            child: LiquidGlassScrollEdge(
              color: colors.background,
              height: sizes.navigationBarHeight + sizes.safeTop,
              edge: .top,
            ),
          ),
          Align(
            alignment: .topCenter,
            child: CommonNavigationBar(backType: .back, centerTitle: '生词本'),
          ),
        ],
      ),
    );
  }

  Widget _wordsList(AppColors colors) {
    final sizes = AppSizes.of(context);
    return RefreshIndicator(
      onRefresh: _loadWords,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: SizedBox(
              height: sizes.navigationBarHeight + sizes.safeTop + 10,
            ),
          ),
          if (_loading && _items.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: TextButton(onPressed: _loadWords, child: Text(_error!)),
              ),
            )
          else if (_items.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: CommonText(
                  '还没有收藏单词，阅读时选词即可加入生词本',
                  color: colors.textSecondary,
                  type: .large,
                  maxLines: 3,
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.symmetric(
                horizontal: sizes.pageHorizontalPadding,
              ),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate((context, index) {
                  final item = _items[index];
                  return Padding(
                    key: ValueKey((item.favorite.ownerId, item.favorite.en)),
                    padding: const EdgeInsets.only(bottom: 12),
                    child: SwipeActionCell(
                      key: ValueKey((
                        'word',
                        item.favorite.ownerId,
                        item.favorite.en,
                      )),
                      backgroundColor: Colors.transparent,
                      trailingActions: [
                        SwipeAction(
                          color: Colors.transparent,
                          widthSpace: 88,
                          performsFirstActionWithFullSwipe: false,
                          content: Semantics(
                            button: true,
                            label: '取消收藏 ${item.favorite.en}',
                            child: Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                color: colors.red,
                                shape: BoxShape.circle,
                              ),
                              child: const Column(
                                mainAxisAlignment: .center,
                                children: [
                                  Icon(
                                    Icons.bookmark_remove_rounded,
                                    color: Colors.white,
                                    size: 24,
                                  ),
                                  SizedBox(height: 3),
                                  Text(
                                    '取消收藏',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          onTap: (handler) => _cancelFavorite(item, handler),
                        ),
                      ],
                      child: _wordsCard(colors, item),
                    ),
                  );
                }, childCount: _items.length),
              ),
            ),
          SliverToBoxAdapter(child: SizedBox(height: sizes.safeBottom + 20)),
        ],
      ),
    );
  }

  Widget _wordsCard(AppColors colors, WordNotebookItemModel item) {
    final favorite = item.favorite;
    final paragraph = item.paragraph;
    final key = (favorite.ownerId, favorite.en);
    final expanded = _expandedWords.contains(key);
    final displayWord = favorite.en.isEmpty
        ? favorite.en
        : favorite.en[0].toUpperCase() + favorite.en.substring(1);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() {
        if (!_expandedWords.add(key)) _expandedWords.remove(key);
      }),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOutCubic,
        alignment: Alignment.topCenter,
        child: CommonRoundedContainer(
          backgroundColor: colors.card,
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: .start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: CommonText(
                      displayWord,
                      type: .headline,
                      color: colors.textPrimary,
                      fontWeight: .w600,
                      maxLines: 3,
                    ),
                  ),
                  CommonScaleButton(
                    onPress: () => _speak(favorite.en),
                    child: Icon(
                      Icons.play_circle_rounded,
                      color: colors.green,
                      size: 32,
                    ),
                  ),
                ],
              ),
              for (final entry in favorite.word.meanings.entries) ...[
                const SizedBox(height: 6),
                CommonText(
                  entry.key == 'meaning' ? '释义' : '${entry.key}.',
                  color: colors.blue,
                ),
                CommonText(
                  entry.value,
                  color: colors.textPrimary,
                  type: .large,
                  maxLines: 100,
                ),
              ],
              if (expanded) ...[
                Container(
                  height: 1,
                  margin: const EdgeInsets.symmetric(vertical: 10),
                  color: colors.textPrimary.withAlpha(20),
                ),
                CommonScaleButton(
                  active: item.article != null,
                  onPress: () async {
                    final article = item.article;
                    if (article == null) return;
                    await _tts.stop();
                    if (!mounted) return;
                    CommonNavigatorService.instance.push(
                      ArticleDetailPage(
                        articleList: [
                          HomeArticleDisplayItem(
                            articleInfo: article,
                            recordModel: ref
                                .read(readingRecordsProvider)
                                .asData
                                ?.value[article.id],
                          ),
                        ],
                        source: ArticleDetailSource.newWordsNotebook,
                        initialParagraphIndex: favorite.paragraphIndex,
                      ),
                    );
                    if (mounted) await _loadWords();
                  },
                  child: Column(
                    crossAxisAlignment: .start,
                    children: [
                      Row(
                        children: [
                          CommonText('首次收藏自', color: colors.textSecondary),
                          Spacer(),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: colors.textSecondary,
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      if (item.article != null)
                        ArtText(
                          item.article!.title,
                          type: .xxlarge,
                          color: colors.textPrimary,
                          maxLines: 4,
                        )
                      else
                        CommonText('暂无来源文章', color: colors.textSecondary),
                      if (paragraph != null) ...[
                        const SizedBox(height: 4),
                        CommonText(
                          paragraph,
                          color: colors.textSecondary,
                          type: .medium,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
