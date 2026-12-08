import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'reader_auth_service.dart';

class DeepSeekException implements Exception {
  final String message;
  final int? statusCode;

  const DeepSeekException(this.message, {this.statusCode});

  @override
  String toString() => 'DeepSeekException: $message';
}

/// 返回格式错误时立即报错，不让无效内容进入业务层。
String _text(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('Missing or invalid $key');
  }
  return value;
}

List<String> _strings(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! List ||
      value.isEmpty ||
      value.any((item) => item is! String || item.trim().isEmpty)) {
    throw FormatException('Missing or invalid $key');
  }
  return List<String>.unmodifiable(value.cast<String>());
}

class ReadingQuestion {
  final String question;
  final List<String> options;
  final int answerIndex;
  final String explanation;
  final String evidence;

  ReadingQuestion.fromJson(Map<String, dynamic> json)
    : question = _text(json, 'question'),
      options = _strings(json, 'options'),
      answerIndex = json['answerIndex'] as int,
      explanation = _text(json, 'explanation'),
      evidence = _text(json, 'evidence') {
    if (options.length != 4 || answerIndex < 0 || answerIndex > 3) {
      throw const FormatException('Invalid question options or answerIndex');
    }
  }
}

/// 与本地词典保持一致：en + 实际存在的词性字段。
class WordTranslation {
  final String en;
  final Map<String, String> meanings;

  WordTranslation.fromJson(Map<String, dynamic> json)
    : en = _text(json, 'en'),
      meanings = Map<String, String>.unmodifiable({
        for (final entry in json.entries)
          if (entry.key != 'en') entry.key: _text(json, entry.key),
      }) {
    const fields = {
      'meaning',
      'n',
      'v',
      'vt',
      'vi',
      'adj',
      'adv',
      'prep',
      'pron',
      'conj',
      'interj',
      'art',
      'num',
      'det',
      'aux',
      'modal',
      'abbr',
      'int',
      'excl',
    };
    if (meanings.isEmpty || meanings.keys.any((key) => !fields.contains(key))) {
      throw const FormatException('Invalid dictionary meaning fields');
    }
  }

  String? operator [](String partOfSpeech) => meanings[partOfSpeech];

  Map<String, dynamic> toJson() => {'en': en, ...meanings};
}

class PhraseTranslation {
  final String phrase;
  final String translation;
  final String explanation;

  PhraseTranslation.fromJson(Map<String, dynamic> json)
    : phrase = _text(json, 'phrase'),
      translation = _text(json, 'translation'),
      explanation = _text(json, 'explanation');
}

/// 通过 HTTPS 调用阅读 API，响应直接解析为现有业务模型。
class DeepSeekService {
  DeepSeekService({
    String baseUrl = readerApiBaseUrl,
    String? Function()? readAccessToken,
    http.Client? client,
    this.timeout = const Duration(seconds: 65),
  }) : _baseUrl = Uri.parse(baseUrl),
       _readAccessToken = readAccessToken ?? (() => ReaderAuthService.token),
       _client = client ?? http.Client(),
       _ownsClient = client == null;

  final Uri _baseUrl;
  final String? Function() _readAccessToken;
  final Duration timeout;
  final http.Client _client;
  final bool _ownsClient;

  Future<ReadingQuestion> generateReadingQuestion({
    required String article,
    String level = 'A1',
  }) => _request('/api/v1/reading/questions', {
    'article': article,
    'level': level,
  }, ReadingQuestion.fromJson);

  Future<WordTranslation> translateWord({
    required String word,
    String? context,
  }) => _request('/api/v1/words/lookup', {
    'word': word.trim(),
    'context': ?context,
  }, WordTranslation.fromJson);

  Future<PhraseTranslation> translatePhrase({
    required String phrase,
    String? context,
  }) => _request('/api/v1/phrases/translate', {
    'phrase': phrase.trim(),
    'context': ?context,
  }, PhraseTranslation.fromJson);

  Future<T> _request<T>(
    String path,
    Map<String, String> input,
    T Function(Map<String, dynamic>) parse,
  ) async {
    if (_baseUrl.scheme != 'https' || !_baseUrl.hasAuthority) {
      throw const DeepSeekException('阅读 API 地址必须使用 HTTPS');
    }
    try {
      final request = http.Request('POST', _baseUrl.resolve(path))
        ..followRedirects = false
        ..headers['Content-Type'] = 'application/json; charset=utf-8'
        ..headers['Accept'] = 'application/json'
        ..body = jsonEncode(input);
      final token = _readAccessToken();
      if (token == null || token.isEmpty) {
        throw const DeepSeekException('请先登录后使用在线功能', statusCode: 401);
      }
      request.headers['Authorization'] = 'Bearer $token';
      final response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = switch (response.statusCode) {
          401 || 403 => '登录已失效，请退出后重新登录',
          429 => '请求过于频繁，请稍后重试',
          503 => '阅读 API 暂不可用',
          504 => '请求超时，请重试',
          _ => '请求失败（HTTP ${response.statusCode}）',
        };
        throw DeepSeekException(message, statusCode: response.statusCode);
      }
      return parse(
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>,
      );
    } on DeepSeekException {
      rethrow;
    } on TimeoutException {
      throw const DeepSeekException('请求超时，请重试');
    } on http.ClientException {
      throw const DeepSeekException('网络连接失败，请稍后重试');
    } catch (_) {
      throw const DeepSeekException('返回数据格式不正确，请重试');
    }
  }

  void close() {
    if (_ownsClient) _client.close();
  }
}
