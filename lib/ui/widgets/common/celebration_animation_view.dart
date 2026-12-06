import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_english_reader/services/app_event_bus.dart';
import 'package:flutter_english_reader/utils/sizes.dart';
import 'package:lottie/lottie.dart';

/// 全应用只挂载一次，位于 Navigator 上方，且不拦截点击。
/// 事件不排队：加载或播放期间丢弃新请求，完成后允许从头播放。
class CelebrationAnimationView extends StatefulWidget {
  const CelebrationAnimationView({super.key});

  @override
  State<CelebrationAnimationView> createState() =>
      _CelebrationAnimationViewState();
}

class _CelebrationAnimationViewState extends State<CelebrationAnimationView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final StreamSubscription<ShowCelebrationAnimationEvent> _subscription;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this)
      ..addStatusListener(_onStatusChanged);
    _subscription = appEventBus.on<ShowCelebrationAnimationEvent>().listen((_) {
      if (!mounted || _busy) return;
      // 在加载资源前锁定，避免连续事件重复启动。
      setState(() => _busy = true);
    });
  }

  void _onStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted) {
      setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _subscription.cancel();
    _controller.removeStatusListener(_onStatusChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sizes = AppSizes.of(context);
    if (!_busy) return const SizedBox.shrink();
    return IgnorePointer(
      child: Center(
        child: Lottie.asset(
          'assets/files/lottie_files/celebration.lottie',
          controller: _controller,
          repeat: false,
          width: sizes.screenWidth,
          height: sizes.screenHeight,
          fit: BoxFit.fill,
          onLoaded: (composition) {
            if (!mounted || !_busy) return;
            _controller.duration = composition.duration;
            _controller.forward(from: 0);
            HapticFeedback.successNotification();
          },
          errorBuilder: (context, error, stackTrace) {
            // 加载失败也释放忙碌状态，使之后的事件可以重试。
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && _busy) setState(() => _busy = false);
            });
            return const SizedBox.shrink();
          },
        ),
      ),
    );
  }
}
