import 'dart:async';
import 'dart:math' as math;

import 'package:figma_squircle/figma_squircle.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';

/// 限定到列表实例和索引，避免不同分类中重复文章产生 Hero tag 冲突。
class ArticleHero extends StatelessWidget {
  const ArticleHero({
    super.key,
    required this.scope,
    required this.index,
    required this.part,
    required this.child,
  });
  final Object? scope;
  final int index;
  final String part;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (scope == null) return child;
    return Hero(
      tag: (scope, index, part),
      transitionOnUserGestures: true,
      createRectTween: (begin, end) =>
          MaterialRectArcTween(begin: begin, end: end),
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

/// 图片在页面和飞行层使用相同的平滑裁剪，圆角全程跟随 Hero 进度。
class ArticleImageHero extends StatelessWidget {
  const ArticleImageHero({
    super.key,
    required this.scope,
    required this.index,
    required this.imageUrl,
    required this.width,
    required this.height,
    required this.backgroundColor,
    this.isDetail = false,
  });

  final Object? scope;
  final int index;
  final String imageUrl;
  final double width;
  final double height;
  final Color backgroundColor;
  final bool isDetail;

  SmoothBorderRadius get _radius => isDetail
      ? SmoothBorderRadius(cornerRadius: 16, cornerSmoothing: 1)
      : const SmoothBorderRadius.only(
          topLeft: SmoothRadius(cornerRadius: 12, cornerSmoothing: 1),
          topRight: SmoothRadius(cornerRadius: 12, cornerSmoothing: 1),
        );

  Widget _image(SmoothBorderRadius radius) => ClipPath(
    clipper: ShapeBorderClipper(
      shape: SmoothRectangleBorder(borderRadius: radius),
    ),
    child: ColoredBox(
      color: backgroundColor,
      child: Image.network(
        imageUrl,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final image = SizedBox(
      width: width,
      height: height,
      child: _image(_radius),
    );
    if (scope == null) return image;
    return Hero(
      tag: (scope, index, 'image'),
      transitionOnUserGestures: true,
      createRectTween: (begin, end) =>
          MaterialRectArcTween(begin: begin, end: end),
      flightShuttleBuilder:
          (context, animation, direction, fromContext, toContext) {
            // Hero 的 child 保留端点参数，飞行期间不复用端点的固定圆角裁剪。
            final from =
                ((fromContext.widget as Hero).child as _ArticleImageEndpoint)
                    .image;
            final to =
                ((toContext.widget as Hero).child as _ArticleImageEndpoint)
                    .image;
            final begin = direction == HeroFlightDirection.push
                ? from._radius
                : to._radius;
            final end = direction == HeroFlightDirection.push
                ? to._radius
                : from._radius;
            return AnimatedBuilder(
              animation: animation,
              builder: (context, _) => to._image(
                SmoothBorderRadius.lerp(begin, end, animation.value)!,
              ),
            );
          },
      child: _ArticleImageEndpoint(image: this, child: image),
    );
  }
}

class _ArticleImageEndpoint extends StatelessWidget {
  const _ArticleImageEndpoint({required this.image, required this.child});
  final ArticleImageHero image;
  final Widget child;
  @override
  Widget build(BuildContext context) => child;
}

/// 图片和标题先展开，其他内容在后半段出现。
class ArticleContentFade extends StatelessWidget {
  const ArticleContentFade({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context);
    // 正文渐显只属于首页卡片展开，普通 push 直接展示完整页面。
    if (route is! ArticleExpandRoute) return child;
    final animation = route.animation;
    if (animation == null) return child;
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final opacity = const Interval(
          0.45,
          1,
          curve: Curves.easeOutCubic,
        ).transform(animation.value);
        return IgnorePointer(
          ignoring: animation.status != AnimationStatus.completed,
          child: Opacity(opacity: opacity, child: child),
        );
      },
    );
  }
}

/// 列表卡片的辅助内容与同一个路由进度联动。
/// 返回完成度 0～50% 隐藏，50～100% 渐显；反向拖动自然反向淡出。
class ArticleCardContentFade extends StatelessWidget {
  const ArticleCardContentFade({
    super.key,
    required this.animation,
    required this.child,
  });
  final Animation<double>? animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final animation = this.animation;
    if (animation == null) return child;
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final opacity =
            1 -
            const Interval(
              0,
              0.5,
              curve: Curves.easeInOutCubic,
            ).transform(animation.value);
        return IgnorePointer(
          ignoring: opacity < 1,
          child: Opacity(opacity: opacity, child: child),
        );
      },
    );
  }
}

