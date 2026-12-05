import 'package:figma_squircle/figma_squircle.dart';
import 'package:flutter/material.dart';

class CommonRoundedContainer extends StatelessWidget {
  final Color backgroundColor;
  final double cornerRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;
  final AlignmentGeometry? alignment;
  final Widget? child;
  const CommonRoundedContainer({
    super.key,
    this.backgroundColor = Colors.black,
    this.cornerRadius = 22,
    this.margin,
    this.padding,
    this.width,
    this.height,
    this.alignment,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      width: width,
      height: height,
      clipBehavior: .hardEdge,
      alignment: alignment,
      decoration: ShapeDecoration(
        color: backgroundColor,
        // shape: smooth
        shape: SmoothRectangleBorder(
          borderRadius: SmoothBorderRadius(
            cornerRadius: cornerRadius,
            cornerSmoothing: 1,
          ),
        ),
      ),
      child: child,
    );
  }
}
