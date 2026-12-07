import 'package:flutter_english_reader/ui/widgets/common/common_scale_button.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_rounded_container.dart';
import 'package:flutter/material.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_text.dart';
import 'package:flutter_english_reader/utils/colors.dart';

class LoginForm extends StatelessWidget {
  const LoginForm({
    super.key,
    required this.colors,
    required this.title,
    required this.children,
    required this.busy,
    this.back = false,
  });
  final AppColors colors;
  final String title;
  final List<Widget> children;
  final bool busy;
  final bool back;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.background,
        surfaceTintColor: Colors.transparent,
        automaticallyImplyLeading: false,
        leading: IconButton(
          onPressed: busy ? null : () => Navigator.of(context).pop(),
          icon: Icon(
            back ? Icons.arrow_back_ios_new_rounded : Icons.close_rounded,
            color: colors.textPrimary,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CommonText(
                title,
                type: .xxlarge,
                fontWeight: .w500,
                color: colors.textPrimary,
              ),
              const SizedBox(height: 30),
              ...children,
            ],
          ),
        ),
      ),
    ),
  );
}

InputDecoration loginInput(AppColors colors, String label) => InputDecoration(
  labelText: label,
  filled: true,
  fillColor: colors.card,
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: BorderSide.none,
  ),
);

Widget loginButton(
  AppColors colors,
  String title,
  bool busy,
  VoidCallback submit, {
  bool enabled = true,
}) => CommonScaleButton(
  active: enabled && !busy,
  onPress: submit,
  child: Opacity(
    opacity: enabled && !busy ? 1 : 0.4,
    child: CommonRoundedContainer(
      height: 50,
      width: double.infinity,
      cornerRadius: 25,
      backgroundColor: colors.blue,
      alignment: Alignment.center,
      child: busy
          ? const SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : CommonText(
              title,
              color: Colors.white,
              type: .large,
              fontWeight: .w500,
            ),
    ),
  ),
);

String authError(Object error) => error is StateError
    ? error.message.toString()
    : error is ArgumentError
    ? error.message.toString()
    : '操作失败，请重试';
