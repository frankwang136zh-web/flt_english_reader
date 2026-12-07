import 'package:flutter_english_reader/ui/widgets/article/favorite_article_list_item.dart';
import 'package:flutter_english_reader/services/common_navigator_service.dart';
import 'package:flutter_english_reader/model/riverpods/reading_progress_provider.dart';
import 'package:flutter_english_reader/model/models/home_list_article_display_model.dart';
import 'package:flutter_english_reader/model/riverpods/article_favorites_provider.dart';
import 'package:flutter_english_reader/ui/pages/today/article_detail_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_english_reader/model/riverpods/app_config.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_scale_button.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_text.dart';
import 'package:flutter_english_reader/ui/widgets/naviagtor/common_navigation_bar.dart';
import 'package:flutter_english_reader/utils/assets.dart';
import 'package:flutter_english_reader/utils/colors.dart';
import 'package:flutter_english_reader/utils/sizes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';

class FavoritePage extends ConsumerStatefulWidget {
  const FavoritePage({super.key});

  @override
  ConsumerState<FavoritePage> createState() => _FavoritePageState();
}

class _FavoritePageState extends ConsumerState<FavoritePage> {
  @override
  Widget build(BuildContext context) {
    AppColors colors = AppColors.colorWithTheme(
      ref.watch(AppProvider.themeMode),
    );
    AppAssets assets = AppAssets.assetsWithTheme(
      ref.watch(AppProvider.themeMode),
    );
    return Material(color: colors.background, child: _main(colors, assets));
  }

  Widget _main(AppColors colors, AppAssets assets) {
    final sizes = AppSizes.of(context);
    return SizedBox(
      width: sizes.screenWidth,
      height: sizes.screenHeight,
      child: Stack(
        children: [
          _favroteListe(colors),
          Align(
            alignment: .topCenter,
            child: LiquidGlassScrollEdge(
              color: colors.background,
              edge: .top,
              height: sizes.navigationBarHeight + sizes.safeTop,
            ),
          ),
          Align(
            alignment: .topCenter,
            child: CommonNavigationBar(leadingTitle: "收藏"),
          ),
        ],
      ),
    );
  }

  Widget _favroteListe(AppColors colors) {
    final sizes = AppSizes.of(context);
    return Container(
      padding: .only(
        left: sizes.pageHorizontalPadding,
        right: sizes.pageHorizontalPadding,
      ),
      child: RefreshIndicator(
        onRefresh: () => ref.read(articleFavoritesProvider.notifier).reload(),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: _getSlivers(colors),
        ),
      ),
    );
  }

  List<Widget> _getSlivers(AppColors colors) {
    final sizes = AppSizes.of(context);
    List<Widget> slivers = [];
    slivers.add(
      SliverToBoxAdapter(
        child: SizedBox(height: sizes.navigationBarHeight + sizes.safeTop + 10),
      ),
    );
    final favorites = ref.watch(articleFavoritesProvider);
    final records = ref.watch(readingRecordsProvider).asData?.value ?? {};
    favorites.when(
      loading: () => slivers.add(
        const SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: CircularProgressIndicator()),
        ),
      ),
      error: (error, stack) => slivers.add(
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: TextButton(
              onPressed: () =>
                  ref.read(articleFavoritesProvider.notifier).reload(),
              child: const Text('收藏加载失败，点击重试'),
            ),
          ),
        ),
      ),
      data: (articles) {
        if (articles.isEmpty) {
          slivers.add(
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: CommonText(
                  '还没有收藏文章',
                  color: colors.textSecondary,
                  type: .large,
                ),
              ),
            ),
          );
          return;
        }
        slivers.add(
          SliverList(
            delegate: SliverChildBuilderDelegate((context, index) {
              final article = articles[index];
              return Padding(
                key: ValueKey(article.id),
                padding: const EdgeInsets.only(bottom: 15),
                child: CommonScaleButton(
                  onPress: () => CommonNavigatorService.instance.push(
                    ArticleDetailPage(
                      articleList: articles
                          .map(
                            (item) => HomeArticleDisplayItem(
                              articleInfo: item,
                              recordModel: records[item.id],
                              isFavorite: true,
                            ),
                          )
                          .toList(),
                      initialIndex: index,
                      source: ArticleDetailSource.favorites,
                    ),
                  ),
                  child: FavoriteArticleListItem(article: article),
                ),
              );
            }, childCount: articles.length),
          ),
        );
      },
    );
    slivers.add(
      SliverToBoxAdapter(
        child: SizedBox(
          height: sizes.safeBottom + sizes.bottomNavigationBarHeight + 20,
        ),
      ),
    );
    return slivers;
  }
}
