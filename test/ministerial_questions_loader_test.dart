import 'package:flutter_test/flutter_test.dart';
import 'package:imtihanani/core/data/ministerial_questions_2027.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    resetMinisterialQuestionsForTest();
  });

  test('ensureMinisterialQuestionsLoaded loads all 9999 items from JSON asset',
      () async {
    final items = await ensureMinisterialQuestionsLoaded();
    expect(items.length, 9999);
    expect(isMinisterialQuestionsLoaded, isTrue);
    expect(kMinisterialQuestions2027.length, 9999);

    for (final item in items) {
      expect(item.subject.trim(), isNotEmpty);
      expect(item.question.trim(), isNotEmpty);
      expect(item.answer.trim(), isNotEmpty);
    }

    final subjects = items.map((e) => e.subject).toSet();
    expect(
      subjects,
      containsAll(['الفيزياء', 'الكيمياء', 'الأحياء', 'الرياضيات']),
    );
  });

  test('records and exported IDs are unique; homework is marked', () async {
    final items = await ensureMinisterialQuestionsLoaded();
    final unique = items
        .map((q) => (
              q.subject,
              q.chapter,
              q.topic,
              q.year,
              q.round,
              q.question,
              q.answer
            ))
        .toSet();
    expect(unique.length, 9999);
    expect(items.indexed.map((e) => e.$2.originalIndex ?? e.$1).toSet().length,
        9999);
    expect(items.where((q) => q.needsEducationalReview).length, 13);
    expect(
        items.every(
            (q) => q.needsEducationalReview == (q.answer.trim() == 'واجب')),
        isTrue);
  });

  test('compound year and round filters use complete values', () {
    expect(matchesMinisterialYear('2014, 2016', '2016'), isTrue);
    expect(matchesMinisterialYear('12016', '2016'), isFalse);
    const rounds = 'الدور الأول (الأنبار)، الدور الثالث (خارج القطر)';
    expect(matchesMinisterialRound(rounds, 'الدور الأول'), isTrue);
    expect(matchesMinisterialRound(rounds, 'الدور الثالث'), isTrue);
    expect(matchesMinisterialRound(rounds, 'الدور الثاني'), isFalse);
  });

  test(
      'parseMinisterialJsonForTest parses JSON and supports chaptersFor/topicsFor',
      () {
    const sampleJson = '''
    [
      {
        "subject": "الفيزياء",
        "chapter": "الفصل الأول — المتسعات",
        "topic": "العازل الكهربائي",
        "year": "2025",
        "round": "الدور الأول",
        "question": "علل يقل فرق الجهد؟",
        "answer": "بسبب المجال المعاكس داخل العازل."
      }
    ]
    ''';

    final parsed = parseMinisterialJsonForTest(sampleJson);
    setMinisterialQuestionsForTest(parsed);

    expect(parsed.length, 1);
    expect(
      MinisterialQaItem.chaptersFor('الفيزياء'),
      ['الفصل الأول — المتسعات'],
    );
    expect(
      MinisterialQaItem.topicsFor('الفيزياء', 'الفصل الأول — المتسعات'),
      ['العازل الكهربائي'],
    );
  });
}
