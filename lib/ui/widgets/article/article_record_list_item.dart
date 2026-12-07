import 'package:flutter/material.dart';
import 'package:flutter_english_reader/model/models/home_list_article_display_model.dart';
import 'package:flutter_english_reader/model/riverpods/app_config.dart';
import 'package:flutter_english_reader/ui/widgets/common/art_text.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_text.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_rounded_container.dart';
import 'package:flutter_english_reader/ui/widgets/common/circle_progress_view.dart';
import 'package:flutter_english_reader/utils/colors.dart';
import 'package:flutter_english_reader/utils/sizes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 阅读记录卡片，仅展示阅读进度，不含收藏按钮和正文预览。
class ArticleRecordListItem extends ConsumerStatefulWidget {
  const ArticleRecordListItem({super.key, required this.item});
  final HomeArticleDisplayItem item;

  @override
  ConsumerState<ArticleRecordListItem> createState() =>
      _ArticleRecordListItemState();
}

class _ArticleRecordListItemState extends ConsumerState<ArticleRecordListItem> {
  late final CircleProgressController _progress;

  @override
  void initState() {
    super.initState();
    _progress = CircleProgressController(
      progress: widget.item.recordModel?.progress ?? 0,
    );
  }

  @override
  void didUpdateWidget(covariant ArticleRecordListItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    _progress.updateProgress(widget.item.recordModel?.progress ?? 0);
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.colorWithTheme(ref.watch(AppProvider.themeMode));
    final article = widget.item.articleInfo;
    final record = widget.item.recordModel;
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
            child: Image.network(
              article.posterPortait,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stack) =>
                  Icon(Icons.article_outlined, color: colors.textSecondary),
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
                  Row(
                    spacing: 8,
                    children: [
                      if (record?.hasFinished ?? false)
                        Icon(
                          Icons.check_circle_rounded,
                          size: 25,
                          color: colors.green,
                        )
                      else
                        CircleProgressView(
                          controller: _progress,
                          radius: 12.5,
                          strokeWidth: 2.5,
                          backgroundColor: colors.textPrimary.withAlpha(20),
                          activeColor: colors.green,
                        ),
                      Flexible(
                        child: CommonText(
                          record?.hasFinished == true
                              ? '已读完'
                              : '已阅读 ${((record?.progress ?? 0) * 100).round()}%',
                          color: colors.textSecondary,
                          type: .medium,
                        ),
                      ),
                    ],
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
