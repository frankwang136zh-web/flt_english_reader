import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:flutter_english_reader/main.dart';
import 'package:flutter_english_reader/model/models/article_model.dart';
import 'package:flutter_english_reader/model/models/article_reading_record_model.dart';
import 'package:flutter_english_reader/model/riverpods/article_favorites_provider.dart';
import 'package:flutter_english_reader/model/riverpods/reading_progress_provider.dart';
import 'package:flutter_english_reader/model/riverpods/home_provider.dart';
import 'package:flutter_english_reader/services/db_manager.dart';
import 'package:flutter_english_reader/ui/main_tab_page.dart';
import 'package:flutter_english_reader/utils/common_storage.dart';

/// 启动测试隔离持久化；数据库行为由独立的数据库测试覆盖。
class _StartupDatabase extends DBManager {
  _StartupDatabase()
    : super.forTesting(factory: databaseFactoryFfi, path: ':memory:');

  @override
  Future<List<ArticleModel>> getFavoriteArticles({
    required String ownerId,
  }) async => [];

  @override
  Future<List<ArticleReadingRecordModel>> getAllReadingRecords({
    required String ownerId,
    bool includeDeleted = false,
  }) async => [];
}

void main() {
  testWidgets('App starts offline with initialized configuration', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await CommonStorage.preInit();
    final database = _StartupDatabase();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          articleFavoritesDatabaseProvider.overrideWithValue(database),
          readingProgressDatabaseProvider.overrideWithValue(database),
          HomeProvider.config.overrideWith(
            (ref) => HomeStateNotifier(
              HomeState.createDefault(),
              networkCheck: () async => false,
            ),
          ),
        ],
        child: const MyApp(),
      ),
    );
    // 首页有循环加载动画，启动验证只推进有限帧。
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).title,
      'English Reader',
    );
    expect(find.byType(MainTabPage), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
