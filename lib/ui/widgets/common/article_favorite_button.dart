import 'dart:async';
import 'package:flutter_english_reader/services/analytics/analytics_event.dart';
import 'package:flutter_english_reader/services/analytics/analytics_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_english_reader/model/models/article_model.dart';
import 'package:flutter_english_reader/model/riverpods/article_favorites_provider.dart';
import 'package:flutter_english_reader/services/app_event_bus.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_circle_button.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_opacity_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 列表和详情共用状态，收藏成功后才播放反馈动画。
class ArticleFavoriteButton extends ConsumerStatefulWidget {
  const ArticleFavoriteButton({
    super.key,
    required this.article,
    required this.color,
    required this.activeColor,
    this.size = 25,
    this.circular = false,
  });
  final ArticleModel article;
  final Color color;
  final Color activeColor;
  final double size;
  final bool circular;
  @override
  ConsumerState<ArticleFavoriteButton> createState() =>
      _ArticleFavoriteButtonState();
}

class _ArticleFavoriteButtonState extends ConsumerState<ArticleFavoriteButton> {
  bool _saving = false;
  Future<void> _toggle() async {
    if (_saving) return;
    setState(() => _saving = true);
    final analytics = ref.read(analyticsProvider);
    final analyticsContext = analytics?.captureContext();
    try {
      final added = await ref
          .read(articleFavoritesProvider.notifier)
          .toggle(widget.article);
      if (added != null && analytics != null) {
        unawaited(
          analytics.track(AnalyticsEventName.articleCollect, {
            'article_id': widget.article.id,
            'action': added ? 'add' : 'remove',
          }, context: analyticsContext),
        );
      }
      if (added == true) appEventBus.fire(const ShowFavoriteAnimationEvent());
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(
          context,
        )?.showSnackBar(const SnackBar(content: Text('收藏操作失败，请重试')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(articleFavoritesProvider);
    final favorite =
        data.asData?.value.any((item) => item.id == widget.article.id) ?? false;
    final icon = _saving
        ? SizedBox.square(
            dimension: widget.size,
            child: const CircularProgressIndicator(strokeWidth: 2),
          )
        : Icon(
            favorite ? Icons.favorite : Icons.favorite_border,
            color: favorite ? widget.activeColor : widget.color,
            size: widget.size,
          );
    return Semantics(
      button: true,
      label: favorite ? '取消收藏文章' : '收藏文章',
      child: widget.circular
          ? CommonCircleButton(onPressed: _saving ? null : _toggle, child: icon)
          : CommonOpacityButton(
              onPress: _toggle,
              active: !_saving,
              child: icon,
            ),
    );
  }
}