/// 卡片退场先准备 Hero 位置，再按 Cupertino 的进度、速度阈值取消或返回。
class ArticleExpandRoute<T> extends CupertinoPageRoute<T> {
  ArticleExpandRoute({
    required Widget page,
    required this.sourceRect,
    this.sourceCardContent,
    this.sourceCardContentRect,
    this.sourceCardContentViewport,
  }) : super(
         builder: (_) => page,
         settings: const RouteSettings(name: 'ArticleDetailPage'),
       );

  // 卡片展开覆盖在静止的列表上，不参与底层页面的 push/parallax 联动。
  // 该协议只切断 previousRoute.secondaryAnimation，不影响本路由的
  // controller、边缘返回手势或 Hero 的交互式动画。
  @override
  bool canTransitionFrom(TransitionRoute<dynamic> previousRoute) => false;

  final Rect sourceRect;
  final Widget? sourceCardContent;
  final Rect? sourceCardContentRect;
  final Rect? sourceCardContentViewport;

  /// 在发出 Navigator 手势通知、测量 Hero 前完成正文回顶。
  Future<void> Function()? prepareBackGesture;
  VoidCallback? cancelBackGesturePreparation;

  void _startPreparedGesture(double progress) {
    navigator!.didStartUserGesture();
    _updatePreparedGesture(progress);
  }

  void _updatePreparedGesture(double progress) =>
      controller!.value = 1 - progress;

  Future<void> _finishPreparedGesture(
    double velocity, {
    bool cancel = false,
  }) async {
    final nav = navigator!;
    final animationController = controller!;
    final pop =
        !cancel &&
        (isCurrent
            ? (velocity.abs() >= 1
                  ? velocity > 0
                  : animationController.value <= 0.5)
            : !isActive);
    if (pop && isCurrent) nav.pop();
    try {
      final completion = pop
          ? animationController.animateBack(
              0,
              duration: const Duration(milliseconds: 350),
              curve: Curves.fastEaseInToSlowEaseOut,
            )
          : animationController.animateTo(
              1,
              duration: const Duration(milliseconds: 350),
              curve: Curves.fastEaseInToSlowEaseOut,
            );
      await completion.orCancel;
    } on TickerCanceled {
      // 路由被外部移除时仍须结束 Navigator 手势状态。
    } finally {
      if (nav.mounted) nav.didStopUserGesture();
    }
  }

  final ValueNotifier<bool> _cardReturn = ValueNotifier(true);

