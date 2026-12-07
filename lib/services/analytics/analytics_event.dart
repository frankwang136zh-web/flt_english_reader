import 'dart:convert';
import 'dart:math';

String analyticsId() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

enum AnalyticsEventName {
  appOpen('app_open'),
  articleOpen('article_open'),
  readEngaged('read_engaged'),
  readDuration('read_duration'),
  readDepth('read_depth'),
  wordLookup('word_lookup'),
  articleCollect('article_collect'),
  articleFinish('article_finish');

  const AnalyticsEventName(this.value);
  final String value;
}

/// 在事件发生时冻结身份，补报时不使用当前登录账号。
class AnalyticsContext {
  const AnalyticsContext({
    required this.deviceId,
    required this.userId,
    required this.sessionId,
  });
  final String deviceId;
  final String? userId;
  final String sessionId;
}

class AnalyticsEvent {
  AnalyticsEvent({
    required this.name,
    required this.context,
    required this.appVersion,
    required this.platform,
    required this.ts,
    required Map<String, Object?> properties,
    String? eventId,
  }) : eventId = eventId ?? analyticsId(),
       properties = Map.unmodifiable(properties) {
    final required = switch (name) {
      AnalyticsEventName.appOpen => ['launch_type'],
      AnalyticsEventName.articleCollect => ['article_id', 'action'],
      AnalyticsEventName.articleOpen => ['article_id', 'reading_id', 'source'],
      AnalyticsEventName.readEngaged => [
        'article_id',
        'reading_id',
        'active_duration_ms',
      ],
      AnalyticsEventName.readDuration => [
        'article_id',
        'reading_id',
        'duration_ms',
        'end_reason',
      ],
      AnalyticsEventName.readDepth => [
        'article_id',
        'reading_id',
        'depth_percent',
      ],
      AnalyticsEventName.wordLookup => [
        'article_id',
        'reading_id',
        'selection_type',
      ],
      AnalyticsEventName.articleFinish => [
        'article_id',
        'reading_id',
        'active_duration_ms',
        'max_depth',
        'finish_rule_version',
      ],
    };
    for (final key in required) {
      if (this.properties[key] == null || this.properties[key] == '') {
        throw ArgumentError('Missing $key for ${name.value}');
      }
    }
    jsonEncode(toJson());
  }
  final String eventId;
  final AnalyticsEventName name;
  final AnalyticsContext context;
  final String appVersion;
  final String platform;
  final int ts;
  final Map<String, Object?> properties;

  Map<String, Object?> toJson() => {
    'event_id': eventId,
    'event_name': name.value,
    'schema_version': 1,
    'device_id': context.deviceId,
    'user_id': context.userId,
    'session_id': context.sessionId,
    'app_version': appVersion,
    'platform': platform,
    'ts': ts,
    'properties': properties,
  };
}
