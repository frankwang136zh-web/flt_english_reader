import 'package:flutter/material.dart';
import 'package:flutter_english_reader/utils/sizes.dart';
import '../../../services/common_navigator_service.dart';
import 'package:flutter_english_reader/utils/colors.dart';
import 'common_rounded_container.dart';

enum CommonPopupSize { half, sheet, fullscreen }

/// Present with [present] so the mask and panel animate independently.
class CommonPopupView extends StatefulWidget {
  const CommonPopupView({
    super.key,
    required this.child,
    this.type = CommonPopupSize.sheet,
  });

  final Widget child;
  final CommonPopupSize type;

  static Future<T?> present<T extends Object?>(
    Widget child, {
    CommonPopupSize type = CommonPopupSize.sheet,
  }) {
    return CommonNavigatorService.instance.presentTransparentModal<T>(
      CommonPopupView(type: type, child: child),
      barrierColor: Colors.black54,
      barrierDismissible: true,
      transitionDuration: const Duration(milliseconds: 300),
      reverseTransitionDuration: const Duration(milliseconds: 250),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).chain(CurveTween(curve: Curves.easeOutCubic)).animate(animation),
          child: child,
        );
      },
    );
  }

  @override
  State<CommonPopupView> createState() => _CommonPopupViewState();
}

class _CommonPopupViewState extends State<CommonPopupView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _dragOffset;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _dragOffset = AnimationController.unbounded(vsync: this);
  }

  @override
  void dispose() {
    _dragOffset.dispose();
    super.dispose();
  }

  void _finishDrag(DragEndDetails details, double height) {
    if (_closing) return;
    if (_dragOffset.value > height * 0.25 ||
        (details.primaryVelocity ?? 0) > 700) {
      _closing = true;
      Navigator.of(context).pop();
    } else {
      _resetDrag();
    }
  }

  void _resetDrag() {
    _dragOffset.animateTo(
      0,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.colorWithTheme(Theme.of(context).brightness);
    final sizes = AppSizes.of(context);
    final size = sizes.screenSize;
    final height = switch (widget.type) {
      CommonPopupSize.half => size.height / 2,
      CommonPopupSize.sheet => size.height / 3,
      CommonPopupSize.fullscreen =>
        (size.height - sizes.safeTop - sizes.navigationBarHeight).clamp(
          0.0,
          size.height,
        ),
    };
    return Align(
      alignment: Alignment.bottomCenter,
      child: AnimatedBuilder(
        animation: _dragOffset,
        builder: (context, child) => Transform.translate(
          offset: Offset(0, _dragOffset.value),
          child: child,
        ),
        child: GestureDetector(
          onVerticalDragStart: (_) => _dragOffset.stop(),
          onVerticalDragUpdate: (details) {
            if (_closing) return;
            _dragOffset.value = (_dragOffset.value + details.delta.dy).clamp(
              0.0,
              height,
            );
          },
          onVerticalDragEnd: (details) => _finishDrag(details, height),
          onVerticalDragCancel: _resetDrag,
          child: Material(
            type: MaterialType.transparency,
            child: CommonRoundedContainer(
              width: size.width,
              height: height,
              backgroundColor: colors.card,
              cornerRadius: 32,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  widget.child,
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 28,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onVerticalDragStart: (_) => _dragOffset.stop(),
                      onVerticalDragUpdate: (details) {
                        if (_closing) return;
                        _dragOffset.value =
                            (_dragOffset.value + details.delta.dy).clamp(
                              0.0,
                              height,
                            );
                      },
                      onVerticalDragEnd: (details) =>
                          _finishDrag(details, height),
                      onVerticalDragCancel: _resetDrag,
                      child: Center(
                        child: Container(
                          key: const ValueKey('popup-drag-indicator'),
                          width: 25,
                          height: 5,
                          decoration: BoxDecoration(
                            color: colors.textSecondary.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(2.5),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
