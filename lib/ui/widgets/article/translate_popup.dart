import 'package:flutter_english_reader/model/models/article_model.dart';
import 'dart:convert';
import 'package:flutter_english_reader/services/db_manager.dart';
import 'package:flutter_english_reader/services/deepseek_service.dart';
import 'package:flutter_english_reader/model/models/user_model.dart';
import 'package:flutter_english_reader/utils/common_storage.dart';
import 'package:flutter_english_reader/model/models/translation_result.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_scale_button.dart';
import 'package:flutter_english_reader/utils/sizes.dart';
import 'package:flutter_english_reader/utils/translate_util.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_english_reader/model/riverpods/app_config.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_opacity_button.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_popup_view.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_text.dart';
import 'package:flutter_english_reader/utils/colors.dart';

/// 翻译弹窗独立持有 TTS，关闭弹窗时停止朗读。
class TranslatePopup extends ConsumerStatefulWidget {
  const TranslatePopup({
    super.key,
    required this.text,
    required this.articleModel,
    required this.paragraphIndex,
  });

  final String text;
  final ArticleModel articleModel;
  final int paragraphIndex;

  static Future<void> present(
    String text, {
    required ArticleModel articleModel,
    required int paragraphIndex,
  }) async {
    await CommonPopupView.present(
      TranslatePopup(
        text: text,
        articleModel: articleModel,
        paragraphIndex: paragraphIndex,
      ),
      type: .half,
    );
  }

  @override
  ConsumerState<TranslatePopup> createState() => _TranslatePopupState();
}

class _TranslatePopupState extends ConsumerState<TranslatePopup> {
  late Future<TranslationResult> _translation;
  WordTranslation? _word;
  bool _isBookmarked = false;
  bool _checkingBookmark = false;
  bool _savingBookmark = false;
  String? _bookmarkError;
  int _requestId = 0;

  String _currentOwnerId() {
    final saved = CommonStorage.getInstance().loginUser();
    if (saved != null) {
      try {
        final user = UserModel.fromJson(
          jsonDecode(saved) as Map<String, dynamic>,
        );
        if (user.userId.trim().isNotEmpty) return user.userId;
      } catch (_) {
        // 本地登录资料损坏时使用本机游客身份。
      }
    }
    return 'guest:local';
  }

  void _startTranslation() {
    final requestId = ++_requestId;
    _word = null;
    _isBookmarked = false;
    _savingBookmark = false;
    _bookmarkError = null;
    final words = RegExp(
      r"[A-Za-z0-9]+(?:[-'’][A-Za-z0-9]+)*",
    ).allMatches(widget.text).toList();
    _checkingBookmark = words.length == 1;
    if (_checkingBookmark) {
      _checkBookmark(words.single.group(0)!, requestId);
    }
    _translation = _translate(requestId);
  }

