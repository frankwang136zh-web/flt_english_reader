import 'package:flutter_english_reader/model/riverpods/home_provider.dart';
import 'package:flutter_english_reader/utils/common_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'loads stored level, filters categories and replaces repeated loads',
    () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await CommonStorage.preInit();
      final notifier = HomeStateNotifier(
        HomeState.createDefault(),
        networkCheck: () async => true,
      );
      addTearDown(notifier.dispose);

      await notifier.fetchAllTabs();
      expect(notifier.state.tabs, hasLength(5));
      expect(notifier.state.categoryList, isEmpty);
      expect(notifier.state.loading, isFalse);
      final allRequest = notifier.fetchArticleList('all');
      expect(notifier.state.loadingCategories, contains('all'));
      expect(notifier.state.loading, isFalse);
      await Future.wait([allRequest, notifier.fetchArticleList('all')]);
      expect(notifier.state.categoryList, hasLength(1));
      expect(notifier.state.loadingCategories, isEmpty);
      await notifier.fetchArticleList('tech');
      final articles = notifier.state.categoryList
          .firstWhere((item) => item.category == 'tech')
          .data;
      expect(articles, hasLength(5));
      expect(articles.first.articleInfo.id, 'a1_tech_01');
      expect(articles.every((item) => item.articleInfo.level == 'A1'), isTrue);
      expect(articles.every((item) => item.recordModel == null), isTrue);
      expect(articles.first.articleInfo.posterPortait, contains('/480/720'));

      storage.setCurrentArticleLevel('C2');
      await notifier.fetchArticleList('business');
      expect(notifier.state.categoryList, hasLength(3));
      expect(notifier.state.categoryList.last.data, hasLength(5));
      expect(
        notifier.state.categoryList.last.data.every(
          (item) =>
              item.articleInfo.category == 'business' &&
              item.articleInfo.level == 'C2',
        ),
        isTrue,
      );

      await notifier.fetchArticleList('tech');
      expect(notifier.categoryData('tech')!.level, 'A1');
      await notifier.fetchArticleList('tech', refresh: true);
      expect(notifier.state.categoryList, hasLength(3));
      expect(
        notifier.state.categoryList
            .firstWhere((item) => item.category == 'tech')
            .data
            .first
            .articleInfo
            .level,
        'C2',
      );
      await notifier.fetchArticleList('tech', page: 1);
      expect(notifier.categoryData('tech')!.data, hasLength(10));
      expect(notifier.categoryData('tech')!.page, 1);
      expect(notifier.categoryData('tech')!.hasMore, isFalse);
      expect(
        notifier
            .categoryData('tech')!
            .data
            .map((e) => e.articleInfo.id)
            .toSet(),
        hasLength(10),
      );
      await notifier.fetchArticleList('tech', page: 2);
      expect(notifier.categoryData('tech')!.data, hasLength(10));
      await notifier.fetchArticleList('tech', refresh: true);
      expect(notifier.categoryData('tech')!.data, hasLength(5));
      expect(notifier.categoryData('tech')!.page, 0);
      expect(notifier.categoryData('tech')!.hasMore, isTrue);
      await notifier.fetchArticleList('all', refresh: true);
      await notifier.fetchArticleList('all', page: 1);
      expect(notifier.categoryData('all')!.data, hasLength(10));
      expect(notifier.categoryData('all')!.hasMore, isFalse);
      expect(notifier.state.loading, isFalse);
    },
  );
  test(
    'cached articles survive offline refresh without changing timestamp',
    () async {
      await CommonStorage.preInit();
      var online = true;
      final first = HomeStateNotifier(
        HomeState.createDefault(),
        networkCheck: () async => online,
      );
      addTearDown(first.dispose);
      await first.fetchAllTabs();
      await first.fetchArticleList('daily', refresh: true);
      final saved = first.categoryData('daily')!;
      final restarted = HomeStateNotifier(
        HomeState.createDefault(),
        networkCheck: () async => online,
      );
      addTearDown(restarted.dispose);
      online = false;
      await restarted.fetchAllTabs();
      expect(
        restarted.categoryData('daily')!.data.first.articleInfo.id,
        saved.data.first.articleInfo.id,
      );
      expect(restarted.pendingCacheRefresh, contains('daily'));
      await restarted.fetchArticleList('daily');
      await expectLater(
        restarted.fetchArticleList('daily', refresh: true),
        throwsException,
      );
      expect(restarted.categoryData('daily')!.updatedAt, saved.updatedAt);
      expect(restarted.categoryData('daily')!.data.length, saved.data.length);
      expect(restarted.state.loadingCategories, isEmpty);
    },
  );
  test('offline first load ends loading and leaves no fake cache', () async {
    final storage = await CommonStorage.preInit();
    await storage.prefs!.remove('home_articles_v1_culture');
    final notifier = HomeStateNotifier(
      HomeState.createDefault(),
      networkCheck: () async => false,
    );
    addTearDown(notifier.dispose);
    await notifier.fetchAllTabs();
    await expectLater(notifier.fetchArticleList('culture'), throwsException);
    expect(notifier.categoryData('culture'), isNull);
    expect(notifier.state.loadingCategories, isEmpty);
    expect(storage.get<String>('home_articles_v1_culture'), isNull);
  });
}
