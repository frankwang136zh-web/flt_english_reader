import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 进度范围 0–1，由持有者负责 dispose。
class CircleProgressController extends ValueNotifier<double> {
  CircleProgressController({double progress = 0}) : super(_normalize(progress));

  static double _normalize(double progress) {
    if (!progress.isFinite) throw ArgumentError.value(progress, 'progress');
    return progress.clamp(0.0, 1.0);
  }

  double get progress => value;
  set progress(double progress) => value = progress;

  @override
  set value(double newValue) => super.value = _normalize(newValue);

  void updateProgress(double progress) => value = progress;
  Duration? _commandDuration;

  /// 可单独为归零启用动画，不改变滚动更新的实时模式。
  void reset({
    bool animated = false,
    Duration duration = const Duration(milliseconds: 280),
  }) {
    if (!animated) {
      value = 0;
      return;
    }
    _commandDuration = duration;
    try {
      if (value == 0) {
        notifyListeners();
      } else {
        value = 0;
      }
    } finally {
      _commandDuration = null;
    }
  }
}

/// 从十二点方向开始顺时针展示进度。
/// radius 为控件外半径（包含线宽），控件尺寸为 radius * 2。
class CircleProgressView extends StatefulWidget {
  const CircleProgressView({
    super.key,
    required this.controller,
    this.radius = 20,
    this.backgroundColor = const Color(0xffE5E5EA),
    this.activeColor = Colors.blue,
    this.strokeWidth = 3,
    this.duration = const Duration(milliseconds: 450),
    this.curve = Curves.easeInOutCubic,
  }) : assert(radius > 0),
       assert(strokeWidth > 0 && strokeWidth <= radius * 2);

  final CircleProgressController controller;
  final double radius;
  final Color backgroundColor;
  final Color activeColor;
  final double strokeWidth;
  final Duration duration;
  final Curve curve;

  @override
  State<CircleProgressView> createState() => _CircleProgressViewState();
}

class _CircleProgressViewState extends State<CircleProgressView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation;

  @override
  void initState() {
    super.initState();
    _animation = AnimationController(
      vsync: this,
      value: widget.controller.progress,
    );
    widget.controller.addListener(_updateProgress);
  }

  void _updateProgress() {
    final target = widget.controller.progress;
    final duration = widget.controller._commandDuration ?? widget.duration;
    if (MediaQuery.disableAnimationsOf(context) || duration == Duration.zero) {
      _animation.value = target;
    } else {
      // 从当前显示值接续，而不是从上一次目标值重新开始。
      _animation.animateTo(target, duration: duration, curve: widget.curve);
    }
  }

  @override
  void didUpdateWidget(covariant CircleProgressView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_updateProgress);
      widget.controller.addListener(_updateProgress);
      _updateProgress();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_updateProgress);
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: widget.radius * 2,
    child: RepaintBoundary(
      child: CustomPaint(
        painter: _CircleProgressPainter(
          progress: _animation,
          backgroundColor: widget.backgroundColor,
          activeColor: widget.activeColor,
          strokeWidth: widget.strokeWidth,
        ),
      ),
    ),
  );
}

class _CircleProgressPainter extends CustomPainter {
  _CircleProgressPainter({
    required this.progress,
    required this.backgroundColor,
    required this.activeColor,
    required this.strokeWidth,
  }) : super(repaint: progress);

  final Animation<double> progress;
  final Color backgroundColor;
  final Color activeColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = math.max(0.0, (size.shortestSide - strokeWidth) / 2);
    final paint = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = backgroundColor;
    canvas.drawCircle(center, radius, paint);
    final value = progress.value;
    if (value <= 0) return;
    paint.color = activeColor;
    if (value >= 1) {
      canvas.drawCircle(center, radius, paint);
    } else {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        math.pi * 2 * value,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CircleProgressPainter oldDelegate) =>
      progress != oldDelegate.progress ||
      backgroundColor != oldDelegate.backgroundColor ||
      activeColor != oldDelegate.activeColor ||
      strokeWidth != oldDelegate.strokeWidth;
}
