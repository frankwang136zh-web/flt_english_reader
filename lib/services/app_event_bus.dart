import 'package:event_bus/event_bus.dart';

/// 应用共享事件总线。订阅者负责在 dispose 中取消自己的订阅。
final appEventBus = EventBus();

/// 请求播放收藏反馈；不负责修改收藏业务状态。
class ShowFavoriteAnimationEvent {
  const ShowFavoriteAnimationEvent();
}
