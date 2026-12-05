import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_english_reader/model/reiverpod/app_config.dart';
import 'package:flutter_english_reader/utils/colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';

class CommonCircleButton extends ConsumerStatefulWidget {
  Widget child;
  Function? onPressed;
  CommonCircleButton({
    super.key,
    required this.child,
    this.onPressed,
  });

  @override
  ConsumerState<CommonCircleButton> createState() => _CommonCircleButtonState();
}

class _CommonCircleButtonState extends ConsumerState<CommonCircleButton> {
  @override
  Widget build(BuildContext context) {
    AppColors colors = AppColors.colorWithTheme(ref.watch(AppProvider.themeMode));
    return GestureDetector(
      onTap: () {
        widget.onPressed?.call();
        HapticFeedback.lightImpact();
      },
      child: SizedBox(
        width: 48,
        height: 48,
        child: LiquidGlassLens(
          touch: const LiquidGlassTouch.flexing(
            LiquidGlassFlex(),
          ),
          style:  LiquidGlassStyle(
            appearance: LiquidGlassAppearance(
              blur: LiquidGlassBlur(sigmaX: 5, sigmaY: 5),
              color: colors.textPrimary.withAlpha(20),
            ),
            shape: LiquidGlassShape.roundedRectangle(
              borderWidth: 0,
              cornerRadius: 24,
            ),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}