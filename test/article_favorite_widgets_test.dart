import 'package:flutter_english_reader/ui/widgets/common/circle_progress_view.dart';
import 'package:flutter_english_reader/model/riverpods/reading_progress_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_english_reader/model/models/article_model.dart';
import 'package:flutter_english_reader/model/riverpods/article_favorites_provider.dart';
import 'package:flutter_english_reader/services/db_manager.dart';
import 'package:flutter_english_reader/ui/pages/favorite/favorite_page.dart';
import 'package:flutter_english_reader/ui/widgets/common/article_favorite_button.dart';
import 'package:flutter_english_reader/utils/common_storage.dart';
import 'package:flutter_english_reader/utils/common_text_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FavoriteDatabase extends DBManager {
  _FavoriteDatabase()
    : super.forTesting(factory: databaseFactoryFfi, path: ':memory:');
  final List<ArticleModel> rows = [];
  @override
  Future<List<ArticleModel>> getFavoriteArticles({
    required String ownerId,
  }) async => List.of(rows);
  @override
  Future<void> addArticleFavorite({
    required String ownerId,
    required ArticleModel article,
  }) async {
    rows.add(article);
  }

  @override
  Future<void> deleteArticleFavorite(
    String articleId, {
    required String ownerId,
  }) async {
    rows.removeWhere((article) => article.id == articleId);
  }
}

void main() {
  testWidgets('shared buttons and favorite page update after SQL operations', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await CommonStorage.preInit();
    final database = _FavoriteDatabase();
    final article = ArticleModel(
      'id',
      'tech',
      'A1',
      'Example Article',
      'Example content',
      null,
      50,
      '',
      '',
    );
    var index = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          articleFavoritesDatabaseProvider.overrideWithValue(database),
          readingProgressDatabaseProvider.overrideWithValue(database),
        ],
        child: MaterialApp(
          theme: ThemeData(
            extensions: const [
              CommonTextTheme(
                xsmall: TextStyle(fontSize: 10),
                small: TextStyle(fontSize: 12),
                medium: TextStyle(fontSize: 14),
                large: TextStyle(fontSize: 16),
                xlarge: TextStyle(fontSize: 18),
                xxlarge: TextStyle(fontSize: 22),
                headline: TextStyle(fontSize: 32),
              ),
            ],
          ),
          home: StatefulBuilder(
            builder: (context, setState) => Scaffold(
              body: Column(
                children: [
                  Row(
                    children: [
                      TextButton(
                        onPressed: () => setState(() => index = 0),
                        child: const Text('Home'),
                      ),
                      TextButton(
                        onPressed: () => setState(() => index = 1),
                        child: const Text('Favorites'),
                      ),
                    ],
                  ),
                  Expanded(
                    child: IndexedStack(
                      index: index,
                      children: [
                        Row(
                          children: [
                            ArticleFavoriteButton(
                              article: article,
                              color: Colors.black,
                              activeColor: Colors.red,
                            ),
                            ArticleFavoriteButton(
                              article: article,
                              color: Colors.black,
                              activeColor: Colors.red,
                            ),
                          ],
                        ),
                        const FavoritePage(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.favorite_border), findsNWidgets(2));
    await tester.tap(find.byIcon(Icons.favorite_border).first);
    await tester.pumpAndSettle();
    expect(database.rows, hasLength(1));
    expect(find.byIcon(Icons.favorite), findsNWidgets(2));
    await tester.tap(find.text('Favorites'));
    await tester.pumpAndSettle();
    expect(find.text('Example Article'), findsOneWidget);
    expect(find.text('50 words'), findsOneWidget);
    expect(find.byType(ArticleFavoriteButton), findsOneWidget);
    expect(find.text('Example content'), findsOneWidget);
    expect(find.byType(CircleProgressView), findsNothing);
    expect(find.text('已阅读 0%'), findsNothing);
    await tester.tap(find.byIcon(Icons.favorite));
    await tester.pumpAndSettle();
    expect(database.rows, isEmpty);
    expect(find.text('还没有收藏文章'), findsOneWidget);
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.favorite_border), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
