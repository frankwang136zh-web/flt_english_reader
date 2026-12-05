import 'package:flutter/material.dart';

class DotLoadingView extends StatefulWidget {
  const DotLoadingView({
    super.key,
    this.dotSize = 8,
    this.dotSpacing = 6,
    this.dotCount = 3,
    this.dotColor = const Color(0xFF9BABC6),
  }) : assert(dotSize > 0),
       assert(dotSpacing >= 0),
       assert(dotCount > 0);

  final double dotSize;
  final double dotSpacing;
  final int dotCount;
  final Color dotColor;

  @override
  State<DotLoadingView> createState() => _DotLoadingViewState();
}

class _DotLoadingViewState extends State<DotLoadingView>
    with SingleTickerProviderStateMixin {
  static const _duration = Duration(milliseconds: 1100);
  static const _activePhase = 0.42;
  static const _phaseDelay = 0.14;

  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _duration)
      ..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width =
        widget.dotSize * widget.dotCount +
        widget.dotSpacing * (widget.dotCount - 1);

    return RepaintBoundary(
      child: SizedBox(
        width: width,
        height: widget.dotSize * 2.5,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(widget.dotCount, (index) {
                final phase = (_controller.value - index * _phaseDelay + 1) % 1;
                final normalizedPhase = phase < _activePhase
                    ? phase / _activePhase
                    : 0.0;
                final bounce = normalizedPhase == 0
                    ? 0.0
                    : Curves.easeInOut.transform(
                        normalizedPhase <= 0.5
                            ? normalizedPhase * 2
                            : (1 - normalizedPhase) * 2,
                      );

                return Padding(
                  padding: EdgeInsets.only(
                    right: index == widget.dotCount - 1 ? 0 : widget.dotSpacing,
                  ),
                  child: Transform.translate(
                    offset: Offset(0, -widget.dotSize * bounce),
                    child: Transform.scale(
                      scale: 0.85 + 0.15 * bounce,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: widget.dotColor,
                          shape: BoxShape.circle,
                        ),
                        child: SizedBox.square(dimension: widget.dotSize),
                      ),
                    ),
                  ),
                );
              }),
            );
          },
        ),
      ),
    );
  }
}
