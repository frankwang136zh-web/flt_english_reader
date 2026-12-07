import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_english_reader/model/riverpods/app_config.dart';
import 'package:flutter_english_reader/services/db_manager.dart';
import 'package:flutter_english_reader/services/local_auth_service.dart';
import 'package:flutter_english_reader/utils/colors.dart';
import 'login_form.dart';
import 'user_setup_page.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});
  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _busy = false;
  bool _registered = false;
  bool _obscure = true;
  final _password = TextEditingController();
  bool get _emailValid =>
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(_email.text.trim());
  bool get _canSubmit =>
      _emailValid && (!_registered || _password.text.length >= 8);

  void _emailChanged(String _) {
    setState(() {
      _registered = false;
      _password.clear();
    });
  }

  Future<void> _continue() async {
    if (_busy || !_canSubmit || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      final email = _email.text.trim().toLowerCase();
      if (_registered) {
        final user = await DBManager.instance.loginUser(
          email: email,
          password: _password.text,
        );
        await LocalAuthService.createSession(user);
        if (!mounted) return;
        ref.read(AppProvider.config.notifier).updateLoginStatus();
        Navigator.of(context).pop(true);
        return;
      }
      final existing = await DBManager.instance.getUserByEmail(email);
      if (!mounted) return;
      if (existing != null) {
        setState(() => _registered = true);
        return;
      }
      final success = await Navigator.of(context).push<bool>(
        CupertinoPageRoute(
          builder: (_) => UserSetupPage(email: email, isRegistered: false),
        ),
      );
      if (success == true && mounted) Navigator.of(context).pop(true);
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
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.colorWithTheme(ref.watch(AppProvider.themeMode));
    return LoginForm(
      colors: colors,
      title: '登录',
      busy: _busy,
      children: [
        Form(
          key: _form,
          child: Column(
            children: [
              TextFormField(
                controller: _email,
                onChanged: _emailChanged,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                enabled: !_busy,
                style: TextStyle(color: colors.textPrimary),
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                autocorrect: false,
                autofillHints: const [AutofillHints.email],
                decoration: loginInput(colors, '邮箱'),
                validator: (value) =>
                    RegExp(
                      r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                    ).hasMatch((value ?? '').trim())
                    ? null
                    : '请输入有效邮箱',
                onFieldSubmitted: (_) => _continue(),
              ),
              if (_registered) ...[
                const SizedBox(height: 16),
                TextFormField(
                  controller: _password,
                  enabled: !_busy,
                  onChanged: (_) => setState(() {}),
                  style: TextStyle(color: colors.textPrimary),
                  obscureText: _obscure,
                  autocorrect: false,
                  enableSuggestions: false,
                  autofillHints: const [AutofillHints.password],
                  autovalidateMode: AutovalidateMode.onUserInteraction,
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
                  onFieldSubmitted: (_) => _continue(),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 24),
        loginButton(
          colors,
          _registered ? '登录' : '继续',
          _busy,
          _continue,
          enabled: _canSubmit,
        ),
        const SizedBox(height: 14),
        Text(
          '未注册将直接注册',
          textAlign: TextAlign.center,
          style: TextStyle(color: colors.textSecondary),
        ),
      ],
    );
  }
}
