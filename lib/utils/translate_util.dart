import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_english_reader/model/models/translation_result.dart';
import 'package:flutter_english_reader/services/deepseek_service.dart';

class TranslateUtil {
  TranslateUtil._() : _service = DeepSeekService(), _bundle = rootBundle;

  static final TranslateUtil instance = TranslateUtil._();
  factory TranslateUtil() => instance;

  @visibleForTesting
  TranslateUtil.forTesting({
    required DeepSeekService service,
    required AssetBundle bundle,
  }) : _service = service,
       _bundle = bundle;

  final DeepSeekService _service;
  final AssetBundle _bundle;
  Future<Map<String, Map<String, dynamic>>>? _dictionary;

  Future<Map<String, Map<String, dynamic>>> _loadDictionary() async {
    try {
      final source = await _bundle.loadString(
        'assets/files/local_e2c_dic/e2c.json',
      );
      final json = jsonDecode(source) as Map<String, dynamic>;
      return {
        for (final item
            in (json['content'] as List).cast<Map<String, dynamic>>())
          (item['en'] as String).trim().toLowerCase(): item,
      };
    } catch (_) {
      _dictionary = null; // 加载失败允许下次重试，不将资源错误视为词条缺失。
      rethrow;
    }
  }

  Future<TranslationResult> translate(String text, {String? context}) async {
    final normalized = text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (normalized.isEmpty) throw ArgumentError('待翻译文本不能为空');
    final words = RegExp(
      r"[A-Za-z0-9]+(?:[-'’][A-Za-z0-9]+)*",
    ).allMatches(normalized).toList();
    if (words.isEmpty) throw ArgumentError('请选择英文单词或短语');
    if (words.length > 1) {
      return TranslationResult.phrase(
        await _service.translatePhrase(phrase: normalized, context: context),
      );
    }
    final word = words.single.group(0)!.replaceAll('’', "'");
    final dictionary = await (_dictionary ??= _loadDictionary());
    final entry = dictionary[word.toLowerCase()];
    if (entry != null) {
      return TranslationResult.word(WordTranslation.fromJson(entry));
    }
    return TranslationResult.word(
      await _service.translateWord(word: word, context: context),
    );
  }
}
