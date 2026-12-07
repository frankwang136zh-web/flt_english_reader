import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'analytics_event.dart';
import 'analytics_repository.dart';

/// 默认禁用，main 注入实际实例；Widget 单测无需访问真实埋点数据库。
final analyticsProvider = Provider<AnalyticsService?>((ref) => null);

enum MockUploadMode { normal, offline, failNext, loseResponse }

class AnalyticsService extends ChangeNotifier {
  AnalyticsService({
    required this.repository,
    required this.deviceId,
    required String Function() ownerId,
    this.appVersion = '1.0.0+1',
    this.platform = 'test',
    DateTime Function()? now,
  }) : _ownerId = ownerId,
       _now = now ?? DateTime.now;

  static Future<AnalyticsService> create({
    required String Function() ownerId,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    var deviceId = prefs.getString('analytics_device_id');
    if (deviceId == null) {
      deviceId = analyticsId();
      await prefs.setString('analytics_device_id', deviceId);
    }
    return AnalyticsService(
      repository: AnalyticsRepository(),
      deviceId: deviceId,
      ownerId: ownerId,
      platform: defaultTargetPlatform.name,
      appVersion: const String.fromEnvironment(
        'APP_VERSION',
        defaultValue: '1.0.0+1',
      ),
    );
  }

  final AnalyticsRepository repository;
  final String deviceId;
  final String appVersion;
  final String platform;
  final String Function() _ownerId;
  final DateTime Function() _now;
  String _sessionId = analyticsId();
  String? _lastOwner;
  DateTime? _backgroundAt;
  Future<void> _writes = Future.value();
  Future<void>? _upload;
  Timer? _timer;
  bool _disposed = false;
  String? lastError;
  MockUploadMode mode = MockUploadMode.normal;

  AnalyticsContext captureContext() {
    final owner = _ownerId();
    if (_lastOwner != null && _lastOwner != owner) _sessionId = analyticsId();
    _lastOwner = owner;
    return AnalyticsContext(
      deviceId: deviceId,
      userId: owner.startsWith('guest:') ? null : owner,
      sessionId: _sessionId,
    );
  }

  void start() {
    _timer ??= Timer.periodic(
      const Duration(seconds: 2),
      (_) => unawaited(flush()),
    );
    unawaited(track(AnalyticsEventName.appOpen, {'launch_type': 'cold_start'}));
    unawaited(flush()); // 冷启动补报已经持久化的旧队列。
  }

  void setForeground(bool foreground) {
    if (!foreground) {
      _backgroundAt ??= _now();
    } else {
      final background = _backgroundAt;
      if (background != null &&
          _now().difference(background) >= const Duration(minutes: 30)) {
        _sessionId = analyticsId();
      }
      _backgroundAt = null;
      unawaited(flush());
    }
  }

  /// 非阻塞业务；身份和时间立即捕获，串行落盘失败不会破坏后续事件。
  Future<void> track(
    AnalyticsEventName name,
    Map<String, Object?> properties, {
    AnalyticsContext? context,
  }) {
    try {
      final event = AnalyticsEvent(
        name: name,
        context: context ?? captureContext(),
        appVersion: appVersion,
        platform: platform,
        ts: _now().millisecondsSinceEpoch,
        properties: properties,
      );
      _writes = _writes
          .then((_) async {
            await repository.enqueue(event);
            _notify();
          })
          .catchError((Object error, StackTrace stack) {
            lastError = '事件保存失败：$error';
            debugPrint(lastError);
            _notify();
          });
      return _writes;
    } catch (error) {
      lastError = '事件参数错误：$error';
      _notify();
      return Future.value();
    }
  }

  void setMode(MockUploadMode value) {
    mode = value;
    _notify();
  }

  Future<void> flush({bool force = false}) {
    if (_upload != null) return _upload!;
    final operation = _flush(force);
    _upload = operation;
    return operation.whenComplete(() => _upload = null);
  }

  Future<void> _flush(bool force) async {
    await _writes;
    try {
      if (force) await repository.makeDue(_now().millisecondsSinceEpoch);
      // 一次最多十批，防止大量历史队列长时间占用一次任务。
      for (var batch = 0; batch < 10; batch++) {
        final rows = await repository.due(_now().millisecondsSinceEpoch);
        if (rows.isEmpty) break;
        try {
          if (mode == MockUploadMode.offline) throw StateError('模拟离线');
          if (mode == MockUploadMode.failNext) {
            mode = MockUploadMode.normal;
            throw StateError('模拟接收端失败');
          }
          await repository.receive(rows);
          if (mode == MockUploadMode.loseResponse) {
            mode = MockUploadMode.normal;
            throw StateError('模拟接收成功后响应丢失');
          }
          await repository.acknowledge(rows);
          await repository.log(
            _now().millisecondsSinceEpoch,
            rows.length,
            'success',
            '本地模拟接收成功（event_id 去重）',
          );
          lastError = null;
        } catch (error) {
          lastError = error.toString();
          await repository.retry(
            rows,
            _now().millisecondsSinceEpoch,
            lastError!,
          );
          await repository.log(
            _now().millisecondsSinceEpoch,
            rows.length,
            'failed',
            lastError!,
          );
          break;
        }
      }
    } catch (error) {
      lastError = '队列处理失败：$error';
    } finally {
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
