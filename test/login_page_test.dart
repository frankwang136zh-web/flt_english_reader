import 'package:flutter_english_reader/ui/widgets/common/common_scale_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_english_reader/utils/common_storage.dart';
import 'package:flutter_english_reader/utils/common_text_theme.dart';
import 'package:flutter_english_reader/ui/pages/mine/login/login_page.dart';

void main() {
  testWidgets(
    'email-only login rejects invalid email before querying database',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await CommonStorage.preInit();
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
            home: const LoginPage(),
          ),
        ),
      );
      expect(find.byType(TextFormField), findsOneWidget);
      expect(find.text('未注册将直接注册'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), 'invalid');
      expect(
        tester.widget<CommonScaleButton>(find.byType(CommonScaleButton)).active,
        isFalse,
      );
      await tester.tap(find.text('继续'));
      await tester.pumpAndSettle();
      expect(find.text('请输入有效邮箱'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), 'valid@example.com');
      await tester.pumpAndSettle();
      expect(
        tester.widget<CommonScaleButton>(find.byType(CommonScaleButton)).active,
        isTrue,
      );
      await tester.enterText(find.byType(TextFormField), 'invalid');
      await tester.pumpAndSettle();
      expect(
        tester.widget<CommonScaleButton>(find.byType(CommonScaleButton)).active,
        isFalse,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
