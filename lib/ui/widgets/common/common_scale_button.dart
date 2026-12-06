import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter_english_reader/utils/haptics.dart';

/// 按下轻微缩小，松开或取消时弹性还原，不改变透明度。
class CommonScaleButton extends StatefulWidget {
  const CommonScaleButton({
    super.key,
    this.onPress,
    required this.child,
    this.active = true,
    this.pressedScale = 0.96,
  }) : assert(pressedScale > 0 && pressedScale <= 1);

  final VoidCallback? onPress;
  final Widget child;
  final bool active;
  final double pressedScale;

  @override
  State<CommonScaleButton> createState() => _CommonScaleButtonState();
}

class _CommonScaleButtonState extends State<CommonScaleButton>
    with SingleTickerProviderStateMixin {
  // 接近临界阻尼，只保留轻微回弹。
  static const _spring = SpringDescription(
    mass: 1,
    stiffness: 450,
    damping: 34,
  );

  late final AnimationController _controller;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(vsync: this, value: 1);
  }

  void _setPressed(bool pressed) {
    if (_pressed == pressed) return;
    _pressed = pressed;
    _animateTo(pressed ? widget.pressedScale : 1);
  }

  void _animateTo(double target) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = target;
      return;
    }
    // 从当前大小和速度接续，快速重复点击也不会跳变。
    _controller.animateWith(
      SpringSimulation(
        _spring,
        _controller.value,
        target,
        _controller.velocity,
        tolerance: const Tolerance(distance: 0.0001, velocity: 0.001),
      ),
    );
  }

  @override
  void didUpdateWidget(covariant CommonScaleButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.active) {
      _setPressed(false);
    } else if (_pressed && oldWidget.pressedScale != widget.pressedScale) {
      _animateTo(widget.pressedScale);
    }
  }

  void _onTap() {
    Haptics.lightImpact();
    widget.onPress?.call();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: widget.active,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.active ? (_) => _setPressed(true) : null,
        onTapUp: widget.active ? (_) => _setPressed(false) : null,
        onTapCancel: widget.active ? () => _setPressed(false) : null,
        onTap: widget.active ? _onTap : null,
        child: AnimatedBuilder(
          animation: _controller,
          child: widget.child,
          builder: (context, child) => Transform.scale(
            scale: _controller.value,
            transformHitTests: false,
            child: child,
          ),
        ),
      ),
    );
  }
}
