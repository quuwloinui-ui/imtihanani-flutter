import 'package:flutter_test/flutter_test.dart';
import 'package:imtihanani/services/local_kb_service.dart';
import 'package:imtihanani/services/student_intent.dart';

void main() {
  group('StudentIntentDetector.detect', () {
    final cases = <String, StudentIntent>{
      'اشرحلي قانون كولوم': StudentIntent.explain,
      'شرحلي الدرس': StudentIntent.explain,
      'وضحلي رجاءً الاتزان': StudentIntent.explain,
      'شنو يعني الاتزان الكيميائي': StudentIntent.explain,
      'بسطلي المتسعة': StudentIntent.simplify,
      'لخصلي الفصل الاول كيمياء': StudentIntent.summarize,
      'عطيني مثال على الاعداد المركبة': StudentIntent.example,
      'گلي ما هو الحث الكهرومغناطيسي': StudentIntent.define,
      'الفرق بين الانقسام الخيطي والاختزالي': StudentIntent.compare,
      'ليش الماء يغلي': StudentIntent.reason,
      'شلون احل مسألة التفاضل': StudentIntent.solve,
      'كيف احفظ قانون هيس': StudentIntent.memorize,
      'اشرح اكثر عن الترانزستور': StudentIntent.expand,
      'اشرحلنا بالتفصيل المتسعات': StudentIntent.expand,
      'اختبرني بالمتسعات': StudentIntent.quiz,
    };
    cases.forEach((q, expected) {
      test('"$q" → ${expected.name}', () {
        expect(StudentIntentDetector.detect(q), expected);
      });
    });

    test('منهجية: كلمات المحتوى لا تُعتبر طلباً', () {
      expect(StudentIntentDetector.detect('قانون حفظ الطاقة'), StudentIntent.none);
      expect(StudentIntentDetector.detect('بسط ومقام الكسر'), StudentIntent.none);
      expect(StudentIntentDetector.detect('فرق الجهد بين نقطتين'), StudentIntent.none);
      expect(StudentIntentDetector.detect('فصل المخاليط'), StudentIntent.none);
    });

    test('expand و quiz تذهبان للذكاء مباشرة', () {
      expect(StudentIntent.expand.needsOnline, isTrue);
      expect(StudentIntent.quiz.needsOnline, isTrue);
      expect(StudentIntent.explain.needsOnline, isFalse);
    });
  });

  group('extractKeywords تستبعد كلمات الطلب', () {
    test('اشرحلي/بسطلي/لخصلي لا تدخل كلمات البحث', () {
      expect(LocalKbService.extractKeywords('اشرحلي قانون كولوم'),
          ['قانون', 'كولوم']);
      expect(LocalKbService.extractKeywords('بسطلي المتسعة'), ['المتسعه']);
      expect(LocalKbService.extractKeywords('اشرحلي'), isEmpty);
    });

    test('كلمات المحتوى مثل حفظ وفرق وبسط تبقى', () {
      expect(LocalKbService.extractKeywords('قانون حفظ الطاقة'),
          ['قانون', 'حفظ', 'الطاقه']);
      expect(LocalKbService.extractKeywords('فرق الجهد بين نقطتين'),
          ['فرق', 'الجهد', 'نقطتين']);
    });
  });

  group('formatSnippetForIntent', () {
    const raw = 'قانون كولوم: القوة بين شحنتين تتناسب طرديا مع حاصل ضربهما.\n'
        'مثال: شحنتان مقدار كل منهما 2 ميكروكولوم تفصل بينهما مسافة متر.\n'
        'ملاحظة: الوحدة النيوتن.';

    test('التلخيص نقاط', () {
      final out = LocalKbService.formatSnippetForIntent(
          raw, ['كولوم'], StudentIntent.summarize);
      expect(out, contains('•'));
    });

    test('المثال يُستخرج من الصفحة أو يعود فارغاً', () {
      final withEx = LocalKbService.formatSnippetForIntent(
          raw, ['كولوم'], StudentIntent.example);
      expect(withEx, startsWith('مثال'));
      final noEx = LocalKbService.formatSnippetForIntent(
          'قانون كولوم: القوة بين شحنتين.', ['كولوم'], StudentIntent.example);
      expect(noEx, isEmpty);
    });

    test('التبسيط أقصر من الشرح', () {
      final long = List.filled(30, 'جملة تشرح الفكرة بتفصيل.').join(' ');
      final simple = LocalKbService.formatSnippetForIntent(
          long, ['الفكره'], StudentIntent.simplify);
      final explain = LocalKbService.formatSnippetForIntent(
          long, ['الفكره'], StudentIntent.explain);
      expect(simple.length, lessThanOrEqualTo(explain.length));
    });
  });
}
