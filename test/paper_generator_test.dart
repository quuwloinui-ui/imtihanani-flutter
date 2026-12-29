import 'dart:math';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:imtihanani/core/data/ministerial_questions_2027.dart';
import 'package:imtihanani/core/theme/app_theme.dart';
import 'package:imtihanani/screens/ministerial/paper_generator.dart';
import 'package:imtihanani/screens/ministerial/paper_plan.dart';
import 'package:imtihanani/screens/ministerial/practice_paper.dart';
import 'package:material_ui/material_ui.dart';

const _subject = 'الفيزياء';
MinisterialQaItem _item(
  int n, {
  String topic = 'المتسعات',
  String chapter = 'الأول',
  String subject = _subject,
  bool review = false,
  String? text,
}) => MinisterialQaItem(
  subject: subject,
  topic: topic,
  chapter: chapter,
  question: text ?? 'نص المسألة رقم $n',
  year: '2025',
  round: 'الأول',
  answer: 'الجواب الصحيح $n',
  needsEducationalReview: review,
);
List<MinisterialQaItem> _pool(int n) => List.generate(n, (i) => _item(i));
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Mixed paper follows the six-question reference with exact submarks',
    () {
      final bank = PaperBank(_pool(48), _subject, {}, {});
      final paper = bank.generate(
        questions: 6,
        marks: 20,
        pattern: BranchPattern.mixed,
        random: Random(13),
      );
      expect(paper.map((s) => s.length), [3, 3, 2, 2, 2, 2]);
      expect(paper[0].map((p) => p.points), [10, 4, 6]);
      expect(paper[1].map((p) => p.points), [10, 5, 5]);
      expect(paper[2].map((p) => p.points), [10, 10]);
      final all = paper.expand((s) => s).expand((p) => p.prompts).toList();
      expect(all.toSet(), hasLength(all.length));
      for (final q in all) {
        expect(q.answer.endsWith(q.question.split(' ').last), isTrue);
      }
    },
  );
  test('Filters, missing figure, review flags and duplicate questions cannot be bypassed by a shortage', () {
    final bank = PaperBank(
      [
        ..._pool(11),
        _item(10, text: 'س2 / نص المسألة رقم 10؟'),
        _item(17, chapter: 'الثاني'),
        _item(19, topic: 'غيره'),
        _item(21, subject: 'الأحياء'),
        _item(24, review: true),
        _item(25, text: 'حسب الشكل المجاور احسب السعة'),
        _item(26, text: 'س فكر تابع للسؤال أعلاه: احسب السعة'),
      ],
      _subject,
      {'الأول'},
      {'المتسعات'},
    );
    expect(bank.size, 11);
    expect(
      bank.generate(questions: 6, marks: 20, pattern: BranchPattern.mixed),
      isEmpty,
    );
    expect(
      bank.generate(questions: 4, marks: 20, pattern: BranchPattern.three),
      isEmpty,
    );
    final mixed = bank.generate(
      questions: 5,
      marks: 25,
      pattern: BranchPattern.mixed,
    );
    expect(mixed.map((s) => s.length), [3, 2, 2, 2, 2]);
  });
  test('All supported counts, patterns and mark settings keep every required branch', () {
    final rng = Random(47);
    for (int n = 2; n <= 8; n++) {
      for (final pattern in BranchPattern.values) {
        for (final mark in [10, 20, 25]) {
          for (int extra = 0; extra < 9; extra++) {
            final pool = List.generate(
              pattern.requiredItems(n) + extra,
              (i) => _item(i, chapter: 'فصل ${i % 4}'),
            );
            final rows = PaperBank(pool, _subject, {}, {}).generate(
              questions: n,
              marks: mark,
              pattern: pattern,
              random: rng,
            );
            expect(rows.length, n);
            final all = rows.expand((s) => s).expand((p) => p.prompts).toList();
            expect(all.toSet().length, all.length);
            for (final row in rows) {
              expect(row.map((p) => p.points).reduce((a, b) => a + b), mark);
              expect(
                row.map((p) => p.letter).join(),
                row.length == 2 ? 'AB' : 'ABC',
              );
              if (pattern != BranchPattern.mixed) {
                expect(row.length, pattern == BranchPattern.two ? 2 : 3);
              }
            }
          }
        }
      }
    }
  });
  test(
    'Scientific units and exponents are isolated inside Arabic paragraphs',
    () {
      expect(
        scientificText('احسب 9.66×10⁻⁶ m الآن'),
        contains('\u20669.66×10⁻⁶ m\u2069'),
      );
      expect(paperText('س44: 3.5 × 10'), '3.5 × 10');
      expect(paperText('سقط الضوء'), 'سقط الضوء');
    },
  );
  test('Printed fractions, angles and subitem markers keep their order', () {
    expect(
      scientificText('حثه (4/(5π) H) بزاوية (53°)'),
      'حثه \u2066(4/(5π) H)\u2069 بزاوية \u2066(53°)\u2069',
    );
    expect(
      paperText('2 عندما تثار الذرة :\na الأول\nb الثاني'),
      'عندما تثار الذرة :\n\u2066a)\u2069 الأول\n\u2066b)\u2069 الثاني',
    );
    expect(paperText('2 فولت هي القوة الدافعة'), startsWith('2 فولت'));
    expect(
      paperText('احسب: 1) المقاومة 2) التيار'),
      'احسب:\n\u20661)\u2069 المقاومة\n\u20662)\u2069 التيار',
    );
  });
  test('Numbered tasks do not receive a second set of item numbers', () {
    final tasks = List.generate(
      20,
      (i) => _item(i, text: 'س$i كتاب: احسب للمسألة $i: 1- المقاومة 2- التيار'),
    );
    final paper = PaperBank(
      tasks,
      _subject,
      {},
      {},
    ).generate(questions: 6, marks: 20, pattern: BranchPattern.two);
    expect(
      _item(
        3,
        topic: 'اسئلة الفصل الثامن',
        text: '2 يفضل استعمال الليزر',
      ).printedPrompt,
      'يفضل استعمال الليزر',
    );
    expect(_item(1, text: '2 فولت').printedPrompt, '2 فولت');
    expect(paper, hasLength(6));
    for (final part in paper.expand((s) => s)) {
      expect(part.prompts, hasLength(1));
    }
    expect(paperText(tasks.first.question), startsWith('احسب'));
    expect(scientificText('سعة C₁=6μF'), contains('\u2066C₁=6μF\u2069'));
    expect(
      paperText('س1 أختر :\n1 العبارة\na واحد\nb اثنان'),
      startsWith('أختر :\nالعبارة'),
    );
  });
  test(
    'Every subject in the bundled bank can generate complete, distinct forms',
    () async {
      final all = parseMinisterialJsonForTest(
        await rootBundle.loadString(
          'assets/data/ministerial_questions_2027.json',
        ),
      );
      for (final sub in all.map((q) => q.subject).toSet()) {
        final bank = PaperBank(all, sub, {}, {});
        List<MinisterialQaItem> draw(int seed) => bank
            .generate(
              questions: 6,
              marks: 20,
              pattern: BranchPattern.mixed,
              random: Random(seed),
            )
            .expand((q) => q)
            .expand((p) => p.prompts)
            .toList();
        final a = draw(3);
        expect(a.length, greaterThanOrEqualTo(14));
        expect(
          a.every((q) => q.subject == sub && !q.needsEducationalReview),
          isTrue,
        );
        expect(a, isNot(equals(draw(9))));
      }
    },
  );
  for (final mode in Brightness.values) {
    testWidgets(
      'Generate, zoom, view answers and edit on 320px in ${mode.name}',
      (t) async {
        await t.binding.setSurfaceSize(const Size(320, 660));
        addTearDown(() => t.binding.setSurfaceSize(null));
        final settings = PaperSettings(_subject);
        await t.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildTheme(mode, null),
            home: Scaffold(
              body: Directionality(
                textDirection: TextDirection.rtl,
                child: PaperGenerator(
                  settings: settings,
                  pool: _pool(22),
                  onSubject: (_) {},
                  onRetry: () {},
                  loading: false,
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        await t.tap(find.text('الفصول'));
        await t.pumpAndSettle();
        await t.tap(find.text('الأول'));
        await t.pumpAndSettle();
        await t.tap(find.text('تطبيق ( 1 )'));
        await t.pumpAndSettle();
        expect(settings.chapters, {'الأول'});
        await t.tap(find.text('ثلاثة فروع'));
        await t.pumpAndSettle();
        final create = find.text('أنشئ ورقة الامتحان الآن');
        await t.dragUntilVisible(
          create,
          find.byType(ListView).first,
          const Offset(0, -190),
        );
        await t.pumpAndSettle();
        await t.tap(create);
        await t.pumpAndSettle();
        expect(find.byType(PracticePaper), findsOneWidget);
        expect(find.text('C)'), findsNWidgets(6));
        expect(find.textContaining('الجواب الصحيح'), findsNothing);
        await t.tap(find.byTooltip('تكبير أو تصغير'));
        await t.pumpAndSettle();
        expect(
          t
              .widget<InteractiveViewer>(find.byType(InteractiveViewer))
              .transformationController!
              .value
              .getMaxScaleOnAxis(),
          greaterThan(1),
        );
        await t.tap(find.text('عرض الإجابات النموذجية'));
        await t.pumpAndSettle();
        expect(find.textContaining('الجواب الصحيح'), findsWidgets);
        await t.tap(find.byTooltip('نموذج آخر'));
        await t.pumpAndSettle();
        expect(find.textContaining('الجواب الصحيح'), findsNothing);
        await t.tap(find.byTooltip('تعديل الإعدادات'));
        await t.pumpAndSettle();
        expect(settings.pattern, BranchPattern.three);
        expect(find.text('الأول'), findsOneWidget);
      },
    );
  }
  testWidgets('Long papers flow onto additional sheets with all branches', (
    t,
  ) async {
    final qs = List.generate(
      24,
      (i) => _item(i, text: '${'مسألة طويلة ' * 35}$i'),
    );
    final doc = PaperDocument(
      subject: _subject,
      branch: 'العلمي',
      kind: 'فصلي',
      time: 'ساعتان',
      count: 5,
      marks: 20,
      sections: PaperBank(
        qs,
        _subject,
        {},
        {},
      ).generate(questions: 8, marks: 20, pattern: BranchPattern.three),
    );
    expect(doc.pageCount, greaterThan(1));
    await t.pumpWidget(
      MaterialApp(
        home: SingleChildScrollView(child: PracticePaper.preview(doc)),
      ),
    );
    expect(find.text('A)'), findsNWidgets(8));
    expect(find.text('C)'), findsNWidgets(8));
    expect(find.text('انتهت الأسئلة'), findsOneWidget);
    expect(find.textContaining('مسألة طويلة'), findsNWidgets(24));
  });
}
