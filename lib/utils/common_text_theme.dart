import 'package:flutter/material.dart';

@immutable
class CommonTextTheme extends ThemeExtension<CommonTextTheme> {
  const CommonTextTheme({
    required this.xsmall,
    required this.small,
    required this.medium,
    required this.large,
    required this.xlarge,
    required this.xxlarge,
    required this.headline,
  });

  final TextStyle xsmall;
  final TextStyle small;
  final TextStyle medium;
  final TextStyle large;
  final TextStyle xlarge;
  final TextStyle xxlarge;
  final TextStyle headline;

  @override
  CommonTextTheme copyWith({
    TextStyle? xsmall,
    TextStyle? small,
    TextStyle? medium,
    TextStyle? large,
    TextStyle? xlarge,
    TextStyle? xxlarge,
    TextStyle? headline,
  }) {
    return CommonTextTheme(
      xsmall: xsmall ?? this.xsmall,
      small: small ?? this.small,
      medium: medium ?? this.medium,
      large: large ?? this.large,
      xlarge: xlarge ?? this.xlarge,
      xxlarge: xxlarge ?? this.xxlarge,
      headline: headline ?? this.headline,
    );
  }

  @override
  CommonTextTheme lerp(covariant CommonTextTheme? other, double t) {
    if (other == null) {
      return this;
    }

    return CommonTextTheme(
      xsmall: TextStyle.lerp(xsmall, other.xsmall, t)!,
      small: TextStyle.lerp(small, other.small, t)!,
      medium: TextStyle.lerp(medium, other.medium, t)!,
      large: TextStyle.lerp(large, other.large, t)!,
      xlarge: TextStyle.lerp(xlarge, other.xlarge, t)!,
      xxlarge: TextStyle.lerp(xxlarge, other.xxlarge, t)!,
      headline: TextStyle.lerp(headline, other.headline, t)!,
    );
  }
}
