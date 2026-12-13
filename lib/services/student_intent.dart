/// يفهم "نية" الطالب من صيغ الطلب الشائعة (اشرحلي، بسطلي، لخصلي، مثال، علل...).
///
/// الهدف شيئان:
/// 1) إزالة كلمات الطلب من نص البحث حتى لا تُضعف نتيجة البحث المحلي
///    (كلمة "اشرحلي" ليست في الكتاب فكانت تخفض نسبة التطابق وتدفع التطبيق إلى Gemini).
/// 2) معرفة نوع الجواب المطلوب (شرح، تبسيط، تلخيص، مثال...) لتنسيق الرد المحلي
///    وتمريره للخادم ليكتب الرد بالأسلوب المناسب وبأقل عدد من الكلمات (تكلفة أقل).
///
/// القاموس نصي صغير (بضعة كيلوبايتات) ولا يؤثر على حجم التطبيق.
library;

enum StudentIntent {
  none,
  explain,
  simplify,
  summarize,
  example,
  define,
  compare,
  reason,
  solve,
  memorize,
  expand,
  quiz;

  /// نوايا لا يمكن للمرجع المحلي تلبيتها (توليد أسئلة / توسع) فتذهب للذكاء مباشرة.
  bool get needsOnline => this == expand || this == quiz;
}

class StudentIntentDetector {
  StudentIntentDetector._();

  static final RegExp _tashkeelRe =
      RegExp(r'[\u0617-\u061A\u064B-\u0652\u0670\u0640]');
  static final RegExp _alefRe = RegExp(r'[أإآٱ]');
  static final RegExp _nonWordRe = RegExp(r'[^\w\s\u0600-\u06FF]');
  static final RegExp _spaceRe = RegExp(r'\s+');

  /// تطبيع يوافق تطبيع القاعدة المحلية + توحيد حروف اللهجة العراقية (گ→ك، چ→ج، پ→ب، ڤ→ف).
  static String norm(String text) {
    var s = text.toLowerCase().replaceAll(_tashkeelRe, '');
    s = s.replaceAll(_alefRe, 'ا').replaceAll('ى', 'ي').replaceAll('ة', 'ه');
    s = s
        .replaceAll('گ', 'ك')
        .replaceAll('چ', 'ج')
        .replaceAll('پ', 'ب')
        .replaceAll('ڤ', 'ف');
    s = s.replaceAll(_nonWordRe, ' ').replaceAll(_spaceRe, ' ').trim();
    return s;
  }

  /// لواحق تلتصق بفعل الأمر: اشرح+لي، بسط+لنا، فهم+ني ...
  static const List<String> _clitics = [
    'لي',
    'لنا',
    'لك',
    'لينا',
    'ها',
    'ه',
    'هم',
    'لها',
    'له',
    'ني',
    'نا',
    'وا',
    'ي',
  ];

  /// الأفعال: [bare] تصح وحدها وبلواحق، و[cliticOnly] لا تُعتبر طلباً إلا مع لاحقة
  /// (مثل "بسط" وحدها قد تعني بسط الكسر في الرياضيات، أما "بسطلي" فطلب تبسيط).
  static Set<String> _forms(
    List<String> bare,
    List<String> cliticOnly, [
    List<String> words = const [],
  ]) {
    final out = <String>{};
    for (final w in words) {
      out.add(norm(w));
    }
    for (final b in bare) {
      final nb = norm(b);
      out.add(nb);
      for (final c in _clitics) {
        out.add('$nb$c');
      }
    }
    for (final r in cliticOnly) {
      final nr = norm(r);
      for (final c in _clitics) {
        out.add('$nr$c');
      }
    }
    return out;
  }

  static List<String> _phrases(List<String> raw) =>
      raw.map(norm).where((e) => e.isNotEmpty).toList();

  /// ترتيب الأولوية عند تعدد النوايا في جملة واحدة.
  static const List<StudentIntent> _priority = [
    StudentIntent.expand,
    StudentIntent.quiz,
    StudentIntent.simplify,
    StudentIntent.summarize,
    StudentIntent.example,
    StudentIntent.compare,
    StudentIntent.memorize,
    StudentIntent.reason,
    StudentIntent.solve,
    StudentIntent.define,
    StudentIntent.explain,
  ];

