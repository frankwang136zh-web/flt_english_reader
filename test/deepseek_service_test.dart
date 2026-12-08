import 'dart:convert';

import 'package:flutter_english_reader/services/deepseek_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('word request calls the reader API and parses flat JSON', () async {
    final client = MockClient((request) async {
      expect(
        request.url.toString(),
        'https://47.116.55.99/api/v1/words/lookup',
      );
      expect(request.headers['authorization'], 'Bearer test');
      expect(jsonDecode(request.body), {'word': 'books'});
      return http.Response(
        jsonEncode({
          'en': 'books',
          'n': '书籍（book 的复数形式）',
          'v': '预订（book 的第三人称单数形式）',
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    addTearDown(client.close);
    final service = DeepSeekService(
      readAccessToken: () => 'test',
      client: client,
    );
    final result = await service.translateWord(word: 'books');
    expect(result.en, 'books');
    expect(result['n'], '书籍（book 的复数形式）');
    expect(result['adj'], isNull);
    expect(result.toJson(), {
      'en': 'books',
      'n': '书籍（book 的复数形式）',
      'v': '预订（book 的第三人称单数形式）',
    });
  });

  test('rejects HTTP failures without exposing response body', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/api/v1/phrases/translate');
      return http.Response('private-body', 401);
    });
    addTearDown(client.close);
    final service = DeepSeekService(
      readAccessToken: () => 'test',
      client: client,
    );
    await expectLater(
      service.translatePhrase(phrase: 'give up'),
      throwsA(
        isA<DeepSeekException>()
            .having((e) => e.statusCode, 'status', 401)
            .having(
              (e) => e.toString().contains('private-body'),
              'redacted',
              false,
            ),
      ),
    );
  });

  test('dictionary entry supports meaning and rejects invalid fields', () {
    expect(
      WordTranslation.fromJson({
        'en': 'a',
        'meaning': '字母 A',
        'art': '一个',
      }).toJson(),
      {'en': 'a', 'meaning': '字母 A', 'art': '一个'},
    );
    for (final invalid in <Map<String, dynamic>>[
      {'en': 'book'},
      {'en': 'book', 'n': ''},
      {
        'en': 'book',
        'n': ['书'],
      },
      {'en': 'book', 'lemma': 'book'},
    ]) {
      expect(() => WordTranslation.fromJson(invalid), throwsFormatException);
    }
  });

  test(
    'reading question sends article and parses the server response',
    () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/api/v1/reading/questions');
        expect(jsonDecode(request.body), {
          'article': 'Tom reads.',
          'level': 'B1',
        });
        return http.Response(
          jsonEncode({
            'question': 'What does Tom do?',
            'options': ['Reads', 'Sleeps', 'Runs', 'Cooks'],
            'answerIndex': 0,
            'explanation': '汤姆在阅读。',
            'evidence': 'Tom reads.',
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      addTearDown(client.close);
      final service = DeepSeekService(
        readAccessToken: () => 'test',
        client: client,
      );
      final question = await service.generateReadingQuestion(
        article: 'Tom reads.',
        level: 'B1',
      );
      expect(question.answerIndex, 0);
      expect(question.evidence, 'Tom reads.');
    },
  );

  test('rejects invalid reading answer', () {
    expect(
      () => ReadingQuestion.fromJson({
        'question': 'Why?',
        'options': ['A', 'B', 'C', 'D'],
        'answerIndex': 4,
        'explanation': '说明',
        'evidence': 'Text',
      }),
      throwsFormatException,
    );
  });
}
