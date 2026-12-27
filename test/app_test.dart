import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtihanani/core/storage/prefs_storage.dart';
import 'package:imtihanani/core/theme/app_theme.dart';
import 'package:imtihanani/core/utils/app_log.dart';
import 'package:imtihanani/core/utils/formatters.dart';
import 'package:imtihanani/models/exam_model.dart';
import 'package:imtihanani/models/quiz_model.dart';
import 'package:imtihanani/models/submission_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('ExamModel statusAt transitions correctly', () {
    const exam =
        ExamModel(id: 'ex1', title: 'رياضيات', start: 1000000, mins: 60);
    expect(exam.statusAt(900000), ExamStatus.up);
    expect(exam.statusAt(1000000), ExamStatus.open);
    expect(exam.statusAt(1000000 + 60 * 60000), ExamStatus.open);
    expect(exam.statusAt(1000000 + 61 * 60000), ExamStatus.end);
  });

  test('Formatters formatClock formats hours and minutes cleanly', () {
    expect(Formatters.formatClock(0), '00:00');
    expect(Formatters.formatClock(65000), '01:05');
    expect(Formatters.formatClock(3661000), '1:01:01');
  });

  test('AppTheme mixColor and hex validation work accurately', () {
    final mixed = AppTheme.mixColor(
        const Color(0xFF000000), const Color(0xFFFFFFFF), 0.5);
    expect((mixed.r * 255).round(), inInclusiveRange(127, 128));
    expect(AppTheme.isValidHex('#4338ca'), isTrue);
    expect(AppTheme.isValidHex('xyz'), isFalse);
  });

  test('DrawStroke round-trips JSON cleanly', () {
    final stroke =
        DrawStroke(colorHex: '#e11d48', width: 3.0, points: [10, 20, 30, 40]);
    final decoded = DrawStroke.fromJson(stroke.toJson());
    expect(decoded.colorHex, '#e11d48');
    expect(decoded.points, [10.0, 20.0, 30.0, 40.0]);
  });

  group('Quiz models', () {
    test('quiz for managers keeps the answer, max points computed', () {
      final quiz = OnlineQuizModel.fromJson({
        'id': 'qz1',
        'title': 'اختبار الكيمياء',
        'start': 1000000,
        'mins': 15,
        'qs': [
          {
            't': 'ما رمز الماء؟',
            'opts': ['H2O', 'CO2', 'O2', 'NaCl'],
            'ans': 0,
            'pts': 10
          },
          {
            't': 'سؤال ثان',
            'opts': ['أ', 'ب'],
            'ans': 1,
            'pts': 5
          },
        ],
      });
      expect(quiz.maxPoints, 15);
      expect(quiz.questions.first.options.first, 'H2O');
      expect(quiz.questions.first.correctIndex, 0);
    });

    test('quiz for students has no answer (server hides it)', () {
      final quiz = OnlineQuizModel.fromJson({
        'id': 'qz2',
        'title': 'اختبار',
        'start': 0,
        'mins': 10,
        'qs': [
          {
            't': 'سؤال',
            'opts': ['أ', 'ب'],
            'pts': 10
          },
        ],
      });
      expect(quiz.questions.single.correctIndex, -1);
    });

    test('OnlineQuizModel.statusAt transitions', () {
      const quiz = OnlineQuizModel(id: 'a', title: 't', start: 1000, mins: 1);
      expect(quiz.statusAt(500), 'up');
      expect(quiz.statusAt(1000), 'open');
      expect(quiz.statusAt(1000 + 60000), 'open');
      expect(quiz.statusAt(1000 + 60001), 'end');
      expect(
          const OnlineQuizModel(
                  id: 'a', title: 't', start: 0, mins: 5, ended: true)
              .statusAt(1),
          'end');
    });

    test('QuizReviewItem parses server review and ignores garbage', () {
      final list = QuizReviewItem.listFrom([
        {'ans': 2, 'exp': 'شرح', 'ok': true},
        'bad',
        {'ans': 1, 'ok': false},
      ]);
      expect(list.length, 2);
      expect(list.first.ok, isTrue);
      expect(list.first.correctIndex, 2);
      expect(list.last.explanation, '');
      expect(QuizReviewItem.listFrom(null), isEmpty);
    });

    test('ChallengeModel parses JSON', () {
      final ch = ChallengeModel.fromJson({
        'id': 'c1',
        'quizId': 'qz1',
        'quizTitle': 'اختبار الكيمياء',
        'fromCode': 'A1',
        'fromName': 'أحمد',
        'toCode': 'RANDOM',
        'toName': 'خصم عشوائي',
      });
      expect(ch.toCode, 'RANDOM');
      expect(ch.fromScore, isNull);
      expect(ch.winnerCode, '');
    });

    test('BankQuestionModel without answer gives -1 and safe quiz question',
        () {
      final b = BankQuestionModel.fromJson({
        'id': 'b1',
        't': 'س',
        'opts': ['أ', 'ب'],
        'type': 'mcq'
      });
      expect(b.correctIndex, -1);
      expect(b.toQuizQuestion().correctIndex, 0);
    });
  });

  group('PrefsStorage', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await PrefsStorage.init();
    });

    test('quick phrases round-trip and are capped at 12', () async {
      await PrefsStorage.setQuickPhrases(List.generate(20, (i) => 'p$i'));
      expect(PrefsStorage.getQuickPhrases().length, 12);
      await PrefsStorage.setQuickPhrases([]);
      expect(PrefsStorage.getQuickPhrases(), isEmpty);
    });

    test('device id is stable once generated', () {
      final a = PrefsStorage.getDeviceId();
      expect(a, isNotEmpty);
      expect(PrefsStorage.getDeviceId(), a);
    });

    test('celebration flag is per code and exam', () async {
      await PrefsStorage.markCelebrated('s1', 'e1');
      expect(PrefsStorage.hasCelebrated('s1', 'e1'), isTrue);
      expect(PrefsStorage.hasCelebrated('s1', 'e2'), isFalse);
    });
  });

  test('AppLog records errors and forwards them to the sink', () {
    final seen = <String>[];
    AppLog.sink = (where, e, st) => seen.add('$where:$e');
    AppLog.error('test', 'boom');
    AppLog.sink = null;
    expect(seen, ['test:boom']);
    expect(AppLog.recent.last, contains('boom'));
  });
}
