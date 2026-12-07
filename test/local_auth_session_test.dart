import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_english_reader/services/local_auth_service.dart';
import 'package:flutter_english_reader/utils/common_storage.dart';
import 'package:flutter_english_reader/model/models/user_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'local session saves user and issues a new token on each login',
    () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await CommonStorage.preInit();
      final user = UserModel(
        userId: 'user:test',
        userName: 'Frank',
        email: 'test@example.com',
        varified: false,
      );
      await LocalAuthService.createSession(user);
      final first = LocalAuthService.token;
      expect(first, startsWith('local_'));
      expect(jsonDecode(storage.loginUser()!)['userId'], user.userId);
      expect(storage.currentOwnerId(), user.userId);
      await LocalAuthService.createSession(user);
      expect(LocalAuthService.token, isNot(first));
      final session = jsonDecode(storage.get<String>('local_auth_session')!);
      expect(session['user']['email'], user.email);
      expect(session.containsKey('password'), isFalse);
      await LocalAuthService.logout();
      expect(LocalAuthService.token, isNull);
      expect(storage.get<String>('local_auth_session'), isNull);
      expect(storage.loginUser(), isNull);
      expect(storage.currentOwnerId(), 'guest:local');
    },
  );
}
