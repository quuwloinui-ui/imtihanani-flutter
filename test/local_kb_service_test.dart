import 'package:flutter_test/flutter_test.dart';
import 'package:imtihanani/services/local_kb_service.dart';
import 'package:sqflite/sqflite.dart';

class _FakeDatabase implements Database {
  _FakeDatabase({
    required this.configRows,
    required this.chunkRows,
  });

  final List<Map<String, Object?>> configRows;
  final List<Map<String, Object?>> chunkRows;
  String? lastSql;
  List<Object?>? lastArgs;

  @override
  bool get isOpen => true;

  @override
  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) async {
    lastSql = sql;
    lastArgs = arguments;
    if (sql.contains('FROM config')) {
      return configRows;
    }
    if (sql.contains('PRAGMA user_version')) {
      return [
        {'user_version': 3},
      ];
    }
    if (sql.contains('FROM chunks_fts')) {
      return chunkRows;
    }
    return const [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  tearDown(() {
    LocalKbService.instance.resetForTest();
  });

  group('LocalKbService normalization & cleaning', () {
    test('normalizeAr strips tashkeel, unifies Arabic letters, and lowercases English', () {
      expect(
        LocalKbService.normalizeAr('الإتّزانُ الكِيميائيُّ و ATP و DNA'),
        'الاتزان الكيميائي و atp و dna',
      );
      expect(
        LocalKbService.normalizeAr('المُشْتَقَّةُ الأُولى'),
        'المشتقه الاولي',
      );
    });

    test('cleanDisplayText removes bidi control chars, U+FFFD, and PUA', () {
      const dirty = '\u202b\u202aتعريف\u202c المتسعة \ufffd\uf080 الكهربائية\u200f';
      expect(
        LocalKbService.cleanDisplayText(dirty),
        'تعريف المتسعة الكهربائية',
      );
    });
  });

  group('LocalKbService stemming, Iraqi dialect & bilingual expansion', () {
    test('extractKeywords filters Iraqi dialect & English stopwords', () {
      expect(
        LocalKbService.extractKeywords('شلون احل مسألة التفاضل'),
        ['التفاضل'],
      );
      expect(
        LocalKbService.extractKeywords('What is the transistor in physics?'),
        ['transistor', 'physics'],
      );
    });

    test('expandTermVariants connects المشتقة with اشتقاق and تفاضل', () {
      final variants = LocalKbService.expandTermVariants('المشتقه');
      expect(variants, containsAll(['مشتقه', 'اشتقاق', 'تفاضل']));
    });

    test('expandTermVariants maps English scientific terms to Arabic curriculum', () {
      expect(
        LocalKbService.expandTermVariants('transistor'),
        contains('ترانزستور'),
      );
      expect(
        LocalKbService.expandTermVariants('equilibrium'),
        contains('اتزان'),
      );
      expect(
        LocalKbService.expandTermVariants('atp'),
        contains('ادينوسين'),
      );
    });

    test('hasSolutionIntent detects Arabic and Iraqi solution queries', () {
      expect(LocalKbService.hasSolutionIntent('شلون احل مسألة التوازي'), isTrue);
      expect(LocalKbService.hasSolutionIntent('تنبيه وزاري للمتسعات'), isTrue);
      expect(LocalKbService.hasSolutionIntent('تعريف الاتزان الكيميائي'), isFalse);
    });
  });

  group('LocalKbService smart answer extraction & formatting', () {
    test('extractRelevantAnswer selects the matching paragraph instead of page top', () {
      final page = [
        'مقدمة عامة عن الفصل الأول وتاريخ الفيزياء وتطور الأجهزة المختبرية عبر السنين.',
        'أهداف الدرس: أن يتعرف الطالب على الأجهزة الكهربائية الأساسية واستخداماتها.',
        'تعريف المتسعة الكهربائية: هي جهاز يستعمل لتخزين الشحنات الكهربائية والطاقة الكهربائية.',
        'ملاحظة: تقاس السعة بوحدة الفاراد نسبة إلى العالم مايكل فاراداي.',
      ].join('\n\n');

      final snippet = LocalKbService.extractRelevantAnswer(
        page,
        ['المتسعه', 'الكهربائيه'],
        maxLength: 260,
      );
      expect(snippet, contains('تعريف المتسعة الكهربائية'));
      expect(snippet, isNot(contains('مقدمة عامة')));
    });

    test('formatSourceLabel formats book, malzama, and wazariat properly', () {
      expect(LocalKbService.formatSourceLabel('الفيزياء', 'book'), 'كتاب الفيزياء');
      expect(
        LocalKbService.formatSourceLabel('ملزمة الأحياء - سالم آل منصور (ج1)', 'malzama'),
        'ملزمة الأحياء - سالم آل منصور (ج1)',
      );
      expect(LocalKbService.formatSourceLabel('الكيمياء', 'wazariat'), 'وزاريات الكيمياء');
    });
  });

  group('LocalKbService search, thresholds & fallback', () {
    test('rejects out-of-scope queries immediately', () async {
      final db = _FakeDatabase(
        configRows: [
          {'key': 'out_of_scope_keywords', 'value': 'سياسة,انتخابات,كرة قدم'},
          {'key': 'out_of_scope_reply', 'value': 'عذراً، أنا مخصص لمنهج السادس الإعدادي فقط.'},
        ],
        chunkRows: const [],
      );
      await LocalKbService.instance.initForTest(db);

      final res = await LocalKbService.instance.answer('نتائج انتخابات البرلمان');
      expect(res.mode, 'out_of_scope');
      expect(res.answeredLocally, isTrue);
    });

    test('returns local_answer for high-quality, high-coverage match', () async {
      final db = _FakeDatabase(
        configRows: const [],
        chunkRows: [
          {
            'id': 10,
            'subject': 'الكيمياء',
            'doc_type': 'book',
            'page_num': 75,
            'raw_text': 'الاتزان الكيميائي: هو حالة اتزان ديناميكي تتساوى فيها سرعة التفاعل الأمامي مع سرعة التفاعل الخلفي.',
            'norm_text': 'الاتزان الكيميائي هو حاله اتزان ديناميكي تتساوي فيها سرعه التفاعل الامامي مع سرعه التفاعل الخلفي',
            'solution_notes': 'انتبه: التفاعل لا يتوقف عند الاتزان بل يستمر بالاتجاهين.',
            'norm_notes': 'انتبه التفاعل لا يتوقف عند الاتزان بل يستمر بالاتجاهين',
            'quality_score': 1.0,
            'rank': -4.5,
          },
        ],
      );
      await LocalKbService.instance.initForTest(db);

      final res = await LocalKbService.instance.answer('ما هو الاتزان الكيميائي');
      expect(res.mode, 'local_answer');
      expect(res.answeredLocally, isTrue);
      expect(res.subject, 'الكيمياء');
      expect(res.pageNum, 75);
      expect(res.answer, contains('الاتزان الكيميائي'));
      expect(res.answer, contains('تنبيه وزاري وملاحظات الحل'));
    });

    test('falls back to Gemini when quality_score is low (OCR noise)', () async {
      final db = _FakeDatabase(
        configRows: const [],
        chunkRows: [
          {
            'id': 99,
            'subject': 'ملزمة الأحياء - سالم آل منصور (ج2)',
            'doc_type': 'malzama',
            'page_num': 1,
            'raw_text': 'شيعه ندم ا 61 التكاثر اللاجنسي في البدائيات',
            'norm_text': 'شيعه ندم ا 61 التكاثر اللاجنسي في البدائيات',
            'solution_notes': '',
            'norm_notes': '',
            'quality_score': 0.35,
            'rank': -2.1,
          },
        ],
      );
      await LocalKbService.instance.initForTest(db);

      final res = await LocalKbService.instance.answer('التكاثر اللاجنسي');
      expect(res.mode, 'gemini_fallback');
      expect(res.answeredLocally, isFalse);
      expect(res.contextBlocks, isNotEmpty);
    });

    test('falls back to Gemini when keyword coverage is below 0.75 threshold', () async {
      final db = _FakeDatabase(
        configRows: const [],
        chunkRows: [
          {
            'id': 20,
            'subject': 'العربي - الجزء الأول',
            'doc_type': 'book',
            'page_num': 12,
            'raw_text': 'الفاعل اسم مرفوع تقدمه فعل تام مبني للمعلوم.',
            'norm_text': 'الفاعل اسم مرفوع تقدمه فعل تام مبني للمعلوم',
            'solution_notes': '',
            'norm_notes': '',
            'quality_score': 1.0,
            'rank': -1.8,
          },
        ],
      );
      await LocalKbService.instance.initForTest(db);

      final res = await LocalKbService.instance.answer('إعراب الفاعل في الجملة الفعلية');
      expect(res.mode, 'gemini_fallback');
      expect(res.answeredLocally, isFalse);
    });

    test('matches Iraqi dialect query using stem/synonym expansion', () async {
      final db = _FakeDatabase(
        configRows: const [],
        chunkRows: [
          {
            'id': 33,
            'subject': 'الرياضيات',
            'doc_type': 'book',
            'page_num': 94,
            'raw_text': 'الاشتقاق والتفاضل: لإيجاد المشتقة الأولى للدالة نطبق قواعد الاشتقاق.',
            'norm_text': 'الاشتقاق والتفاضل لايجاد المشتقه الاولي للداله نطبق قواعد الاشتقاق',
            'solution_notes': 'وزاري: تحقق من استمرارية الدالة قبل الاشتقاق.',
            'norm_notes': 'وزاري تحقق من استمراريه الداله قبل الاشتقاق',
            'quality_score': 1.0,
            'rank': -3.4,
          },
        ],
      );
      await LocalKbService.instance.initForTest(db);

      final res = await LocalKbService.instance.answer('شلون احل مسألة التفاضل');
      expect(res.mode, 'local_answer');
      expect(res.answeredLocally, isTrue);
      expect(res.confidence, 1.0);
    });
  });
}
