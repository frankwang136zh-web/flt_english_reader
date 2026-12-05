import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_english_reader/main.dart';
import 'package:flutter_english_reader/utils/common_storage.dart';

void main() {
  testWidgets('App starts with initialized configuration', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await CommonStorage.preInit();
    await tester.pumpWidget(const ProviderScope(child: MyApp()));
    await tester.pumpAndSettle();
    expect(find.text('English Reader'), findsOneWidget);
  });
}
