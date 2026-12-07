import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_english_reader/model/enum_collections/app_tab_navigator.dart';
import 'package:flutter_english_reader/ui/widgets/naviagtor/common_bottom_navigator.dart';
import 'package:flutter_english_reader/utils/common_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final width in [320.0, 393.0, 800.0]) {
    testWidgets('search expands without overflow at width $width', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(width, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({});
      await CommonStorage.preInit();
      var selected = AppTabNavigatorType.favorite;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: StatefulBuilder(
              builder: (context, setState) {
                return Scaffold(
                  body: Center(
                    child: CommonBottomNavigator(
                      selectedTab: selected,
                      onChanged: (tab) => setState(() => selected = tab),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('search-button')));
      await tester.pump();
      for (var frame = 0; frame < 24; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.takeException(), isNull);
      }
      await tester.pumpAndSettle();
      expect(selected, AppTabNavigatorType.search);
      final searchSize = tester.getSize(
        find.byKey(const ValueKey('search-container')),
      );
      expect(searchSize.width, greaterThan(62));
      await tester.tap(find.byKey(const ValueKey('compact-tab-button')));
      await tester.pump();
      for (var frame = 0; frame < 24; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.takeException(), isNull);
      }
      await tester.pumpAndSettle();
      expect(selected, AppTabNavigatorType.favorite);
      expect(
        tester.getSize(find.byKey(const ValueKey('search-container'))).width,
        62,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
