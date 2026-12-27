import 'package:imtihanani/repositories/quiz_repository.dart';
import 'package:imtihanani/core/storage/prefs_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'phase1_screens_safety_test.dart' show FakeApiGateway;
import 'package:flutter_test/flutter_test.dart';
import 'package:imtihanani/core/data/local_bank_exporter.dart';
import 'package:imtihanani/core/data/ministerial_questions_2027.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
      'prefetch is consumed once per mode; private bank rows and keys never enter offline cache',
      () async {
    SharedPreferences.setMockInitialValues({});
    await PrefsStorage.init();
    final gateway = FakeApiGateway();
    final repo = QuizRepository(gateway);
    gateway.getResponses['raid/active'] = {
      'raid': {'id': 'raid1'}
    };
    gateway.getResponses['royale/active'] = {
      'room': {'id': 'room1'}
    };
    repo.preload();
    expect((await repo.activeRaids())['raid']['id'], 'raid1');
    expect((await repo.activeRoyale())['room']['id'], 'room1');
    expect(gateway.calls.length, 2);
    await repo.activeRoyale();
    expect(gateway.calls.length, 3);
    gateway.getResponses['bank'] = {
      'questions': [
        {'id': 'public', 't': 'public', 'ans': 1, 'exp': 'answer'},
        {
          'id': 'private',
          'gids': ['g1'],
          't': 'secret'
        }
      ]
    };
    await repo.bank();
    gateway.failingGets.add('bank');
    expect((await repo.bank())['questions'], [
      {'id': 'public', 't': 'public'}
    ]);
  });

  setUp(() {
    setMinisterialQuestionsForTest([
      for (final chapter in ['الاستفهام', 'النفي'])
        for (final topic in ['أدوات', 'معاني'])
          for (int i = 0; i < 15; i++)
            MinisterialQaItem(
                subject: 'العربية',
                chapter: chapter,
                topic: topic,
                year: '2025',
                round: 'أول',
                question: '$chapter $topic سؤال $i',
                answer: '$chapter $topic جواب $i'),
      MinisterialQaItem(
          subject: 'العربية',
          chapter: 'الاستفهام',
          year: '',
          round: '',
          question: 'مقال',
          answer: 'نص ' * 60)
    ]);
  });
  tearDown(resetMinisterialQuestionsForTest);
  for (final mode in ['tf', 'mcq', 'written']) {
    test('online $mode respects topic and length', () {
      final quiz = LocalBankExporter.buildCustomOnlineQuiz(
          subject: 'العربية', durationMins: 10, questionCount: 30, mode: mode);
      expect(quiz.questions.length, 30);
      for (final q in quiz.questions) {
        final prefix = q.text.split(' سؤال').first;
        expect(q.text, isNot('مقال'));
        if (mode == 'mcq') {
          expect(q.options.toSet().length, 4);
          expect(q.options.every((s) => s.startsWith(prefix)), isTrue);
          expect(q.options[q.correctIndex], q.modelAnswer);
        } else if (mode == 'tf') {
          final shown = q.text.split('المقترحة: ').last;
          expect(shown.startsWith(prefix), isTrue);
          expect(q.correctIndex, shown == q.modelAnswer ? 0 : 1);
        }
      }
    });
  }
  test('recent questions move behind unseen ones', () {
    final history = LocalBankExporter.history('');
    history.addAll(kMinisterialQuestions2027.take(25).map((x) => x.question));
    final quiz = LocalBankExporter.buildCustomOnlineQuiz(
        subject: 'العربية',
        durationMins: 10,
        questionCount: 30,
        mode: 'written');
    expect(quiz.questions.where((q) => history.contains(q.text)), isEmpty);
    history.clear();
  });
}
