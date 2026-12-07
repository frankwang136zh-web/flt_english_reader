import 'helpers/legacy_reading_schema.dart';
import 'dart:io';

import 'package:flutter_english_reader/model/models/exam_question_model.dart';
import 'package:flutter_english_reader/services/db_manager.dart';
import 'package:flutter_english_reader/services/deepseek_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  test(
    'upgrades v1 and stores multiple questions without overwriting',
    () async {
      final directory = await Directory.systemTemp.createTemp('exam_db_test');
      addTearDown(() => directory.delete(recursive: true));
      final path = '${directory.path}/test.db';
      final old = await databaseFactoryFfi.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) async {
            await db.execute(legacyReadingRecordsSql);
            await db.insert('reading_records', {'article_id': 'preserved'});
          },
        ),
      );
      await old.close();
      final manager = DBManager.forTesting(
        factory: databaseFactoryFfi,
        path: path,
      );
      ReadingQuestion question(String text) => ReadingQuestion.fromJson({
        'question': text,
        'options': ['A', 'B', 'C', 'D'],
        'answerIndex': 1,
        'explanation': '中文解析',
        'evidence': 'Original text.',
      });
      final first = ExamQuestionModel.create(
        articleId: 'article1',
        question: question('Why?'),
      );
      final second = ExamQuestionModel.create(
        articleId: 'article1',
        question: question('What?'),
      );
      expect(first.id, isNot(second.id));
      await Future.wait(
        List.generate(20, (_) => manager.insertExamQuestion(first)),
      );
      await manager.insertExamQuestion(second);
      final saved = (await manager.getExamQuestion(first.id))!;
      expect(saved.questionJson, first.questionJson);
      expect(saved.articleId, 'article1');
      expect(
        await manager.getExamQuestionsByArticleId('article1'),
        hasLength(2),
      );
      expect(await manager.getExamQuestionsByArticleId('missing'), isEmpty);
      expect(await manager.getExamQuestion('missing'), isNull);
      await expectLater(
        manager.insertExamQuestion(
          ExamQuestionModel(
            id: first.id,
            articleId: 'article2',
            question: first.question,
          ),
        ),
        throwsStateError,
      );
      final connection = await databaseFactoryFfi.openDatabase(path);
      expect(await connection.getVersion(), 7);
      expect(
        (await connection.query('reading_records')).single['article_id'],
        'preserved',
      );
      await connection.close();
    },
  );
}
