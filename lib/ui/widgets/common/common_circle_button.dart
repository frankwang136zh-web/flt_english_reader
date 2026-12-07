import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_english_reader/model/riverpods/app_config.dart';
import 'package:flutter_english_reader/utils/colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';

class CommonCircleButton extends ConsumerStatefulWidget {
  final Widget child;
  final double size;
  final VoidCallback? onPressed;
  const CommonCircleButton({
    super.key,
    required this.child,
    this.size = 48,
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
        width: widget.size,
        height: widget.size,
        child: LiquidGlassLens(
          touch: const LiquidGlassTouch.flexing(
            LiquidGlassFlex(
              tapScale: 0.2,
            ),
          ),
          style:  LiquidGlassStyle(
            appearance: LiquidGlassAppearance(
              blur: LiquidGlassBlur(sigmaX: 5, sigmaY: 5),
              color: colors.textPrimary.withAlpha(20),
            ),
            shape: LiquidGlassShape.roundedRectangle(
              borderWidth: 0,
              cornerRadius: widget.size/2,
            ),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}