import 'dart:async';
import 'dart:convert';

import 'package:flutter_english_reader/model/models/user_model.dart';
import 'package:flutter_english_reader/utils/common_storage.dart';
import 'package:http/http.dart' as http;

const readerApiBaseUrl = 'https://47.116.55.99';

class ReaderAuthService {
  ReaderAuthService({http.Client? client}) : _client = client ?? http.Client();

  static final instance = ReaderAuthService();
  static const _sessionKey = 'reader_api_session';
  final http.Client _client;

  static String? get token {
    try {
      final raw = CommonStorage.getInstance().get<String>(_sessionKey);
      if (raw == null) return null;
      final session = jsonDecode(raw) as Map<String, dynamic>;
      final expiresAt = session['expiresAt'] as int;
      final value = session['token'] as String;
      return expiresAt > DateTime.now().millisecondsSinceEpoch &&
              value.isNotEmpty
          ? value
          : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> restore() async {
    final storage = await CommonStorage.preInit();
    await storage.prefs!.remove('local_auth_session');
    if (token == null &&
        (storage.loginUser() != null ||
            storage.get<String>(_sessionKey) != null)) {
      await logout();
    }
  }

  static Future<void> logout() async {
    final storage = await CommonStorage.preInit();
    final tokenRemoved = await storage.prefs!.remove(_sessionKey);
    final userRemoved = await storage.prefs!.remove('login_user');
    storage.ownerChanges.value++;
    if (!tokenRemoved || !userRemoved) throw StateError('登出失败，请重试');
  }

  Future<bool> isRegistered(String email) async {
    final response = await _post('check-email', {'email': email});
    final registered = response['isRegistered'];
    if (registered is! bool) throw StateError('邮箱检查结果格式错误');
    return registered;
  }

  Future<UserModel> login({
    required String email,
    required String password,
  }) async => _saveSession(
    await _post('login', {'email': email, 'password': password}),
  );

  Future<UserModel> register({
    required String email,
    required String name,
    required String password,
  }) async => _saveSession(
    await _post('register', {
      'email': email,
      'userName': name,
      'password': password,
    }),
  );

  Future<Map<String, dynamic>> _post(
    String operation,
    Map<String, String> body,
  ) async {
    final base = Uri.parse(readerApiBaseUrl);
    if (base.scheme != 'https' || !base.hasAuthority) {
      throw StateError('阅读 API 地址必须使用 HTTPS');
    }
    final request =
        http.Request('POST', base.resolve('/api/v1/auth/$operation'))
          ..followRedirects = false
          ..headers['Content-Type'] = 'application/json; charset=utf-8'
          ..body = jsonEncode(body);
    try {
      final response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 15));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw StateError(switch (response.statusCode) {
          400 => '请检查邮箱、昵称和密码格式',
          401 => '邮箱或密码错误',
          409 => '该邮箱已注册，请返回登录',
          429 => '操作过于频繁，请稍后重试',
          _ => '账号服务暂不可用，请重试',
        });
      }
      return jsonDecode(utf8.decode(response.bodyBytes))
          as Map<String, dynamic>;
    } on TimeoutException {
      throw StateError('连接账号服务超时，请重试');
    } on http.ClientException {
      throw StateError('无法连接账号服务，请检查网络');
    }
  }

  Future<UserModel> _saveSession(Map<String, dynamic> response) async {
    final user = UserModel.fromJson(response['user'] as Map<String, dynamic>);
    final token = response['token'] as String;
    final expiresAt = response['expiresAt'] as int;
    if (token.isEmpty || expiresAt <= DateTime.now().millisecondsSinceEpoch) {
      throw StateError('服务器返回的登录凭证无效');
    }
    final storage = await CommonStorage.preInit();
    final prefs = storage.prefs!;
    if (!await prefs.setString(
      _sessionKey,
      jsonEncode({'token': token, 'expiresAt': expiresAt}),
    )) {
      throw StateError('登录状态保存失败，请重试');
    }
    if (!await prefs.setString('login_user', jsonEncode(user.toJson()))) {
      await prefs.remove(_sessionKey);
      throw StateError('登录状态保存失败，请重试');
    }
    storage.ownerChanges.value++;
    return user;
  }
}
