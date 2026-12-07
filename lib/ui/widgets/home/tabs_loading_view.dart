import 'package:flutter/material.dart';
import 'package:flutter_english_reader/model/riverpods/app_config.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_rounded_container.dart';
import 'package:flutter_english_reader/utils/colors.dart';
import 'package:flutter_english_reader/utils/sizes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shimmer/shimmer.dart';

class TabsLoadingView extends ConsumerStatefulWidget {
  const TabsLoadingView({super.key});

  @override
  ConsumerState<TabsLoadingView> createState() => _TabsLoadingViewState();
}

class _TabsLoadingViewState extends ConsumerState<TabsLoadingView> {
  @override
  Widget build(BuildContext context) {
    AppColors colors = AppColors.colorWithTheme(
      ref.watch(AppProvider.themeMode),
    );
    return Shimmer.fromColors(
      baseColor: colors.textPrimary.withAlpha(40),
      highlightColor: colors.background,
      child: _headerTabLoadingView(colors),
    );
  }

  Widget _headerTabLoadingView(AppColors colors) {
    final sizes = AppSizes.of(context);
    final width = (sizes.screenWidth - sizes.pageHorizontalPadding - 40) / 5;
    final height = sizes.tabBarHeight - 10;
    List<Widget> placeholderList = [];
    int index = 0;
    while (index < 5) {
      index++;
      placeholderList.add(
        CommonRoundedContainer(
          width: width,
          height: height,
          cornerRadius: height / 2,
          backgroundColor: colors.textPrimary.withAlpha(20),
        ),
      );
    }
    return Container(
      width: sizes.screenWidth,
      height: sizes.tabBarHeight,
      alignment: .center,
      child: Wrap(spacing: 10, children: placeholderList),
    );
  }
}
