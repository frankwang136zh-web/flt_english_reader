import 'package:flutter_english_reader/ui/widgets/common/article_favorite_button.dart';
import 'package:flutter_english_reader/ui/widgets/article/article_transition.dart';
import 'package:flutter_english_reader/model/models/article_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_english_reader/model/riverpods/app_config.dart';
import 'package:flutter_english_reader/ui/widgets/common/art_text.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_rounded_container.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_text.dart';
import 'package:flutter_english_reader/utils/colors.dart';
import 'package:flutter_english_reader/utils/sizes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ArticleItemView extends ConsumerStatefulWidget {
  final ArticleModel articleModel;
  final Object? heroScope;
  final int heroIndex;
  final Animation<double>? transitionAnimation;
  final Key? metadataKey;
  const ArticleItemView({
    super.key,
    required this.articleModel,
    this.heroScope,
    this.heroIndex = 0,
    this.transitionAnimation,
    this.metadataKey,
  });

  @override
  ConsumerState<ArticleItemView> createState() => _ArticleItemViewState();
}

class _ArticleItemViewState extends ConsumerState<ArticleItemView> {
  late double imageHeight;
  late double imageWidth;

  @override
  void initState() {
    super.initState();
  }

  void _prepareContentSizes(AppSizes sizes) {
    imageWidth = sizes.screenWidth - sizes.pageHorizontalPadding * 2;
    imageHeight = imageWidth * 0.6;
  }

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    AppColors colors = AppColors.colorWithTheme(
      ref.watch(AppProvider.themeMode),
    );
    _prepareContentSizes(sizes);
    return CommonRoundedContainer(
      backgroundColor: colors.card,
      // padding: .symmetric(horizontal: 10),
      cornerRadius: 12,
      child: Column(
        mainAxisSize: .min,
        mainAxisAlignment: .start,
        crossAxisAlignment: .start,
        children: [
          ArticleImageHero(
            scope: widget.heroScope,
            index: widget.heroIndex,
            imageUrl: widget.articleModel.posterLandscape,
            width: imageWidth,
            height: imageHeight,
            backgroundColor: colors.textPrimary.withAlpha(20),
            isDetail: false,
          ),
          Padding(
            padding: .symmetric(horizontal: 12),
            child: Column(
              crossAxisAlignment: .start,
              children: [
                SizedBox(height: 8),
                ArticleHero(
                  scope: widget.heroScope,
                  index: widget.heroIndex,
                  part: 'title',
                  child: ArtText(
                    widget.articleModel.title,
                    lineHeight: 1.1,
                    color: colors.textPrimary,
                    type: .xxlarge,
                    maxLines: 3,
                  ),
                ),
                ArticleCardContentFade(
                  key: widget.metadataKey,
                  animation: widget.transitionAnimation,
                  child: ArticleCardMetadata(article: widget.articleModel),
                ),
              ],
            ),
          ),
          SizedBox(height: 10),
        ],
      ),
    );
  }

  String testContent =
      '''Mothers experience profound changes in their brains during pregnancy and after birth that declutters their grey matter to prepare them for parenthood.Ever since I gave birth to my second child, I find myself wandering into rooms and forgetting why I needed to be there. I was in the middle of a task, but what that task was escapes me.Many new mothers will relate to my experience, I'm sure. Sleepless nights coupled with juggling all of life's other tasks can create a heavy mental load that slows down our mental cogs. But there is something fundamentally more dramatic going on in our heads during pregnancy and the months after giving birth.A slew of new studies suggests that, rather than "baby brain" being a consequence of too little sleep, the brains of new mothers are rewired in ways that lasts not just months but potentially several years.' What's more, researchers increasingly believe that these drastic changes might be beneficial. Instead of making me stupider, the rewiring is thought to actually declutter my mind, helping new mothers like me bond with our infants. ''';
}

/// 首页卡片与退场可见层复用相同内容；没有 Hero，始终保留卡片坐标。
class ArticleCardMetadata extends ConsumerWidget {
  const ArticleCardMetadata({super.key, required this.article});
  final ArticleModel article;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors(ref.watch(AppProvider.themeMode));
    return Column(
      children: [
        const SizedBox(height: 5),
        CommonText(
          article.content,
          color: colors.textSecondary,
          type: .medium,
          maxLines: 2,
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: .center,
          textBaseline: .alphabetic,
          children: [
            CommonText(
              '${article.totalWords} words',
              color: colors.textPrimary,
              fontWeight: .w500,
              type: .medium,
            ),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 10),
              height: 12,
              width: 1,
              color: colors.textSecondary,
            ),
            CommonText(
              'level · ${article.level}',
              color: colors.textPrimary,
              fontWeight: .w500,
              type: .medium,
            ),
            const Spacer(),
            ArticleFavoriteButton(
              article: article,
              color: colors.textPrimary,
              activeColor: colors.red,
              size: 25,
            ),
          ],
        ),
      ],
    );
  }
}
