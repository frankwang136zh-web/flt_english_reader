import 'package:flutter_english_reader/model/models/translation_result.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_scale_button.dart';
import 'package:flutter_english_reader/utils/sizes.dart';
import 'package:flutter_english_reader/utils/translate_util.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_english_reader/model/reiverpod/app_config.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_opacity_button.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_popup_view.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_text.dart';
import 'package:flutter_english_reader/utils/colors.dart';

/// 翻译弹窗独立持有 TTS，关闭弹窗时停止朗读。
class TranslatePopup extends ConsumerStatefulWidget {
  const TranslatePopup({super.key, required this.text});

  final String text;

  static Future<void> present(String text) async {
    await CommonPopupView.present(TranslatePopup(text: text), type: .half);
  }

  @override
  ConsumerState<TranslatePopup> createState() => _TranslatePopupState();
}

class _TranslatePopupState extends ConsumerState<TranslatePopup> {
  late Future<TranslationResult> _translation;

  @override
  void initState() {
    super.initState();
    _translation = TranslateUtil.instance.translate(widget.text);
  }

  @override
  void didUpdateWidget(covariant TranslatePopup oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      _wordTts.stop();
      _translation = TranslateUtil.instance.translate(widget.text);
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
      builder:(context, constraints) {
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
                  capitalized.split(" ").length > 1 ? CommonScaleButton(
                    onPress: () {
                      _speakWord(widget.text);
                    },
                    child: Icon(
                      Icons.play_circle,
                      size: 25,
                    )
                  ) : Container(),
                  CommonScaleButton(
                    child: Icon(
                      Icons.book_outlined,
                      size: 25,
                    )
                  )
                ],
              ),
            ),
            Container(
              height: 1,
              width: .infinity,
              color: colors.textPrimary.withAlpha(20),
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
                              type: capitalized.split(" ").length > 1 ? .xlarge : .headline,
                              enableTextScaling: false,
                              maxLines: 10,
                            ),
                          ),
                          const SizedBox(width: 12),
                          capitalized.split(" ").length <= 1 ? CommonOpacityButton(
                            onPress: () => _speakWord(widget.text),
                            child: Icon(
                              Icons.play_circle_rounded,
                              color: colors.green,
                              fontWeight: .bold,
                              size: 38,
                            ),
                          ) : Container(),
                        ],
                      ),
                    ),

                    SliverToBoxAdapter(
                      child: FutureBuilder<TranslationResult>(
                        future: _translation,
                        builder: (context, snapshot) {
                          if (snapshot.connectionState != ConnectionState.done) {
                            return const Padding(
                              padding: EdgeInsets.all(24),
                              child: Center(child: CircularProgressIndicator()),
                            );
                          }
                          if (snapshot.hasError) {
                            return Column(
                              crossAxisAlignment: .start,
                              children: [
                                CommonText('翻译失败，请重试', color: colors.textSecondary),
                                TextButton(
                                  onPressed: () => setState(() {
                                    _translation = TranslateUtil.instance.translate(
                                      widget.text,
                                    );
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
                )
              )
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