  Future<void> _checkBookmark(String en, int requestId) async {
    final ownerId = _currentOwnerId();
    try {
      final saved = await DBManager.instance.getWordFavorite(
        en,
        ownerId: ownerId,
      );
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _isBookmarked = saved != null;
        _checkingBookmark = false;
        _bookmarkError = null;
      });
    } catch (_) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _checkingBookmark = false;
        _bookmarkError = '收藏状态读取失败，请重试';
      });
    }
  }

  Future<TranslationResult> _translate(int requestId) async {
    final result = await TranslateUtil.instance.translate(widget.text);
    if (mounted && requestId == _requestId) {
      setState(() => _word = result.word);
    }
    return result;
  }

  Future<void> _toggleBookmark() async {
    final word = _word;
    if (word == null || _savingBookmark || _checkingBookmark) {
      return;
    }
    final requestId = _requestId;
    final wasBookmarked = _isBookmarked;
    final ownerId = _currentOwnerId();
    setState(() {
      _savingBookmark = true;
      _bookmarkError = null;
    });
    try {
      if (wasBookmarked) {
        await DBManager.instance.deleteWordFavorites(
          ownerId: ownerId,
          en: word.en,
        );
      } else {
        await DBManager.instance.addWordFavorite(
          ownerId: ownerId,
          word: word,
          article: widget.articleModel,
          paragraphIndex: widget.paragraphIndex,
        );
      }
      if (!mounted || requestId != _requestId) return;
      setState(() => _isBookmarked = !wasBookmarked);
    } catch (_) {
      if (!mounted || requestId != _requestId) return;
      setState(
        () => _bookmarkError = wasBookmarked ? '取消收藏失败，请重试' : '收藏失败，请重试',
      );
    } finally {
      if (mounted && requestId == _requestId) {
        setState(() => _savingBookmark = false);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _startTranslation();
  }

  @override
  void didUpdateWidget(covariant TranslatePopup oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text ||
        oldWidget.articleModel.id != widget.articleModel.id ||
        oldWidget.paragraphIndex != widget.paragraphIndex) {
      _wordTts.stop();
      _startTranslation();
    }
  }

  final FlutterTts _wordTts = FlutterTts();
  Future<void>? _ttsReady;
  bool _startingWordSpeech = false;

  Future<void> _configureWordTts() async {
    await _wordTts.setLanguage('en-US');
    await _wordTts.setSpeechRate(0.45);
    await _wordTts.setVolume(1);
    await _wordTts.setPitch(1);
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      await _wordTts.setSharedInstance(true);
      await _wordTts.setIosAudioCategory(
        IosTextToSpeechAudioCategory.playback,
        [IosTextToSpeechAudioCategoryOptions.duckOthers],
      );
    }
  }

  Future<void> _speakWord(String word) async {
    final text = word.trim();
    if (text.isEmpty || _startingWordSpeech) return;
    _startingWordSpeech = true;
    try {
      await (_ttsReady ??= _configureWordTts());
      if (!mounted) return;
      await _wordTts.stop();
      if (!mounted) return;
      await _wordTts.speak(text);
    } catch (error) {
      _ttsReady = null;
      debugPrint('Word TTS failed: $error');
    } finally {
      _startingWordSpeech = false;
    }
  }

  @override
  void dispose() {
    _wordTts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.colorWithTheme(ref.watch(AppProvider.themeMode));
    final word = widget.text;
    final capitalized = word.isEmpty
        ? word
        : word[0].toUpperCase() + word.substring(1);
    final sizes = AppSizes.of(context);
    // return Container(
    //   margin: EdgeInsets.only(top: 45),
    //   padding: .symmetric(horizontal: 20),
    //   child: ,
    // );
    return LayoutBuilder(
      builder: (context, constraints) {
        return Container(
          width: constraints.maxWidth,
          height: constraints.maxHeight,
          padding: .symmetric(horizontal: 20),
          child: Column(
            children: [
              Container(
                margin: .only(top: 40),
                height: 45,
                child: Row(
                  spacing: 15,
                  children: [
                    CommonText(
                      '翻译',
                      color: colors.textPrimary,
                      fontWeight: .w400,
                      type: .xlarge,
                    ),
                    Spacer(),
                    capitalized.split(" ").length > 1
                        ? CommonScaleButton(
                            onPress: () {
                              _speakWord(widget.text);
                            },
                            child: Icon(Icons.play_circle, size: 25),
                          )
                        : Container(),
                    if (RegExp(
                          r"[A-Za-z0-9]+(?:[-'’][A-Za-z0-9]+)*",
                        ).allMatches(widget.text).length ==
                        1)
                      Semantics(
                        button: true,
                        label: _isBookmarked ? '取消收藏' : '收藏单词',
                        child: CommonScaleButton(
                          active:
                              _word != null &&
                              !_checkingBookmark &&
                              !_savingBookmark,
                          onPress: _toggleBookmark,
                          child: _checkingBookmark || _savingBookmark
                              ? const SizedBox.square(
                                  dimension: 25,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Icon(
                                  _isBookmarked
                                      ? Icons.bookmark_rounded
                                      : Icons.bookmark_outline_rounded,
                                  color: _isBookmarked
                                      ? colors.blue
                                      : colors.textPrimary,
                                  size: 25,
                                ),
                        ),
                      ),
                  ],
                ),
              ),
              Container(
                height: 1,
                width: .infinity,
                color: colors.textPrimary.withAlpha(20),
              ),
              if (_bookmarkError != null)
                TextButton(
                  onPressed: () {
                    final word = _word;
                    if (word != null) {
                      setState(() => _checkingBookmark = true);
                      _checkBookmark(word.en, _requestId);
                    }
                  },
                  child: Text(_bookmarkError!),
                ),
              Expanded(
                child: CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(child: SizedBox(height: 15)),
                    SliverToBoxAdapter(
                      child: Row(
                        children: [
                          Expanded(
                            child: CommonText(
                              capitalized,
                              color: colors.textPrimary,
                              fontWeight: .bold,
                              type: capitalized.split(" ").length > 1
                                  ? .xlarge
                                  : .headline,
                              enableTextScaling: false,
                              maxLines: 10,
                            ),
                          ),
                          const SizedBox(width: 12),
                          capitalized.split(" ").length <= 1
                              ? CommonOpacityButton(
                                  onPress: () => _speakWord(widget.text),
                                  child: Icon(
                                    Icons.play_circle_rounded,
                                    color: colors.green,
                                    fontWeight: .bold,
                                    size: 38,
                                  ),
                                )
                              : Container(),
                        ],
                      ),
                    ),

                    SliverToBoxAdapter(
                      child: FutureBuilder<TranslationResult>(
                        future: _translation,
                        builder: (context, snapshot) {
                          if (snapshot.connectionState !=
                              ConnectionState.done) {
                            return const Padding(
                              padding: EdgeInsets.all(24),
                              child: Center(child: CircularProgressIndicator()),
                            );
                          }
                          if (snapshot.hasError) {
                            final error = snapshot.error;
                            if (error is DeepSeekException &&
                                (error.statusCode == 401 ||
                                    error.statusCode == 403)) {
                              return CommonText(
                                '请先登录后使用在线翻译',
                                color: colors.textSecondary,
                                maxLines: null,
                              );
                            }
                            return Column(
                              crossAxisAlignment: .start,
                              children: [
                                CommonText(
                                  '翻译失败，请重试',
                                  color: colors.textSecondary,
                                ),
                                TextButton(
                                  onPressed: () => setState(() {
                                    _startTranslation();
                                  }),
                                  child: const Text('重试'),
                                ),
                              ],
                            );
                          }
                          final result = snapshot.requireData;
                          final word = result.word;
                          return Padding(
                            padding: EdgeInsets.only(
                              top: 10,
                              bottom: sizes.safeBottom + 20,
                            ),
                            child: Column(
                              crossAxisAlignment: .start,
                              spacing: 10,
                              children: word != null
                                  ? word.meanings.entries
                                        .map(
                                          (entry) => _wordTypeSectionView(
                                            colors,
                                            type: entry.key == 'meaning'
                                                ? '释义'
                                                : '${entry.key}.',
                                            translate: entry.value,
                                          ),
                                        )
                                        .toList()
                                  : [
                                      _wordTypeSectionView(
                                        colors,
                                        type: '释义',
                                        translate: result.phrase!.translation,
                                      ),
                                      _wordTypeSectionView(
                                        colors,
                                        type: '说明',
                                        translate: result.phrase!.explanation,
                                      ),
                                    ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _wordTypeSectionView(
    AppColors colors, {
    required String type,
    required String translate,
  }) {
    return Column(
      spacing: 5,
      crossAxisAlignment: .start,
      children: [
        CommonText(
          type,
          color: colors.blue,
          fontWeight: .normal,
          type: .medium,
        ),
        CommonText(
          translate,
          maxLines: 100,
          color: colors.textPrimary,
          fontWeight: .normal,
          type: .large,
        ),
      ],
    );
  }
}
