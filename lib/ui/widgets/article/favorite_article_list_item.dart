import 'package:flutter/material.dart';
import 'package:flutter_english_reader/model/models/article_model.dart';
import 'package:flutter_english_reader/model/riverpods/app_config.dart';
import 'package:flutter_english_reader/ui/widgets/common/article_favorite_button.dart';
import 'package:flutter_english_reader/ui/widgets/common/art_text.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_text.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_rounded_container.dart';
import 'package:flutter_english_reader/utils/colors.dart';
import 'package:flutter_english_reader/utils/sizes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 收藏文章卡片，展示收藏按钮及两行正文预览。
class FavoriteArticleListItem extends ConsumerWidget {
  const FavoriteArticleListItem({super.key, required this.article});
  final ArticleModel article;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.colorWithTheme(ref.watch(AppProvider.themeMode));
    final sizes = AppSizes.of(context);
    final imageWidth = sizes.screenWidth / 5 * 2;
    final imageHeight = imageWidth * 1.25;
    return SizedBox(
      height: imageHeight,
      child: Row(
        children: [
          CommonRoundedContainer(
            width: sizes.screenWidth / 5 * 2,
            height: imageHeight,
            cornerRadius: 12,
            backgroundColor: colors.textPrimary.withAlpha(20),
            child: Stack(
              children: [
                Positioned.fill(
                  child: Image.network(
                    article.posterPortait,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stack) => Icon(
                      Icons.article_outlined,
                      color: colors.textSecondary,
                    ),
                  ),
                ),
                Align(
                  alignment: .bottomRight,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 15, bottom: 10),
                    child: ArticleFavoriteButton(
                      article: article,
                      color: colors.textPrimary,
                      activeColor: colors.red,
                      size: 32,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Container(
              margin: .only(left: 20),
              child: Column(
                mainAxisAlignment: .start,
                crossAxisAlignment: .start,
                spacing: 8,
                children: [
                  ArtText(
                    article.title,
                    type: .xxlarge,
                    maxLines: 5,
                    lineHeight: 1.1,
                  ),
                  CommonText(
                    article.content,
                    maxLines: 2,
                    type: .medium,
                    lineHeight: 1.2,
                    color: colors.textSecondary,
                  ),
                  Spacer(),
                  Row(
                    children: [
                      CommonText(
                        '${article.totalWords} words',
                        maxLines: 2,
                        type: .medium,
                        color: colors.textPrimary,
                        fontWeight: .w500,
                      ),
                      Spacer(),
                      CommonText(
                        'level · ${article.level}',
                        maxLines: 2,
                        type: .medium,
                        color: colors.textPrimary,
                        fontWeight: .w500,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
