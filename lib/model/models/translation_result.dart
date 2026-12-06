import 'package:flutter_english_reader/services/deepseek_service.dart';

/// 单词释义和短语翻译的统一查询结果。
class TranslationResult {
  final WordTranslation? word;
  final PhraseTranslation? phrase;

  const TranslationResult.word(WordTranslation value)
    : word = value,
      phrase = null;

  const TranslationResult.phrase(PhraseTranslation value)
    : word = null,
      phrase = value;
}
