import 'dart:collection';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Navigator 1.0 的全局统一入口。
///
/// 将 [navigatorKey] 和 [observer] 分别绑定到根 [MaterialApp] 后，业务代码
/// 无需持有或传递 [BuildContext] 即可进行页面跳转。
class CommonNavigatorService {
  CommonNavigatorService._() {
    observer = _CommonNavigatorObserver(_updateRouteStack);
  }

  static final CommonNavigatorService instance = CommonNavigatorService._();

  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  late final NavigatorObserver observer;

  final ValueNotifier<List<Route<dynamic>>> _routeStackNotifier =
      ValueNotifier<List<Route<dynamic>>>(const []);

  NavigatorState get _navigator {
    final navigator = navigatorKey.currentState;
    if (navigator == null) {
      throw StateError(
        'CommonNavigatorService is not ready. Bind navigatorKey to MaterialApp '
        'and navigate after the app has been mounted.',
      );
    }
    return navigator;
  }

  /// 当前根 Navigator 中的路由栈，只读且顺序为栈底到栈顶。
  List<Route<dynamic>> get routeStack =>
      UnmodifiableListView(_routeStackNotifier.value);

  /// 路由栈发生变化时会发出通知。
  ValueListenable<List<Route<dynamic>>> get routeStackListenable =>
      _routeStackNotifier;

  Route<dynamic>? get currentRoute =>
      routeStack.isEmpty ? null : routeStack.last;

  bool get canPop => navigatorKey.currentState?.canPop() ?? false;

  /// 使用普通页面路由压栈。
  Future<T?> push<T extends Object?>(
    Widget page, {
    String? routeName,
    Object? arguments,
  }) {
    return _navigator.push<T>(
      MaterialPageRoute<T>(
        settings: RouteSettings(
          name: routeName ?? page.runtimeType.toString(),
          arguments: arguments,
        ),
        builder: (_) => page,
      ),
    );
  }

  /// 安全地弹出栈顶页面；根页面不会被弹出。
  bool pop<T extends Object?>([T? result]) {
    final navigator = navigatorKey.currentState;
    if (navigator == null || !navigator.canPop()) {
      return false;
    }
    navigator.pop<T>(result);
    return true;
  }

  /// Close the top popup with the same reverse route animation.
  bool popup<T extends Object?>([T? result]) => pop<T>(result);

  /// 以 iOS fullscreen dialog 的方式从底部呈现页面。
  Future<T?> present<T extends Object?>(
    Widget page, {
    String? routeName,
    Object? arguments,
  }) {
    return _navigator.push<T>(
      CupertinoPageRoute<T>(
        settings: RouteSettings(
          name: routeName ?? page.runtimeType.toString(),
          arguments: arguments,
        ),
        fullscreenDialog: true,
        builder: (_) => page,
      ),
    );
  }

  /// 以非 opaque 的 Modal Route 呈现页面，让下方页面可以继续显示。
  ///
  /// [page] 自身也需要使用透明背景；如果它绘制了全屏不透明的 Material，
  /// 视觉上仍然会是普通全屏页面。
  Future<T?> presentTransparentModal<T extends Object?>(
    Widget page, {
    String? routeName,
    Object? arguments,
    Color barrierColor = Colors.transparent,
    bool barrierDismissible = false,
    String? barrierLabel,
    Duration transitionDuration = const Duration(milliseconds: 250),
    Duration reverseTransitionDuration = const Duration(milliseconds: 200),
    RouteTransitionsBuilder? transitionsBuilder,
  }) {
    final navigator = _navigator;
    final effectiveBarrierLabel = barrierDismissible
        ? barrierLabel ??
              MaterialLocalizations.of(
                navigator.context,
              ).modalBarrierDismissLabel
        : barrierLabel;

    return navigator.push<T>(
      PageRouteBuilder<T>(
        settings: RouteSettings(
          name: routeName ?? page.runtimeType.toString(),
          arguments: arguments,
        ),
        opaque: false,
        fullscreenDialog: true,
        barrierColor: barrierColor,
        barrierDismissible: barrierDismissible,
        barrierLabel: effectiveBarrierLabel,
        transitionDuration: transitionDuration,
        reverseTransitionDuration: reverseTransitionDuration,
        pageBuilder: (_, _, _) => page,
        transitionsBuilder:
            transitionsBuilder ??
            (_, animation, _, child) => FadeTransition(
              opacity: CurvedAnimation(
                parent: animation,
                curve: Curves.easeOut,
                reverseCurve: Curves.easeIn,
              ),
              child: child,
            ),
      ),
    );
  }

  void _updateRouteStack(List<Route<dynamic>> routes) {
    _routeStackNotifier.value = List.unmodifiable(routes);
  }
}

class _CommonNavigatorObserver extends NavigatorObserver {
  _CommonNavigatorObserver(this.onChanged);

  final ValueChanged<List<Route<dynamic>>> onChanged;
  final List<Route<dynamic>> _routes = [];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    _routes.remove(route);
    _routes.add(route);
    _notify();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    _routes.remove(route);
    _notify();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didRemove(route, previousRoute);
    _routes.remove(route);
    _notify();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    final index = oldRoute == null ? -1 : _routes.indexOf(oldRoute);
    if (index >= 0) {
      if (newRoute == null) {
        _routes.removeAt(index);
      } else {
        _routes[index] = newRoute;
      }
    } else if (newRoute != null) {
      _routes.add(newRoute);
    }
    _notify();
  }

  void _notify() => onChanged(List.unmodifiable(_routes));
}
