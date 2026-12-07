import 'package:flutter_english_reader/model/riverpods/app_config.dart';
import 'package:flutter_english_reader/services/app_event_bus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_english_reader/model/models/article_model.dart';
import 'package:flutter_english_reader/services/common_navigator_service.dart';
import 'package:flutter_english_reader/services/deepseek_service.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_popup_view.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_rounded_container.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_scale_button.dart';
import 'package:flutter_english_reader/ui/widgets/common/common_text.dart';
import 'package:flutter_english_reader/utils/colors.dart';
import 'package:flutter_english_reader/utils/sizes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ExamPopup extends ConsumerStatefulWidget {
  const ExamPopup({super.key, required this.articleModel, this.onCompleted});

  final ArticleModel articleModel;
  final VoidCallback? onCompleted;

  static Future<void> present(
    ArticleModel article, {
    VoidCallback? onCompleted,
  }) async {
    await CommonPopupView.present(
      ExamPopup(articleModel: article, onCompleted: onCompleted),
      type: .fullscreen,
    );
  }

  @override
  ConsumerState<ExamPopup> createState() => _ExamPopupState();
}

class _ExamPopupState extends ConsumerState<ExamPopup> {
  late final DeepSeekService _service;
  late Future<ReadingQuestion> _question;
  int? _selectedIndex;
  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    _service = DeepSeekService();
    _loadQuestion();
  }

  void _loadQuestion() {
    _selectedIndex = null;
    _submitted = false;
    _question = _service.generateReadingQuestion(
      article: widget.articleModel.content,
      level: widget.articleModel.level,
    );
  }

  @override
  void didUpdateWidget(covariant ExamPopup oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.articleModel != widget.articleModel) _loadQuestion();
  }

  @override
  void dispose() {
    _service.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.colorWithTheme(ref.watch(AppProvider.themeMode));
    final sizes = AppSizes.of(context);
    return Padding(
      padding: .only(
        left: sizes.pageHorizontalPadding,
        top: 40,
        right: sizes.pageHorizontalPadding,
      ),
      child: Column(
        crossAxisAlignment: .start,
        children: [
          SizedBox(
            height: 48,
            child: Row(
              spacing: 20,
              children: [
                CommonText(
                  '阅读理解',
                  type: .xxlarge,
                  color: colors.textPrimary,
                  fontWeight: .w500,
                ),
                Spacer(),
                CommonScaleButton(
                  onPress: () {
                    // DBManager.instance.insertExamQuestion(record)
                  },
                  child: Icon(
                    Icons.bookmark_outline_rounded,
                    color: colors.textPrimary,
                    fontWeight: .w500,
                    size: 28,
                  ),
                ),
                CommonScaleButton(
                  onPress: () => CommonNavigatorService.instance.pop(),
                  child: Icon(
                    Icons.close_rounded,
                    color: colors.textPrimary,
                    fontWeight: .w600,
                    size: 28,
                  ),
                ),
                // Expanded(
                //   child: ,
                // ),

                // IconButton(
                //   tooltip: '关闭',
                //   onPressed: () => Navigator.of(context).pop(),
                //   icon: Icon(Icons.close_rounded, color: colors.textSecondary),
                // ),
              ],
            ),
          ),
          Container(height: 1, color: colors.textPrimary.withAlpha(20)),
          Expanded(
            child: FutureBuilder<ReadingQuestion>(
              future: _question,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return Center(
                    child: Column(
                      mainAxisSize: .min,
                      children: [
                        CircularProgressIndicator(color: colors.blue),
                        const SizedBox(height: 16),
                        CommonText('正在生成阅读题…', color: colors.textSecondary),
                      ],
                    ),
                  );
                }
                if (snapshot.hasError) {
                  final error = snapshot.error;
                  return Center(
                    child: Column(
                      mainAxisSize: .min,
                      children: [
                        CommonText(
                          error is DeepSeekException
                              ? error.message
                              : '题目生成失败，请重试',
                          color: colors.textSecondary,
                          maxLines: 4,
                        ),
                        TextButton(
                          onPressed: () => setState(_loadQuestion),
                          child: const Text('重试'),
                        ),
                      ],
                    ),
                  );
                }
                final question = snapshot.requireData;
                return ListView(
                  padding: EdgeInsets.only(
                    top: 16,
                    bottom: sizes.safeBottom + 10,
                  ),
                  children: [
                    CommonText(
                      question.question,
                      type: .xlarge,
                      color: colors.textPrimary,
                      maxLines: 30,
                      fontWeight: .w500,
                    ),
                    const SizedBox(height: 20),
                    ...List.generate(question.options.length, (index) {
                      final correct =
                          _submitted && index == question.answerIndex;
                      final wrong =
                          _submitted && index == _selectedIndex && !correct;
                      final selected = index == _selectedIndex;
                      final color = correct
                          ? colors.green
                          : wrong
                          ? colors.red
                          : selected
                          ? colors.blue
                          : colors.textPrimary;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Semantics(
                          selected: selected,
                          child: CommonScaleButton(
                            active: !_submitted,
                            onPress: () =>
                                setState(() => _selectedIndex = index),
                            child: CommonRoundedContainer(
                              cornerRadius: 16,
                              backgroundColor: color.withValues(
                                alpha: selected || correct ? 0.12 : 0.04,
                              ),
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                crossAxisAlignment: .baseline,
                                textBaseline: .alphabetic,
                                children: [
                                  CommonText(
                                    '${String.fromCharCode(65 + index)}.',
                                    color: color,
                                    type: .large,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: CommonText(
                                      question.options[index],
                                      color: color,
                                      type: .large,
                                      maxLines: 30,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                    const SizedBox(height: 8),
                    if (!_submitted)
                      CommonScaleButton(
                        active: _selectedIndex != null,
                        onPress: () {
                          if (_submitted || _selectedIndex == null) return;
                          setState(() => _submitted = true);
                          widget.onCompleted?.call();
                          if (_selectedIndex == question.answerIndex) {
                            appEventBus.fire(
                              const ShowCelebrationAnimationEvent(),
                            );
                          }
                        },
                        child: CommonRoundedContainer(
                          height: 50,
                          width: double.infinity,
                          alignment: .center,
                          cornerRadius: 16,
                          backgroundColor: _selectedIndex == null
                              ? colors.textSecondary.withAlpha(50)
                              : colors.blue,
                          child: const CommonText(
                            '确认答案',
                            color: Colors.white,
                            type: .large,
                          ),
                        ),
                      ),
                    if (_submitted) ...[
                      CommonText(
                        _selectedIndex == question.answerIndex
                            ? '回答正确'
                            : '正确答案：${String.fromCharCode(65 + question.answerIndex)}',
                        color: colors.green,
                        type: .large,
                        fontWeight: .w500,
                      ),
                      const SizedBox(height: 12),
                      CommonText(
                        question.explanation,
                        color: colors.textPrimary,
                        maxLines: 100,
                        type: .large,
                      ),
                      const SizedBox(height: 16),
                      CommonText('原文依据', color: colors.textSecondary),
                      const SizedBox(height: 8),
                      CommonText(
                        question.evidence,
                        color: colors.textPrimary,
                        maxLines: 100,
                        type: .large,
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
