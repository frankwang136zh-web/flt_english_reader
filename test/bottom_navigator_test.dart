import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_english_reader/model/enum_collections/app_tab_navigator.dart';
import 'package:flutter_english_reader/ui/widgets/naviagtor/common_bottom_navigator.dart';
import 'package:flutter_english_reader/utils/common_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('search expands and returns to the previous tab', (tester) async {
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
    await tester.pumpAndSettle();
    expect(selected, AppTabNavigatorType.search);
    final searchSize = tester.getSize(
      find.byKey(const ValueKey('search-container')),
    );
    expect(searchSize.width, greaterThan(62));
    await tester.tap(find.byKey(const ValueKey('compact-tab-button')));
    await tester.pumpAndSettle();
    expect(selected, AppTabNavigatorType.favorite);
    expect(
      tester.getSize(find.byKey(const ValueKey('search-container'))).width,
      62,
    );
    expect(tester.takeException(), isNull);
  });
}
