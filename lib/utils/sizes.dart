import 'package:flutter/material.dart';

enum AppWindowSizeClass { compact, squarish, expanded }

@immutable
class AppSizes {
  const AppSizes._({required this.screenSize, required this.safeArea});
  factory AppSizes.of(BuildContext context) => AppSizes._(
    screenSize: MediaQuery.sizeOf(context),
    safeArea: MediaQuery.paddingOf(context),
  );
  static const double expandedBreakpoint = 600;

  /// A strict 9:16 view plus one fifth of its width needs an aspect ratio of
  /// 0.675. Using 2:3 as the boundary intentionally includes 2:3 windows and
  /// allows a small amount of layout tolerance.
  static const double squarishMinAspectRatio = 2 / 3;
  static const double maxContentWidth = 1200;
  static const double maxReadableWidth = 720;
  double get maxBottomBarWidth => 550;
  static const double designWidth = 402;

  final Size screenSize;
  final EdgeInsets safeArea;
  double get screenWidth => screenSize.width;
  double get screenHeight => screenSize.height;
  double get safeTop => safeArea.top;
  double get safeBottom => safeArea.bottom;
  double get safeLeft => safeArea.left;
  double get safeRight => safeArea.right;
  double get bottomNavigationBarHeight => 62;
  double get navigationBarHeight => 50;
  double get tabBarHeight => 45;

  AppWindowSizeClass get windowSizeClass {
    if (screenWidth > expandedBreakpoint) {
      return AppWindowSizeClass.expanded;
    }

    if (screenHeight > 0 &&
        screenWidth / screenHeight >= squarishMinAspectRatio) {
      return AppWindowSizeClass.squarish;
    }

    return AppWindowSizeClass.compact;
  }

  bool get isCompact => windowSizeClass == AppWindowSizeClass.compact;
  bool get isSquarish => windowSizeClass == AppWindowSizeClass.squarish;
  bool get isExpanded => windowSizeClass == AppWindowSizeClass.expanded;

  double get pageHorizontalPadding => switch (windowSizeClass) {
    AppWindowSizeClass.compact => 15,
    AppWindowSizeClass.squarish => 20,
    AppWindowSizeClass.expanded => 20,
  };

  double get edgeBarSafeWidth {
    if (safeRight != 0) {
      return safeRight;
    } else if (safeLeft != 0) {
      return safeLeft;
    } else {
      return 82;
    }
  }

  double get contentWidth =>
      (screenWidth - pageHorizontalPadding * 2).clamp(0, maxContentWidth);
  double get readableWidth => contentWidth.clamp(0, maxReadableWidth);
  double scaleVisual(
    num value, {
    double minScale = 0.9,
    double maxScale = 1.1,
  }) => value * (screenWidth / designWidth).clamp(minScale, maxScale);
}
