import 'dart:convert';
import 'dart:math';
import 'package:flutter_english_reader/model/models/user_model.dart';
import 'package:flutter_english_reader/services/db_manager.dart';
import 'package:flutter_english_reader/utils/common_storage.dart';

/// 本地模拟会话，不参与数据合并，也不代表服务端认证凭证。
class LocalAuthService {
  static String? get token {
    try {
      final raw = CommonStorage.getInstance().get<String>('local_auth_session');
      return raw == null
          ? null
          : (jsonDecode(raw) as Map<String, dynamic>)['token'] as String?;
    } catch (_) {
      return null;
    }
  }

  static Future<void> logout() async {
    final storage = await CommonStorage.preInit();
    final tokenRemoved = await storage.prefs!.remove('local_auth_session');
    final userRemoved = await storage.prefs!.remove('login_user');
    storage.ownerChanges.value++;
    if (!tokenRemoved || !userRemoved) throw StateError('登出失败，请重试');
  }

  static Future<void> createSession(UserModel user) async {
    final random = Random.secure();
    final token =
        'local_${base64UrlEncode(List.generate(32, (_) => random.nextInt(256)))}';
    final storage = await CommonStorage.preInit();
    final saved = await storage.prefs!.setString(
      'local_auth_session',
      jsonEncode({
        'token': token,
        'user': user.toJson(),
        'issuedAt': DateTime.now().toUtc().toIso8601String(),
      }),
    );
    if (!saved) throw StateError('登录状态保存失败，请重试');
    final userSaved = await storage.prefs!.setString(
      'login_user',
      jsonEncode(user.toJson()),
    );
    if (!userSaved) {
      await storage.prefs!.remove('local_auth_session');
      throw StateError('登录状态保存失败，请重试');
    }
    storage.ownerChanges.value++;
  }

  static Future<UserModel> register({
    required String email,
    required String name,
    required String password,
  }) async {
    if (await DBManager.instance.getUserByEmail(email) != null) {
      throw StateError('该邮箱已注册，请返回登录');
    }
    final user = await DBManager.instance.registerUser(
      email: email,
      password: password,
      userName: name,
    );
    final saved = await DBManager.instance.getUserById(user.userId);
    if (saved == null) throw StateError('注册失败，请重试');
    await createSession(saved);
    return saved;
  }
}
