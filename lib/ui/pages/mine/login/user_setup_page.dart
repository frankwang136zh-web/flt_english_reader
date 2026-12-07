import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_english_reader/model/riverpods/app_config.dart';
import 'package:flutter_english_reader/services/db_manager.dart';
import 'package:flutter_english_reader/services/local_auth_service.dart';
import 'package:flutter_english_reader/utils/colors.dart';
import 'login_form.dart';

/// 已注册账号复用此页验证密码；新账号设置昵称和密码。
class UserSetupPage extends ConsumerStatefulWidget {
  const UserSetupPage({
    super.key,
    required this.email,
    required this.isRegistered,
  });
  final String email;
  final bool isRegistered;
  @override
  ConsumerState<UserSetupPage> createState() => _UserSetupPageState();
}

class _UserSetupPageState extends ConsumerState<UserSetupPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _obscure = true;

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      if (widget.isRegistered) {
        final user = await DBManager.instance.loginUser(
          email: widget.email,
          password: _password.text,
        );
        await LocalAuthService.createSession(user);
      } else {
        await LocalAuthService.register(
          email: widget.email,
          name: _name.text.trim(),
          password: _password.text,
        );
      }
      if (!mounted) return;
      ref.read(AppProvider.config.notifier).updateLoginStatus();
      Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(authError(error))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.colorWithTheme(ref.watch(AppProvider.themeMode));
    return LoginForm(
      colors: colors,
      title: widget.isRegistered ? '密码登录' : '设置用户信息',
      busy: _busy,
      back: true,
      children: [
        Text(widget.email, style: TextStyle(color: colors.textSecondary)),
        const SizedBox(height: 24),
        Form(
          key: _form,
          child: Column(
            children: [
              if (!widget.isRegistered) ...[
                TextFormField(
                  controller: _name,
                  enabled: !_busy,
                  style: TextStyle(color: colors.textPrimary),
                  textInputAction: TextInputAction.next,
                  decoration: loginInput(colors, '昵称'),
                  validator: (value) =>
                      (value ?? '').trim().isEmpty ? '请输入昵称' : null,
                ),
                const SizedBox(height: 16),
              ],
              TextFormField(
                controller: _password,
                enabled: !_busy,
                obscureText: _obscure,
                style: TextStyle(color: colors.textPrimary),
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.done,
                decoration: loginInput(colors, '密码').copyWith(
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                  ),
                ),
                validator: (value) =>
                    (value ?? '').length < 8 ? '密码至少需要 8 个字符' : null,
                onFieldSubmitted: (_) => _submit(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        loginButton(colors, widget.isRegistered ? '登录' : '注册', _busy, _submit),
      ],
    );
  }
}