  static final Map<StudentIntent, Set<String>> _tokens = {
    StudentIntent.explain: _forms(
      ['اشرح', 'شرح', 'وضح', 'اوضح', 'فسر'],
      ['فهم'],
      ['فهمت', 'فاهم', 'فاهمه', 'شرحه'],
    ),
    StudentIntent.simplify: _forms(
      ['ابسط'],
      ['بسط', 'سهل'],
      ['مبسط', 'مبسطه', 'ببساطه', 'بساطه'],
    ),
    StudentIntent.summarize: _forms(
      ['لخص', 'اختصر'],
      [],
      ['خلاصه', 'ملخص', 'ملخصات', 'موجز', 'مختصر', 'باختصار', 'تلخيص'],
    ),
    StudentIntent.example: _forms(
      [],
      [],
      ['مثال', 'امثله', 'مثاله', 'مثلي'],
    ),
    StudentIntent.define: _forms(
      ['عرف'],
      [],
      ['تعريف', 'تعريفات', 'ماهو', 'ماهي'],
    ),
    StudentIntent.compare: _forms(
      ['قارن'],
      ['فرق'],
      ['مقارنه', 'مقارنات'],
    ),
    StudentIntent.reason: _forms(
      ['علل'],
      [],
      ['تعليل', 'تعاليل', 'ليش', 'لويش', 'لماذا', 'لمذا'],
    ),
    StudentIntent.solve: _forms(
      ['احسب', 'احل', 'حلل', 'جاوب'],
      ['حل'],
    ),
    // "حفظ" وحدها محتوى منهجي (حفظ الطاقة/الشحنة) فلا تُعامل كطلب؛ نقبل فقط احفظ/للحفظ/حفظني.
    StudentIntent.memorize: _forms(
      ['احفظ'],
      [],
      ['للحفظ', 'حفظني', 'حفظلي', 'حفظنا'],
    ),
    StudentIntent.expand: _forms(
      [],
      ['وسع'],
      ['بالتفصيل', 'بتفصيل', 'تفصيلي', 'مفصل', 'مفصله', 'توسع', 'بتوسع'],
    ),
    StudentIntent.quiz: _forms(
      [],
      ['اختبر', 'امتحن', 'اسال'],
      ['دربني'],
    ),
  };

  static final Map<StudentIntent, List<String>> _phraseMap = {
    StudentIntent.explain: _phrases([
      'ما فهمت',
      'ماني فاهم',
      'مو فاهم',
      'شنو يعني',
      'شلون يشتغل',
      'كيف يشتغل',
      'ماذا يعني',
      'شنو معنى',
    ]),
    StudentIntent.simplify: _phrases([
      'بشكل مبسط',
      'بطريقه سهله',
      'بكلمات سهله',
      'بطريقه مبسطه',
      'مثل الاطفال',
      'اسلوب بسيط',
      'بلغه بسيطه',
    ]),
    StudentIntent.summarize: _phrases([
      'بشكل مختصر',
      'اهم النقاط',
      'نقاط مهمه',
      'اهم شي',
      'اهم شيء',
      'الخلاصه',
    ]),
    StudentIntent.example: _phrases([
      'عطني مثال',
      'اعطني مثال',
      'عطيني مثال',
      'اعطيني مثال',
      'اذكر مثال',
      'مثال على',
    ]),
    StudentIntent.define: _phrases([
      'ما هو',
      'ما هي',
      'ما المقصود',
      'شنو هو',
      'شنو هي',
      'شنو المقصود',
      'ماذا نعني',
    ]),
    StudentIntent.compare: _phrases([
      'الفرق بين',
      'ما الفرق',
      'شنو الفرق',
      'وجه الشبه',
      'اوجه الشبه',
      'اوجه الاختلاف',
    ]),
    StudentIntent.reason: _phrases([
      'ما سبب',
      'شنو سبب',
      'ما السبب',
      'لاي سبب',
      'ليش يصير',
    ]),
    StudentIntent.solve: _phrases([
      'كيف احسب',
      'شلون احسب',
      'شلون احل',
      'كيف احل',
      'خطوات الحل',
    ]),
    StudentIntent.memorize: _phrases([
      'اريد احفظ',
      'كيف احفظ',
      'شلون احفظ',
    ]),
    StudentIntent.expand: _phrases([
      'اشرح اكثر',
      'وضح اكثر',
      'شرح اكثر',
      'اكثر تفصيل',
      'زياده شرح',
      'شرح مفصل',
      'بشكل مفصل',
    ]),
    StudentIntent.quiz: _phrases([
      'سوي اختبار',
      'سوي لي اختبار',
      'اعطني اسئله',
      'اعطيني اسئله',
      'اعطني اسئلة',
    ]),
  };

  /// كلمات مجاملة وحشو شائعة عند الطلاب العراقيين لا تفيد البحث.
  static const List<String> _polite = [
    'لي',
    'لنا',
    'لك',
    'رجاء',
    'لطفا',
    'لو',
    'سمحت',
    'عمي',
    'استاذ',
    'استاذه',
    'اخي',
    'اختي',
    'حبيبي',
    'عزيزي',
    'تكرم',
    'تكرمي',
    'شكرا',
    'يخليك',
    'والديك',
    'ضروري',
    'عطني',
    'عطيني',
    'اعطني',
    'اعطيني',
    'عطينا',
    'خليني',
    'بسرعه',
    'تقدر',
    'تكدر',
    'ممكن',
  ];

  static final Set<String> _fillers = {
    for (final s in _tokens.values) ...s,
    for (final w in _polite) norm(w),
  };

  /// هل هذه الكلمة طلب/مجاملة لا علاقة لها بمحتوى السؤال؟ (تُستبعد من كلمات البحث)
  static bool isFiller(String token) => _fillers.contains(norm(token));

  /// يكتشف نية الطالب من نص السؤال، ويعيد [StudentIntent.none] إن لم يجد.
  static StudentIntent detect(String query) {
    final q = norm(query);
    if (q.isEmpty) return StudentIntent.none;
    final padded = ' $q ';
    final tokens = q.split(' ').toSet();
    for (final intent in _priority) {
      final set = _tokens[intent];
      if (set != null) {
        for (final t in tokens) {
          if (set.contains(t)) return intent;
        }
      }
      final phrases = _phraseMap[intent];
      if (phrases != null) {
        for (final ph in phrases) {
          if (padded.contains(' $ph ')) return intent;
        }
      }
    }
    return StudentIntent.none;
  }
}
