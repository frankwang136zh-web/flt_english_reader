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

/// 使用 Cupertino 原生返回手势控制器处理进度、速度阈值和取消恢复。
class ArticleExpandRoute<T> extends CupertinoPageRoute<T> {
  ArticleExpandRoute({required Widget page, required this.sourceRect})
    : super(
        builder: (_) => page,
        settings: const RouteSettings(name: 'ArticleDetailPage'),
      );

  // 卡片展开覆盖在静止的列表上，不参与底层页面的 push/parallax 联动。
  // 该协议只切断 previousRoute.secondaryAnimation，不影响本路由的
  // controller、边缘返回手势或 Hero 的交互式动画。
  @override
  bool canTransitionFrom(TransitionRoute<dynamic> previousRoute) => false;

  final Rect sourceRect;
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
        // 保留父路由的边缘手势检测，只固定其横向位移动画。
        // 真正的路由 animation 仍由原生手势控制，并驱动裁剪和 Hero。
        return super.buildTransitions(
          context,
          const AlwaysStoppedAnimation(1),
          secondaryAnimation,
          expanded,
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
