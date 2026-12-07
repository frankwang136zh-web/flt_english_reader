import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_english_reader/model/riverpods/app_config.dart';
import 'package:flutter_english_reader/services/analytics/analytics_service.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_circle_button.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_rounded_container.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_scale_button.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_text.dart';
import 'package:flutter_english_reader/ui/widgets/naviagtor/common_navigation_bar.dart';
import 'package:flutter_english_reader/utils/colors.dart';
import 'package:flutter_english_reader/utils/sizes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';

/// 作业演示入口：只读取本地模拟接收端，不访问外部分析平台。
class AnalyticsDebugPage extends ConsumerStatefulWidget {
  const AnalyticsDebugPage({super.key});
  @override
  ConsumerState<AnalyticsDebugPage> createState() => _AnalyticsDebugPageState();
}

class _AnalyticsDebugPageState extends ConsumerState<AnalyticsDebugPage> {
  AnalyticsService? _analytics;
  Future<Map<String, Object?>>? _snapshot;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    _analytics = ref.read(analyticsProvider);
    _analytics?.addListener(_reload);
    _snapshot = _analytics?.repository.snapshot();
  }

  void _reload() {
    if (!mounted) return;
    final snapshot = _analytics?.repository.snapshot();
    setState(() {
      _snapshot = snapshot;
    });
  }

  @override
  void dispose() {
    _analytics?.removeListener(_reload);
    super.dispose();
  }

  Future<void> _upload() async {
    setState(() => _uploading = true);
    try {
      await _analytics?.flush(force: true);
    } finally {
      if (mounted) {
        setState(() => _uploading = false);
        _reload();
      }
    }
  }

  List<Map<String, Object?>> _rows(Map<String, Object?> data, String key) =>
      (data[key] as List).cast<Map<String, Object?>>();

  Widget _text(
    AppColors colors,
    String text, {
    Color? color,
    CommonTextType type = CommonTextType.medium,
  }) => CommonText(
    text,
    color: color ?? colors.textSecondary,
    type: type,
    maxLines: null,
    lineHeight: 1.5,
  );

  Widget _button(
    AppColors colors, {
    required Widget child,
    required VoidCallback onPress,
    bool primary = false,
    bool selected = false,
    bool enabled = true,
    EdgeInsetsGeometry padding = const EdgeInsets.symmetric(
      horizontal: 14,
      vertical: 12,
    ),
  }) => Semantics(
    selected: selected,
    child: CommonScaleButton(
      active: enabled,
      onPress: onPress,
      child: CommonRoundedContainer(
        cornerRadius: 16,
        backgroundColor: primary
            ? colors.blue.withValues(alpha: enabled ? 1 : 0.45)
            : colors.blue.withValues(alpha: selected ? 0.16 : 0.07),
        padding: padding,
        child: child,
      ),
    ),
  );

  Widget _iconButton(
    AppColors colors,
    IconData icon,
    String label,
    VoidCallback onPress,
  ) => Semantics(
    label: label,
    child: _button(
      colors,
      padding: const EdgeInsets.all(12),
      onPress: onPress,
      child: Icon(icon, color: colors.blue, size: 22),
    ),
  );

  void _showEvent(AppColors colors, Map<String, Object?> row) {
    final json = const JsonEncoder.withIndent(
      '  ',
    ).convert(jsonDecode(row['payload'] as String));
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(20),
        child: CommonRoundedContainer(
          backgroundColor: colors.card,
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CommonText(
                row['event_name'] as String,
                color: colors.blue,
                type: .xlarge,
                fontWeight: .w600,
                maxLines: null,
              ),
              const SizedBox(height: 16),
              Flexible(
                child: SingleChildScrollView(
                  child: SelectionArea(
                    child: _text(
                      colors,
                      json,
                      color: colors.textPrimary,
                      type: .small,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _button(
                colors,
                primary: true,
                onPress: () => Navigator.pop(context),
                child: const CommonText(
                  '关闭',
                  color: Colors.white,
                  textAlign: .center,
                  type: .large,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _section(AppColors colors, String title, List<Widget> children) =>
      CommonRoundedContainer(
        backgroundColor: colors.card,
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CommonText(
              title,
              color: colors.textPrimary,
              fontWeight: .w600,
              type: .xlarge,
              maxLines: null,
            ),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      );

  Widget _funnelStep(
    AppColors colors,
    String label,
    int count,
    int opens,
  ) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _text(colors, label, color: colors.textPrimary, type: .large),
        const SizedBox(height: 4),
        CommonText(
          '$count 次 · ${opens == 0 ? "—" : "${(count * 100 / opens).toStringAsFixed(1)}%"}',
          color: colors.blue,
          fontWeight: .w600,
          type: .xlarge,
          maxLines: null,
        ),
        const SizedBox(height: 10),
        LinearProgressIndicator(
          value: opens == 0 ? 0 : (count / opens).clamp(0, 1),
          color: colors.blue,
          backgroundColor: colors.blue.withValues(alpha: 0.1),
          minHeight: 8,
          borderRadius: BorderRadius.circular(4),
        ),
      ],
    ),
  );

  Widget _modes(AppColors colors, AnalyticsService analytics) {
    const labels = {
      MockUploadMode.normal: '正常接收',
      MockUploadMode.offline: '模拟离线',
      MockUploadMode.failNext: '下一批失败一次',
      MockUploadMode.loseResponse: '接收后丢响应',
    };
    return LayoutBuilder(
      builder: (context, constraints) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final entry in labels.entries)
            SizedBox(
              width: (constraints.maxWidth - 8) / 2,
              child: KeyedSubtree(
                key: ValueKey('analytics-mode-${entry.key.name}'),
                child: _button(
                  colors,
                  selected: analytics.mode == entry.key,
                  onPress: () => analytics.setMode(entry.key),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        analytics.mode == entry.key
                            ? Icons.check_circle_rounded
                            : Icons.circle_outlined,
                        color: colors.blue,
                        size: 20,
                      ),
                      const SizedBox(height: 6),
                      CommonText(
                        entry.value,
                        color: colors.blue,
                        textAlign: .center,
                        fontWeight: analytics.mode == entry.key ? .w600 : .w400,
                        maxLines: null,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _eventRow(
    AppColors colors,
    Map<String, Object?> row, {
    required bool pending,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: CommonScaleButton(
      onPress: () => _showEvent(colors, row),
      child: CommonRoundedContainer(
        backgroundColor: colors.background,
        cornerRadius: 16,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CommonText(
              row['event_name'] as String,
              color: colors.blue,
              fontWeight: .w500,
              maxLines: null,
            ),
            const SizedBox(height: 6),
            _text(
              colors,
              pending
                  ? '重试 ${row['retry_count']} 次 · 下次 ${_time(row['next_retry_at'])}\n${row['last_error'] ?? row['event_id']}'
                  : '${row['article_id'] ?? "App"} · ${_time(row['ts'])}',
              type: .small,
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = AppColors(ref.watch(AppProvider.themeMode));
    final sizes = AppSizes.of(context);
    return Material(
      color: colors.background,
      child: Stack(
        children: [
          Positioned.fill(child: _content(colors, sizes)),
          Align(
            alignment: .topCenter,
            child: IgnorePointer(
              child: LiquidGlassScrollEdge(
                height: sizes.navigationBarHeight + sizes.safeTop + 10,
                color: colors.background,
                edge: .top,
              ),
            ),
          ),
          Align(
            alignment: .topCenter,
            child: CommonNavigationBar(
              backType: .back,
              tralingChild: CommonCircleButton(
                onPressed: () => _reload,
                child: Icon(
                  Icons.refresh,
                  color: colors.textPrimary,
                  size: 28,
                )
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _content(AppColors colors, AppSizes sizes) {
    final analytics = _analytics;
    if (analytics == null) {
      return Center(child: _text(colors, '埋点未启用', color: colors.textPrimary));
    }
    return FutureBuilder<Map<String, Object?>>(
      future: _snapshot,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: _text(colors, '读取失败：${snapshot.error}', color: colors.red),
            ),
          );
        }
        final data = snapshot.data;
        if (data == null) {
          return Center(child: CircularProgressIndicator(color: colors.blue));
        }
        final funnel = data['funnel'] as Map<String, Object?>;
        final opens = funnel['opens'] as int;
        return ListView(
          padding: EdgeInsets.only(
            top: sizes.navigationBarHeight + sizes.safeTop + 18,
            left: sizes.pageHorizontalPadding,
            right: sizes.pageHorizontalPadding,
            bottom: sizes.safeBottom + 20,
          ),
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4, right: 4, bottom: 18),
              child: _text(colors, '纯本地 Mock：事件先进入 SQLite 队列，再批量写入本地模拟接收表。'),
            ),
            _section(colors, '上传控制', [
              _modes(colors, analytics),
              const SizedBox(height: 16),
              _text(
                colors,
                '待上报 ${data['pending']} 条 · 已接收 ${data['received']} 条',
                color: colors.blue,
                type: .large,
              ),
              if (analytics.lastError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: _text(colors, analytics.lastError!, color: colors.red),
                ),
              const SizedBox(height: 14),
              _button(
                colors,
                primary: true,
                enabled: !_uploading,
                onPress: _upload,
                child: CommonText(
                  _uploading ? '正在处理…' : '立即上报 / 重试',
                  color: Colors.white,
                  textAlign: .center,
                  type: .large,
                  fontWeight: .w600,
                  maxLines: null,
                ),
              ),
              const SizedBox(height: 12),
              _text(
                colors,
                '自动每 2 秒检查到期队列，每批最多 20 条；失败按 2、4、8…秒退避，最长 5 分钟。手动重试会跳过等待时间。',
                type: .small,
              ),
            ]),
            _section(colors, '阅读漏斗', [
              _funnelStep(colors, '1. 打开文章', opens, opens),
              _funnelStep(
                colors,
                '2. 有效阅读 ≥10秒',
                funnel['engaged'] as int,
                opens,
              ),
              _funnelStep(colors, '3. 读完', funnel['finishes'] as int, opens),
              const SizedBox(height: 12),
              _text(
                colors,
                '读完 = 当前访问有效阅读 ≥30秒，且正文最大深度 ≥90%。后台、弹窗遮挡不计时；60秒无交互暂停。不同访问不串联。',
                type: .small,
              ),
            ]),
            _section(colors, '近7日有效阅读（北京时间）', [
              if (_rows(data, 'daily').isEmpty) _text(colors, '暂无已接收的阅读时长'),
              for (final day in _rows(data, 'daily'))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: _text(
                    colors,
                    '${day['day']}：${day['minutes']} 分钟',
                    color: colors.blue,
                  ),
                ),
            ]),
            _section(colors, '最近上报结果', [
              if (_rows(data, 'logs').isEmpty) _text(colors, '暂无上传记录'),
              for (final row in _rows(data, 'logs'))
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _text(
                        colors,
                        '${row['status']} · ${row['event_count']} 条',
                        color: row['status'] == 'success'
                            ? colors.green
                            : colors.red,
                      ),
                      _text(
                        colors,
                        '${_time(row['ts'])}\n${row['detail']}',
                        type: .small,
                      ),
                    ],
                  ),
                ),
            ]),
            _section(colors, '待上报队列（最近50条）', [
              if (_rows(data, 'queue').isEmpty) _text(colors, '队列为空'),
              for (final row in _rows(data, 'queue'))
                _eventRow(colors, row, pending: true),
            ]),
            _section(colors, '最近接收事件（点按查看 JSON）', [
              if (_rows(data, 'recent').isEmpty) _text(colors, '暂无事件'),
              for (final row in _rows(data, 'recent'))
                _eventRow(colors, row, pending: false),
            ]),
          ],
        );
      },
    );
  }

  String _time(Object? millis) => DateTime.fromMillisecondsSinceEpoch(
    millis as int,
  ).toLocal().toString().split('.').first;
}
