import 'package:flutter_test/flutter_test.dart';
import 'package:imtihanani/core/data/ministerial_questions_2027.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    resetMinisterialQuestionsForTest();
  });

  test('ensureMinisterialQuestionsLoaded loads all 10003 items from JSON asset', () async {
    final items = await ensureMinisterialQuestionsLoaded();
    expect(items.length, 10003);
    expect(isMinisterialQuestionsLoaded, isTrue);
    expect(kMinisterialQuestions2027.length, 10003);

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

  test('parseMinisterialJsonForTest parses JSON and supports chaptersFor/topicsFor', () {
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
