import 'package:flutter/material.dart';
import 'package:flutter_english_reader/utils/common_text_theme.dart';

enum CommonTextType {
  ///~10px
  xsmall,

  ///~12px
  small,

  ///~14px
  medium,

  ///~16px
  large,

  ///~18px
  xlarge,

  ///~22px
  xxlarge,

  ///~32px
  headline, //~32px
}

class CommonText extends StatelessWidget {
  final String data;
  final CommonTextType type;
  final Color? color;
  final Color? backgroundColor;
  final FontWeight? fontWeight;
  final int? maxLines;
  final TextAlign textAlign;
  final List<FontFeature>? fontFeatures;
  final double? lineHeight;
  final TextOverflow? overflow;
  final List<Shadow>? shadows;
  final bool enableTextScaling;

  const CommonText(
    this.data, {
    super.key,
    this.type = CommonTextType.medium,
    this.color,
    this.backgroundColor,
    this.fontWeight,
    this.maxLines = 1,
    this.textAlign = TextAlign.left,
    this.fontFeatures,
    this.lineHeight,
    this.overflow,
    this.shadows,
    this.enableTextScaling = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).extension<CommonTextTheme>();

    assert(
      theme != null,
      'CommonTextTheme must be registered in ThemeData.extensions.',
    );

    final baseStyle = switch (type) {
      CommonTextType.xsmall => theme!.xsmall,
      CommonTextType.small => theme!.small,
      CommonTextType.medium => theme!.medium,
      CommonTextType.large => theme!.large,
      CommonTextType.xlarge => theme!.xlarge,
      CommonTextType.xxlarge => theme!.xxlarge,
      CommonTextType.headline => theme!.headline,
    };

    return Text(
      data,
      maxLines: maxLines,
      textAlign: textAlign,
      textScaler: enableTextScaling ? null : TextScaler.noScaling,
      overflow:
          overflow ??
          (maxLines == null ? TextOverflow.visible : TextOverflow.ellipsis),
      style: baseStyle.copyWith(
        color: color,
        textBaseline: TextBaseline.alphabetic,
        backgroundColor: backgroundColor,
        fontFamily: 'MiSansVF',
        fontWeight: fontWeight,
        fontFeatures: [const FontFeature('ss01'), ...?fontFeatures],
        height: lineHeight,
        shadows: shadows,
      ),
    );
  }
}
