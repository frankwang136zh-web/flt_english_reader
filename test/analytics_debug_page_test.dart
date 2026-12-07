import 'package:flutter_english_reader/model/riverpods/app_config.dart';
import 'package:flutter_english_reader/utils/common_text_theme.dart';
import 'package:flutter_english_reader/utils/common_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:flutter_english_reader/services/analytics/analytics_repository.dart';
import 'package:flutter_english_reader/services/analytics/analytics_service.dart';
import 'package:flutter_english_reader/ui/pages/debug/analytics_debug_page.dart';

class _PanelRepository extends AnalyticsRepository {
  _PanelRepository(this.opens)
    : super(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
  final int opens;
  @override
  Future<Map<String, Object?>> snapshot() async => {
    'pending': 0,
    'received': opens,
    'queue': <Map<String, Object?>>[],
    'recent': <Map<String, Object?>>[],
    'logs': <Map<String, Object?>>[],
    'daily': <Map<String, Object?>>[],
    'funnel': {
      'opens': opens,
      'engaged': opens == 0 ? 0 : 6,
      'finishes': opens == 0 ? 0 : 3,
    },
  };
}

const _textTheme = CommonTextTheme(
  xsmall: TextStyle(fontSize: 10),
  small: TextStyle(fontSize: 12),
  medium: TextStyle(fontSize: 14),
  large: TextStyle(fontSize: 16),
  xlarge: TextStyle(fontSize: 18),
  xxlarge: TextStyle(fontSize: 22),
  headline: TextStyle(fontSize: 32),
);

Widget _panel(AnalyticsService analytics, {double scale = 1}) => ProviderScope(
  overrides: [
    analyticsProvider.overrideWithValue(analytics),
    AppProvider.themeMode.overrideWithValue(Brightness.light),
  ],
  child: MaterialApp(
    theme: ThemeData(extensions: const [_textTheme]),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(scale)),
      child: child!,
    ),
    home: const AnalyticsDebugPage(),
  ),
);

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await CommonStorage.preInit();
  });

  for (final opens in [0, 10]) {
    testWidgets('debug panel renders funnel at narrow width (opens=$opens)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final analytics = AnalyticsService(
        repository: _PanelRepository(opens),
        deviceId: 'test',
        ownerId: () => 'guest:local',
      );
      await tester.pumpWidget(_panel(analytics));
      await tester.pumpAndSettle();
      expect(find.text('埋点与漏斗'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('阅读漏斗'), 180);
      await tester.pumpAndSettle();
      expect(find.text('1. 打开文章'), findsOneWidget);
      if (opens > 0) {
        await tester.scrollUntilVisible(find.text('3 次 · 30.0%'), 100);
        expect(find.text('3 次 · 30.0%'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      analytics.dispose();
    });
  }

  testWidgets('mode buttons support large text on narrow screens', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final analytics = AnalyticsService(
      repository: _PanelRepository(10),
      deviceId: 'test',
      ownerId: () => 'guest:local',
    );
    await tester.pumpWidget(_panel(analytics, scale: 1.5));
    await tester.pumpAndSettle();
    for (final mode in MockUploadMode.values) {
      final button = find.byKey(ValueKey('analytics-mode-${mode.name}'));
      await Scrollable.ensureVisible(tester.element(button), alignment: 0.4);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(analytics.mode, mode);
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox());
    analytics.dispose();
  });

  testWidgets(
    'manual and repeated service refreshes keep setState synchronous',
    (tester) async {
      final analytics = AnalyticsService(
        repository: _PanelRepository(10),
        deviceId: 'test',
        ownerId: () => 'guest:local',
      );
      await tester.pumpWidget(_panel(analytics));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.refresh));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (var index = 0; index < 3; index++) {
        analytics.setMode(MockUploadMode.normal);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox());
      analytics.setMode(MockUploadMode.offline);
      expect(tester.takeException(), isNull);
      analytics.dispose();
    },
  );
}
