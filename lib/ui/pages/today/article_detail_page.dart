import 'package:flutter_english_reader/services/app_event_bus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:flutter_english_reader/model/reiverpod/app_config.dart';
import 'package:flutter_english_reader/ui/widgets/common/art_text.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_circle_button.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_opacity_button.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_popup_view.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_rounded_container.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_text.dart';
import 'package:flutter_english_reader/ui/widgets/naviagtor/common_navigation_bar.dart';
import 'package:flutter_english_reader/utils/assets.dart';
import 'package:flutter_english_reader/utils/colors.dart';
import 'package:flutter_english_reader/utils/sizes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';

class ArticleDetailPage extends ConsumerStatefulWidget {
  const ArticleDetailPage({super.key});

  @override
  ConsumerState<ArticleDetailPage> createState() => _ArticleDetailPageState();
}

class _ArticleDetailPageState extends ConsumerState<ArticleDetailPage> {
  String title = '''Beyond 'baby brain': Pregnancy rewires mothers' grey matter for several years. That's a good thing''';
  List<String> aritcleParagraphs = [
    'Ever since I gave birth to my second child, I find myself wandering into rooms and forgetting why I needed to be there. I was in the middle of a task, but what that task was escapes me.',
    '''Many new mothers will relate to my experience, I'm sure. Sleepless nights coupled with juggling all of life's other tasks can create a heavy mental load that slows down our mental cogs. But there is something fundamentally more dramatic going on in our heads during pregnancy and the months after giving birth.''',
    '''A slew of new studies suggests that, rather than "baby brain" being a consequence of too little sleep, the brains of new mothers are rewired in ways that lasts not just months but potentially several years.  ''',
    '''What's more, researchers increasingly believe that these drastic changes might be beneficial. Instead of making me stupider, the rewiring is thought to actually declutter my mind, helping new mothers like me bond with our infants. ''',
  ];
  String _selectedText = '';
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
    AppColors colors = AppColors.colorWithTheme(ref.watch(AppProvider.themeMode));
    AppAssets assets = AppAssets.assetsWithTheme(ref.watch(AppProvider.themeMode));
    return Material(
      color: colors.background,
      child: _main(colors, assets)
    );
  }

  Widget _main(AppColors colors, AppAssets assets) {
    final sizes = AppSizes.of(context);
    return Container(
      width: sizes.screenWidth,
      height: sizes.screenHeight,
      child: Stack(
        children: [
          CustomScrollView(
            slivers: _getSlivers(colors, assets),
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
                    onPressed: () => appEventBus.fire(const ShowFavoriteAnimationEvent()),
                    child: Icon(
                        Icons.favorite_border,
                        color: colors.textPrimary,
                        fontWeight: .w500,
                        size: 22,
                      )
                  )
                ],
              ),
            ),
          ),
        ],
      )
    );
  }

  List<Widget> _getSlivers(AppColors colors, AppAssets assets) {
    final sizes = AppSizes.of(context);
    List<Widget> list = [];
    list.add(
      SliverToBoxAdapter(
        child: SizedBox(
          height: sizes.navigationBarHeight + sizes.safeTop + 10,
        ),
      )
    );
    list.add(
      SliverToBoxAdapter(
        child: _articleTitleSection(colors, assets),
      )
    );
    aritcleParagraphs.map((el) => {
      list.add(SliverToBoxAdapter(
        child: _articleParagraphView(colors, assets, content: el),
      ))
    }).toList();
    list.add(
      SliverToBoxAdapter(
        child: SizedBox(height: sizes.safeBottom + 15,),
      )
    );
    return list;
  }

  Widget _articleTitleSection(AppColors colors, AppAssets assets) {
    final sizes = AppSizes.of(context);
    double imageWidth = sizes.screenWidth - sizes.pageHorizontalPadding * 2;
    double imageHeight = imageWidth * 0.6;
    return LayoutBuilder(
      builder:(context, constraints){
        return Container(
          padding: .symmetric(horizontal: sizes.pageHorizontalPadding),
          child: Column(
            children: [
              CommonRoundedContainer(
                width: imageWidth,
                height: imageHeight,
                cornerRadius: 16,
                backgroundColor: colors.textPrimary.withAlpha(20),
              ),
              SizedBox(
                height: 10,
              ),
              SelectionArea(
                child: ArtText(
                  title,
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
              
              SizedBox(
                height: 12,
              ),
              Row(
                  mainAxisAlignment: .center,
                  textBaseline: .alphabetic,
                  children: [
                    CommonText(
                      '259 words',
                      color: colors.textPrimary,
                      fontWeight: .w500,
                      type: .medium,
                    ),
                    Spacer(),
                    CommonText(
                      'level · A1',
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

  Widget _articleParagraphView(AppColors color, AppAssets assets, {required String content}) {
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
          maxLines: 999,
          type: .large,
        ),
        onSelectionChanged: (value) {
          setState(() {
            _selectedText = value?.plainText ?? '';
          });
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
                  _onPressedTranslateMenu(_selectedText, color);
                },
              ),
            ],
          );
        },
      ),
    );
  }

  void _onPressedTranslateMenu(String word, AppColors colors) async {
    final capitalized = word.isEmpty
    ? word
    : word[0].toUpperCase() + word.substring(1);
    await CommonPopupView.present(
      Container(
        margin: EdgeInsets.only(top: 45),
        padding: .symmetric(horizontal: 20),
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Row(
                children: [
                  CommonText(
                    '翻译',
                    color: colors.textPrimary,
                    fontWeight: .w400,
                    type: .xlarge,
                  ),
                  Spacer(),
                  CommonOpacityButton(
                    child: Row(
                      children: [
                        Icon(
                          Icons.book_outlined,
                          color: colors.textPrimary,
                          fontWeight: .w400,
                          size: 25,
                        ),
                      ],
                    )
                  )
                ],
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 15,
              ),
            ),
            SliverToBoxAdapter(
              child: Row(
                children: [
                  CommonText(
                    capitalized,
                    color: colors.textPrimary,
                    fontWeight: .bold,
                    type: .headline,
                    enableTextScaling: false,
                  ),
                  Spacer(),
                  CommonOpacityButton(
                    onPress: () => _speakWord(word),
                    child: Icon(
                      Icons.play_circle_rounded,
                      color: colors.green,
                      fontWeight: .bold,
                      size: 38,
                    ),
                  ),

                ],
              ),
            ),

            SliverToBoxAdapter(
              child: _wordTypeSectionView(colors, type: 'n.', translate: '名词占位，可能有多个翻译'),
            ),
            SliverToBoxAdapter(
              child: SizedBox(height: 10,),
            ),
            SliverToBoxAdapter(
              child: _wordTypeSectionView(colors, type: 'adj.', translate: '形容词占位，可能有多个翻译'),
            ),
          ],
        ),
      ),
      type: .half
    );
    await _wordTts.stop();
  }

  Widget _wordTypeSectionView(AppColors colors, {required String type, required String translate}) {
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
          color: colors.textPrimary,
          fontWeight: .normal,
          type: .large,
        ),
      ],
    );
  }

  void _onPressedSettingButton() {
    CommonPopupView.present(
      Container(
        color: Colors.amber,
      ),
      type: .half,
    );
  }
}