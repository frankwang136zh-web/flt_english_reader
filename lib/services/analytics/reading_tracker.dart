import 'dart:async';
import 'dart:math' as math;
import 'analytics_event.dart';
import 'analytics_service.dart';

/// 只计前台、当前路由可见的正文停留。60 秒无交互后暂停。
/// Stopwatch 保证调整系统时间不会影响阅读时长。
class ReadingTracker {
  ReadingTracker({
    required this.analytics,
    required this.articleId,
    required this.source,
    int Function()? elapsedMs,
    this.scheduleTimer = true,
  }) : _elapsedMs =
           elapsedMs ?? (Stopwatch()..start()).elapsedMillisecondsValue;
  final AnalyticsService analytics;
  final String articleId;
  final String source;
  final int Function() _elapsedMs;
  final bool scheduleTimer;
  Timer? _timer;
  AnalyticsContext? _context;
  String? _readingId;
  bool _active = false;
  bool _closed = false;
  int _lastTick = 0;
  int _lastInteraction = 0;
  int _duration = 0;
  int _reported = 0;
  double _depth = 0;
  bool _engaged = false;
  bool _finished = false;
  final Set<int> _depths = {};

  Map<String, Object?> get properties => {
    'article_id': articleId,
    'reading_id': _readingId!,
    'source': source,
  };

  void _emit(AnalyticsEventName name, Map<String, Object?> extra) {
    unawaited(
      analytics.track(name, {...properties, ...extra}, context: _context),
    );
  }

  void _start() {
    _context = analytics.captureContext();
    _readingId = analyticsId();
    _duration = 0;
    _reported = 0;
    _depth = 0;
    _engaged = false;
    _finished = false;
    _depths.clear();
    _emit(AnalyticsEventName.articleOpen, {});
  }

  void setActive(bool value) {
    if (_closed || value == _active) return;
    tick();
    if (!value) {
      _checkpoint('pause');
      _active = false;
      _timer?.cancel();
      _timer = null;
      return;
    }
    final context = analytics.captureContext();
    if (_readingId == null || context.sessionId != _context?.sessionId) {
      _start();
    }
    _active = true;
    _lastTick = _lastInteraction = _elapsedMs();
    if (scheduleTimer) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
    }
  }

  void interact() {
    if (!_active || _closed) return;
    tick();
    _lastInteraction = _elapsedMs();
  }

  void updateDepth(double value) {
    if (!_active || _closed || !value.isFinite) return;
    tick();
    _depth = math.max(_depth, value.clamp(0.0, 1.0));
    for (final percent in [25, 50, 75, 90, 100]) {
      if (_depth * 100 >= percent && _depths.add(percent)) {
        _emit(AnalyticsEventName.readDepth, {'depth_percent': percent});
      }
    }
    _checkSteps();
  }

  /// 注入单调时钟即可在单测中推进时间，无需等待真实 30 秒。
  void tick() {
    if (!_active || _closed) return;
    final now = _elapsedMs();
    final until = math.min(now, _lastInteraction + 60000);
    _duration += math.max(0, until - _lastTick);
    _lastTick = now;
    _checkSteps();
    if (_duration - _reported >= 15000) _checkpoint('interval');
  }

  void _checkSteps() {
    if (!_engaged && _duration >= 10000) {
      _engaged = true;
      _emit(AnalyticsEventName.readEngaged, {'active_duration_ms': _duration});
    }
    if (!_finished && _duration >= 30000 && _depth >= 0.9) {
      _finished = true;
      _emit(AnalyticsEventName.articleFinish, {
        'active_duration_ms': _duration,
        'max_depth': _depth,
        'finish_rule_version': 1,
      });
    }
  }

  void _checkpoint(String reason) {
    final delta = _duration - _reported;
    if (delta <= 0 || _readingId == null) return;
    _emit(AnalyticsEventName.readDuration, {
      'duration_ms': delta,
      'end_reason': reason,
    });
    _reported = _duration;
  }

  void lookup(String text) {
    if (!_active || text.trim().isEmpty) return;
    interact();
    _emit(AnalyticsEventName.wordLookup, {
      'selection_type': text.trim().split(RegExp(r'\s+')).length > 1
          ? 'phrase'
          : 'word',
    });
  }

  void close() {
    if (_closed) return;
    tick();
    _checkpoint('exit');
    _timer?.cancel();
    _active = false;
    _closed = true;
  }
}

extension on Stopwatch {
  int elapsedMillisecondsValue() => elapsedMilliseconds;
}
