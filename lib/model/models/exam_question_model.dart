import 'dart:math';

import 'package:flutter_english_reader/services/deepseek_service.dart';

/// 本地题库条目，不包含用户收藏或答题状态。
class ExamQuestionModel {
  final String id;
  final String articleId;
  final ReadingQuestion question;

  const ExamQuestionModel({
    required this.id,
    required this.articleId,
    required this.question,
  });

  /// 创建新题时生成 UUID v4；重试插入时复用同一个模型和 ID。
  factory ExamQuestionModel.create({
    required String articleId,
    required ReadingQuestion question,
  }) {
    final random = Random.secure();
    final bytes = List.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    return ExamQuestionModel(
      id: '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}',
      articleId: articleId,
      question: question,
    );
  }

  Map<String, dynamic> get questionJson => {
    'question': question.question,
    'options': question.options,
    'answerIndex': question.answerIndex,
    'explanation': question.explanation,
    'evidence': question.evidence,
  };
}
