import 'package:flutter_english_reader/model/reiverpod/home_privider.dart';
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
      final notifier = HomeStateNotifier(HomeState.createDefault());
      addTearDown(notifier.dispose);

      await notifier.fetchArticleList('tech');
      final articles = notifier.state.categoryList.single.data;
      expect(articles, hasLength(5));
      expect(articles.first.articleInfo.id, 'a1_tech_01');
      expect(articles.every((item) => item.articleInfo.level == 'A1'), isTrue);
      expect(
        articles.every((item) => !item.isHistory && item.progress == 0),
        isTrue,
      );
      expect(articles.first.articleInfo.posterPortait, contains('/480/720'));

      storage.setCurrentArticleLevel('C2');
      await notifier.fetchArticleList('business');
      expect(notifier.state.categoryList, hasLength(2));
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
      expect(notifier.state.categoryList, hasLength(2));
      expect(
        notifier.state.categoryList.first.data.first.articleInfo.level,
        'C2',
      );
      await notifier.fetchArticleList('all');
      expect(notifier.state.categoryList.last.data, hasLength(5));
      expect(notifier.state.loading, isFalse);
    },
  );
}
