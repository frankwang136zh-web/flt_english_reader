import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_english_reader/services/deepseek_service.dart';
import 'package:flutter_english_reader/utils/translate_util.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('local lookup, missing word fallback and phrase routing', () async {
    final calls = <Map<String, dynamic>>[];
    final client = MockClient((request) async {
      final input = jsonDecode(request.body) as Map<String, dynamic>;
      expect(
        request.url.path,
        input.containsKey('phrase')
            ? '/api/v1/phrases/translate'
            : '/api/v1/words/lookup',
      );
      calls.add(input);
      final result = input.containsKey('phrase')
          ? {
              'phrase': input['phrase'],
              'translation': '放弃',
              'explanation': '停止尝试',
            }
          : {'en': input['word'], 'n': '测试释义'};
      return http.Response(
        jsonEncode(result),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    addTearDown(client.close);
    final util = TranslateUtil.forTesting(
      service: DeepSeekService(readAccessToken: () => 'test', client: client),
      bundle: rootBundle,
    );
    final local = await util.translate('  ABANDON! ');
    expect(local.word!.en, 'abandon');
    expect(local.word!['v'], isNotEmpty);
    final hyphenated = await util.translate('3d-printed');
    expect(hyphenated.word!['adj'], isNotEmpty);
    expect(calls, isEmpty);

    final missing = await util.translate('xyzmissingtestword');
    expect(missing.word!.en, 'xyzmissingtestword');
    expect(calls.last['word'], 'xyzmissingtestword');
    final phrase = await util.translate(' give\n up ');
    expect(phrase.phrase!.translation, '放弃');
    expect(calls.last['phrase'], 'give up');
    expect(calls, hasLength(2));
    await expectLater(util.translate('   '), throwsArgumentError);
    expect(identical(TranslateUtil(), TranslateUtil.instance), isTrue);
  });
}
