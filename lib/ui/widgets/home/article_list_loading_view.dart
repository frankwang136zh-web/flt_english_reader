import 'package:flutter/material.dart';
import 'package:flutter_english_reader/model/riverpods/app_config.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_rounded_container.dart';
import 'package:flutter_english_reader/utils/colors.dart';
import 'package:flutter_english_reader/utils/sizes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shimmer/shimmer.dart';

class ArticleListLoadingView extends ConsumerStatefulWidget {
  const ArticleListLoadingView({
    super.key,
    this.backgroundColor,
    this.baseColor,
    this.highlightColor,
  });

  /// 卡片固定背景，不参与 shimmer。
  final Color? backgroundColor;
  final Color? baseColor;
  final Color? highlightColor;

  @override
  ConsumerState<ArticleListLoadingView> createState() =>
      _ArticleListLoadingViewState();
}

class _ArticleListLoadingViewState
    extends ConsumerState<ArticleListLoadingView> {
  @override
  Widget build(BuildContext context) {
    final colors = AppColors.colorWithTheme(ref.watch(AppProvider.themeMode));
    final sizes = AppSizes.of(context);
    final background = widget.backgroundColor ?? colors.card;
    final base =
        widget.baseColor ??
        Color.alphaBlend(
          colors.textPrimary.withValues(alpha: 0.08),
          background,
        );
    final highlight =
        widget.highlightColor ??
        Color.alphaBlend(
          colors.textPrimary.withValues(alpha: 0.025),
          background,
        );
    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        sizes.pageHorizontalPadding,
        10,
        sizes.pageHorizontalPadding,
        10,
      ),
      itemCount: 2,
      separatorBuilder: (context, index) => const SizedBox(height: 10),
      itemBuilder: (context, index) => CommonRoundedContainer(
        cornerRadius: 12,
        backgroundColor: background,
        child: Shimmer.fromColors(
          baseColor: base,
          highlightColor: highlight,
          enabled: !MediaQuery.disableAnimationsOf(context),
          child: Column(
            crossAxisAlignment: .start,
            children: [
              const AspectRatio(
                aspectRatio: 1 / 0.6,
                child: ColoredBox(color: Colors.white),
              ),
              Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: .start,
                  spacing: 10,
                  children: [
                    Container(
                      width: double.infinity,
                      height: 25,
                      color: Colors.white,
                    ),
                    const FractionallySizedBox(
                      widthFactor: 0.5,
                      child: SizedBox(
                        height: 25,
                        child: ColoredBox(color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