  void setCardReturnEnabled(bool enabled) => _cardReturn.value = enabled;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 560);
  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 420);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return ValueListenableBuilder<bool>(
      valueListenable: _cardReturn,
      child: child,
      builder: (context, cardReturn, child) {
        if (!cardReturn) {
          return super.buildTransitions(
            context,
            animation,
            secondaryAnimation,
            child!,
          );
        }
        final expanded = AnimatedBuilder(
          animation: animation,
          child: child,
          builder: (context, child) {
            final screen = Offset.zero & MediaQuery.sizeOf(context);
            final t = popGestureInProgress
                ? animation.value
                : Curves.easeInOutCubic.transform(animation.value);
            return ClipPath(
              clipper: _CardClipper(
                Rect.lerp(sourceRect, screen, t)!,
                12 * (1 - t),
              ),
              child: child,
            );
          },
        );
        // 先等待回顶动画和布局，再通知 Navigator 开始交互式 Hero。
        // 非卡片退场仍使用上方的 Cupertino 原生返回手势。
        return CupertinoPageTransition(
          primaryRouteAnimation: const AlwaysStoppedAnimation(1),
          secondaryRouteAnimation: secondaryAnimation,
          linearTransition: true,
          child: _PreparedBackGesture(
            route: this,
            child: Stack(
              fit: StackFit.expand,
              children: [
                expanded,
                // 原卡片仍在详情页下方。把同一组辅助内容绘制到可见层，
                // 坐标固定，不随 Hero 移动，避免渐显被不透明详情背景遮住。
                if (sourceCardContent != null && sourceCardContentRect != null)
                  Positioned.fill(
                    key: const ValueKey('article-card-content-overlay'),
                    child: IgnorePointer(
                      child: ExcludeSemantics(
                        child: ClipPath(
                          clipper: _CardClipper(
                            sourceCardContentViewport ??
                                (Offset.zero & MediaQuery.sizeOf(context)),
                            0,
                          ),
                          child: Stack(
                            children: [
                              Positioned.fromRect(
                                rect: sourceCardContentRect!,
                                child: ArticleCardContentFade(
                                  animation: animation,
                                  // 转场层在详情页的 Material 之外，需要自己的文字默认样式。
                                  child: Material(
                                    type: MaterialType.transparency,
                                    child: sourceCardContent!,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _cardReturn.dispose();
    super.dispose();
  }
}

/// 缓存回顶期间的拖动和松手事件；准备完成后仍衔接同一次返回手势。
class _PreparedBackGesture extends StatefulWidget {
  const _PreparedBackGesture({required this.route, required this.child});
  final ArticleExpandRoute<dynamic> route;
  final Widget child;
  @override
  State<_PreparedBackGesture> createState() => _PreparedBackGestureState();
}

class _PreparedBackGestureState extends State<_PreparedBackGesture> {
  bool _busy = false;
  bool _started = false;
  bool _released = false;
  bool _cancelled = false;
  double _progress = 0;
  double _velocity = 0;

  double _logical(double value) =>
      Directionality.of(context) == TextDirection.rtl ? -value : value;

  void _start(DragStartDetails details) {
    if (_busy || !widget.route.popGestureEnabled) return;
    _busy = true;
    _started = _released = _cancelled = false;
    _progress = _velocity = 0;
    unawaited(_prepare());
  }

  Future<void> _prepare() async {
    final route = widget.route;
    try {
      final prepare = route.prepareBackGesture;
      if (prepare != null) await prepare();
      if (!mounted || !route.isCurrent || _cancelled) {
        route.cancelBackGesturePreparation?.call();
        _busy = false;
        return;
      }
      _started = true;
      route._startPreparedGesture(_progress);
      if (_released) unawaited(_finish());
    } catch (error, stack) {
      _busy = false;
      route.cancelBackGesturePreparation?.call();
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'article transition',
          context: ErrorDescription('while preparing a back gesture'),
        ),
      );
    }
  }

  void _update(DragUpdateDetails details) {
    if (!_busy || _released) return;
    _progress =
        (_progress +
                _logical(details.primaryDelta!) /
                    MediaQuery.sizeOf(context).width)
            .clamp(0, 1);
    if (_started) widget.route._updatePreparedGesture(_progress);
  }

  void _end(DragEndDetails details) {
    if (!_busy) return;
    _released = true;
    _velocity =
        _logical(details.velocity.pixelsPerSecond.dx) /
        MediaQuery.sizeOf(context).width;
    if (_started) unawaited(_finish());
  }

  void _cancel() {
    if (!_busy) return;
    _released = _cancelled = true;
    if (_started) unawaited(_finish());
  }

  Future<void> _finish() async {
    try {
      await widget.route._finishPreparedGesture(_velocity, cancel: _cancelled);
    } finally {
      _busy = _started = false;
    }
  }

  @override
  void dispose() {
    // 回顶尚未完成时，route 还未进入 Navigator 的手势状态。
    // 已开始的手势交由完成动画负责配对 didStopUserGesture。
    if (_busy && !_started) widget.route.cancelBackGesturePreparation?.call();
    if (_started && !_released) {
      _cancelled = true;
      unawaited(_finish());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final safeEdge = Directionality.of(context) == TextDirection.ltr
        ? padding.left
        : padding.right;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        PositionedDirectional(
          start: 0,
          top: 0,
          bottom: 0,
          width: math.max(20, safeEdge),
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragStart: _start,
            onHorizontalDragUpdate: _update,
            onHorizontalDragEnd: _end,
            onHorizontalDragCancel: _cancel,
          ),
        ),
      ],
    );
  }
}

class _CardClipper extends CustomClipper<Path> {
  const _CardClipper(this.rect, this.radius);
  final Rect rect;
  final double radius;
  @override
  Path getClip(Size size) =>
      Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
  @override
  bool shouldReclip(covariant _CardClipper oldClipper) =>
      rect != oldClipper.rect || radius != oldClipper.radius;
}
