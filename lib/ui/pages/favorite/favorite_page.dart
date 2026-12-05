import 'package:flutter/material.dart';
import 'package:flutter_english_reader/model/reiverpod/app_config.dart';
import 'package:flutter_english_reader/ui/widgets/naviagtor/common_navigation_bar.dart';
import 'package:flutter_english_reader/utils/assets.dart';
import 'package:flutter_english_reader/utils/colors.dart';
import 'package:flutter_english_reader/utils/sizes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class FavoritePage extends ConsumerStatefulWidget {
  const FavoritePage({super.key});

  @override
  ConsumerState<FavoritePage> createState() => _FavoritePageState();
}

class _FavoritePageState extends ConsumerState<FavoritePage> {
  @override
  Widget build(BuildContext context) {
    AppColors colors = AppColors.colorWithTheme(ref.watch(AppProvider.themeMode));
    AppAssets assets = AppAssets.assetsWithTheme(ref.watch(AppProvider.themeMode));
    return Material(
      color: colors.background,
      child: _main(colors, assets),
    );
  }

  Widget _main(AppColors colors , AppAssets assets) {
    final sizes = AppSizes.of(context);
    return SizedBox(
      width: sizes.screenWidth,
      height: sizes.screenHeight,
      child: Stack(
        children: [
          Align(
            alignment: .topCenter,
            child: CommonNavigationBar(
              leadingTitle: "收藏",
            ),
          )
        ],
      ),
    );
  }

  Widget _profileSectionView() {
    return Container();
  }
}