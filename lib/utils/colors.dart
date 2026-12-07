import 'package:flutter/material.dart';

class AppColors {
  final Brightness theme;
  AppColors(this.theme);

  Color get background => _color(
    theme,
    light: Color.fromRGBO(245, 245, 245, 1),
    dark: Colors.black,
  );
  Color get eyeProtectionBackground => _color(
    theme,
    light: const Color(0xFFE8EFDF),
    dark: const Color(0xFF20291F),
  );

  Color get textPrimary1 =>
      _color(theme, light: Colors.white, dark: Colors.black);
  Color get textPrimary =>
      _color(theme, light: Colors.black, dark: Colors.white);
  Color get textSecondary => _color(
    theme,
    light: Color.fromRGBO(175, 175, 175, 1),
    dark: Color.fromRGBO(118, 118, 118, 1),
  );

  Color get card => _color(
    theme,
    light: Colors.white,
    dark: const Color.fromRGBO(24, 24, 24, 1),
  );

  Color get brandColor => _color(
    theme,
    light: Color.fromRGBO(92, 4, 115, 1),
    dark: Color.fromRGBO(242, 101, 39, 1),
  );

  Color get recoveryCardColor => _color(
    theme,
    light: Color.fromRGBO(191, 212, 255, 1),
    dark: const Color.fromRGBO(17, 39, 86, 1),
  );
  Color get recoveryProgressBGColor => _color(
    theme,
    light: Color.fromRGBO(136, 175, 255, 1),
    dark: const Color.fromRGBO(64, 91, 148, 1),
  );

  Color get boundary => _color(
    theme,
    light: const Color(0xffF2F2F2),
    dark: const Color.fromRGBO(28, 27, 29, 1),
  );
  Color get cardBoundary => textPrimary.withValues(alpha: 0.03);
  Color get cardContainer => textPrimary.withValues(alpha: 0.03);

  Color get green => const Color.fromRGBO(52, 199, 89, 1);
  Color get orange => Colors.deepOrange;
  Color get red => Colors.red;
  Color get blue => const Color.fromRGBO(20, 123, 255, 1);
  Color get lightBlue => const Color.fromRGBO(50, 197, 255, 1);
  Color get purple => Colors.deepPurple;

  Color get recoverySleep => Colors.deepPurple;
  Color get recoveryHRV => Colors.blueAccent;
  Color get recoveryHeart => Colors.pink;
  Color get recoveryWorkout => Colors.greenAccent;

  Color get card1 =>
      _color(theme, light: Colors.white, dark: const Color(0xff1E1E1E));

  Color get cardContentColor => _color(
    theme,
    light: Colors.white,
    dark: Colors.white.withValues(alpha: 0.05),
  );

  Color get sleepInfoCardColor => _color(
    theme,
    light: Color.fromRGBO(46, 44, 112, 1),
    dark: Color.fromRGBO(46, 44, 112, 1),
  );
  Color get sleepInfoCardColor1 => _color(
    theme,
    light: Color.fromRGBO(64, 62, 138, 1),
    dark: Color.fromRGBO(64, 62, 138, 1),
  );

  Color _color(Brightness theme, {required Color light, required Color dark}) {
    return theme == Brightness.light ? light : dark;
  }

  factory AppColors.colorWithTheme(Brightness theme) {
    return AppColors(theme);
  }
}
