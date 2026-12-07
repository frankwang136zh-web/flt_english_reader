import 'package:flutter/material.dart';
import 'package:flutter_english_reader/ui/widgets/naviagtor/common_navigation_bar.dart';
import 'package:flutter_english_reader/utils/common_storage.dart';
import 'package:flutter_english_reader/utils/common_text_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('center title has bounded height and avoids trailing controls', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await CommonStorage.preInit();
    await tester.binding.setSurfaceSize(const Size(393, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var tapped = false;
    await tester.pumpWidget(
      ProviderScope(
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
          home: Scaffold(
            body: Align(
              alignment: Alignment.topCenter,
              child: CommonNavigationBar(
                centerTitle: '生词本',
                backType: NavigationBarBackType.back,
                tralingChild: Row(
                  children: [
                    IconButton(
                      onPressed: () => tapped = true,
                      icon: const Icon(Icons.settings),
                    ),
                    const SizedBox(width: 20),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getCenter(find.text('生词本')).dx, closeTo(393 / 2, 0.1));
    expect(tester.getSize(find.byType(CommonNavigationBar)).height, 50);
    await tester.tap(find.byIcon(Icons.settings));
    expect(tapped, isTrue);
    expect(find.byType(CustomScrollView), findsNothing);
  });
}
