import 'dart:convert';

import 'package:flutter_english_reader/services/reader_auth_service.dart';
import 'package:flutter_english_reader/utils/common_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'email check and login persist the server session and logout clears it',
    () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await CommonStorage.preInit();
      final client = MockClient((request) async {
        expect(request.url.scheme, 'https');
        final body = jsonDecode(request.body) as Map;
        expect(body['email'], 'test@example.com');
        final Object payload;
        switch (request.url.path) {
          case '/api/v1/auth/check-email':
            payload = {'isRegistered': true};
          case '/api/v1/auth/login':
            expect(body['password'], 'example-pass');
            payload = {
              'token': 'server-token',
              'expiresAt': DateTime.now()
                  .add(const Duration(hours: 1))
                  .millisecondsSinceEpoch,
              'user': {
                'userId': 'server-id',
                'userName': 'Reader',
                'email': body['email'],
                'varified': false,
              },
            };
          default:
            throw StateError('Unexpected path');
        }
        return http.Response(
          jsonEncode(payload),
          200,
          headers: {'Content-Type': 'application/json; charset=utf-8'},
        );
      });
      addTearDown(client.close);
      final service = ReaderAuthService(client: client);
      expect(await service.isRegistered('test@example.com'), isTrue);
      final user = await service.login(
        email: 'test@example.com',
        password: 'example-pass',
      );
      expect(ReaderAuthService.token, 'server-token');
      expect(storage.currentOwnerId(), user.userId);
      await ReaderAuthService.restore();
      expect(ReaderAuthService.token, 'server-token');
      await ReaderAuthService.logout();
      expect(ReaderAuthService.token, isNull);
      expect(storage.currentOwnerId(), 'guest:local');
    },
  );
}
