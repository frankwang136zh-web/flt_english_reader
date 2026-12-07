import 'package:flutter/material.dart';
import 'package:flutter_english_reader/model/models/home_list_article_display_model.dart';
import 'package:flutter_english_reader/model/riverpods/app_config.dart';
import 'package:flutter_english_reader/model/riverpods/reading_history_provider.dart';
import 'package:flutter_english_reader/model/riverpods/reading_progress_provider.dart';
import 'package:flutter_english_reader/services/common_navigator_service.dart';
import 'package:flutter_english_reader/ui/pages/today/article_detail_page.dart';
import 'package:flutter_english_reader/ui/widgets/article/article_record_list_item.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_scale_button.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_text.dart';
import 'package:flutter_english_reader/ui/widgets/naviagtor/common_navigation_bar.dart';
import 'package:flutter_english_reader/utils/colors.dart';
import 'package:flutter_english_reader/utils/sizes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';

class ReadingHistoryPage extends ConsumerStatefulWidget {
  const ReadingHistoryPage({super.key});

  @override
  ConsumerState<ReadingHistoryPage> createState() => _ReadingHistoryPageState();
}

class _ReadingHistoryPageState extends ConsumerState<ReadingHistoryPage> {
  Future<void> _reload() async {
    await ref.read(readingRecordsProvider.notifier).reload();
    ref.invalidate(readingHistoryArticlesProvider);
    await ref.read(readingHistoryArticlesProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.colorWithTheme(ref.watch(AppProvider.themeMode));
    final sizes = AppSizes.of(context);
    final history = ref.watch(readingHistoryProvider);
    final records = ref.watch(readingRecordsProvider);
    return Material(
      color: colors.background,
      child: Stack(
        children: [
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: sizes.pageHorizontalPadding,
            ),
            child: RefreshIndicator(
              onRefresh: _reload,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: sizes.safeTop + sizes.navigationBarHeight + 10,
                    ),
                  ),
                  if (records.isLoading)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else
                    history.when(
                      skipLoadingOnReload: true,
                      loading: () => const SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(child: CircularProgressIndicator()),
                      ),
                      error: (error, stack) => SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: TextButton(
                            onPressed: _reload,
                            child: const Text('阅读记录加载失败，点击重试'),
                          ),
                        ),
                      ),
                      data: (items) => _listSliver(colors, items),
                    ),
                  SliverToBoxAdapter(
                    child: SizedBox(height: sizes.safeBottom + 20),
                  ),
                ],
              ),
            ),
          ),
          Align(
            alignment: .topCenter,
            child: LiquidGlassScrollEdge(
              color: colors.background,
              height: sizes.navigationBarHeight + sizes.safeTop,
              edge: .top,
            ),
          ),
          Align(
            alignment: .topCenter,
            child: CommonNavigationBar(backType: .back, centerTitle: '阅读记录'),
          ),
        ],
      ),
    );
  }

  Widget _listSliver(AppColors colors, List<HomeArticleDisplayItem> items) {
    if (items.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: CommonText(
            '还没有阅读记录',
            color: colors.textSecondary,
            type: .large,
          ),
        ),
      );
    }
    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final item = items[index];
          return Padding(
            key: ValueKey(item.articleInfo.id),
            padding: const EdgeInsets.only(bottom: 15),
            child: CommonScaleButton(
              onPress: () => CommonNavigatorService.instance.push(
                ArticleDetailPage.single(
                  article: item,
                  source: ArticleDetailSource.readingHistory,
                ),
              ),
              child: ArticleRecordListItem(item: item),
            ),
          );
        },
        childCount: items.length,
        findChildIndexCallback: (key) {
          if (key is! ValueKey<String>) return null;
          final index = items.indexWhere(
            (item) => item.articleInfo.id == key.value,
          );
          return index < 0 ? null : index;
        },
      ),
    );
  }
}
