import 'dart:math';
import 'dart:convert';
import '../storage/prefs_storage.dart';

import '../../models/quiz_model.dart';
import 'ministerial_questions_2027.dart';

/// تصدير أسئلة `kMinisterialQuestions2027` تلقائياً إلى بنك الأسئلة واختبر نفسك وتحديات الأونلاين
/// مع دعم اختيار الفصل كامل، الوقت حتى 30 دقيقة، الأنماط الأربعة، وقبول الناتج النهائي فقط في المسائل الرياضية.
class LocalBankExporter {
  static const String localQuestionPrefix = 'local_min_';
  static const String localQuizPrefix = 'local_quiz_';

  static const List<String> allSevenSubjects = [
    'التربية الإسلامية',
    'اللغة العربية',
    'اللغة الإنكليزية',
    'الأحياء',
    'الرياضيات',
    'الفيزياء',
    'الكيمياء',
  ];

  static bool isLocalQuestionId(String id) =>
      id.startsWith(localQuestionPrefix);

  static bool isLocalQuizId(String id) => id.startsWith(localQuizPrefix);

  static bool isCalculationQuestion(
      String subject, String question, String answer) {
    if (subject == 'الرياضيات') return true;
    if (subject == 'الفيزياء' || subject == 'الكيمياء') {
      final combined = '$question $answer';
      return RegExp(
              r'(=|\d+[\./×\*]\d+|احسب|جد\s+قيمة|ما\s+مقدار|كم\s+يبلغ|أثبت|برهن|حل\s+المعادلة)')
          .hasMatch(combined);
    }
    return false;
  }

  /// استخراج الناتج النهائي المختصر من الحل الكامل للمسائل الرياضية والحسابية.
  static String extractFinalResult(String fullAnswer) {
    final trimmed = fullAnswer.trim();
    if (trimmed.isEmpty) return '';
    final lines = trimmed
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.isEmpty) return trimmed;
    final last = lines.last;
    // إذا كان السطر الأخير يحتوي على '=' نأخذ الطرف الأخير
    if (last.contains('=')) {
      final parts = last.split('=');
      final rhs = parts.last.trim();
      if (rhs.isNotEmpty) return rhs;
    }
    return last.length <= 80 ? last : last.substring(0, 80);
  }

  static const Set<String> _arabicStopWords = {
    'في', 'من', 'على', 'الى', 'عن', 'ان', 'انها', 'انه', 'التي', 'الذي',
    'الذين', 'اللواتي', 'هو', 'هي', 'هم', 'هن', 'هذا', 'هذه', 'هؤلاء',
    'ذلك', 'تلك', 'مع', 'او', 'كما', 'حيث', 'قد',
    'كان', 'كانت', 'تكون', 'يكون', 'بين', 'عند', 'كل', 'بعد', 'قبل', 'اذا',
    'لكي', 'لان', 'لانه', 'لانها', 'ثم', 'بل', 'حتى', 'منذ', 'اي', 'ايا',
    // كلمات وظيفية إنكليزية شائعة
    'the', 'is', 'are', 'was', 'were', 'am', 'be', 'been', 'being',
    'a', 'an', 'in', 'on', 'at', 'of', 'to', 'for', 'with', 'by', 'from',
    'and', 'or', 'as', 'that', 'this', 'these', 'those', 'it', 'its',
    'he', 'she', 'they', 'we', 'you', 'his', 'her', 'their', 'our',
    'do', 'does', 'did', 'has', 'have', 'had', 'will', 'would', 'can', 'could',
  };

  static const Set<String> _negationWords = {
    'لا',
    'لم',
    'لن',
    'ليس',
    'ليست',
    'ليسوا',
    'غير',
    'عدم',
    'دون',
    'بدون',
    'ما',
    'كلا',
    'ابدا',
    'مستحيل',
    'ينعدم',
    'تنعدم',
    'يخلو',
    'تخلو',
  };

  static const List<Set<String>> _synonymGroups = [
    {'يتصف', 'يتميز', 'يمتاز', 'يتسم', 'يختص', 'يتحلى'},
    {'تتصف', 'تتميز', 'تمتاز', 'تتسم', 'تختص'},
    {'يعبر', 'يصور', 'يصف', 'يجسد', 'يوضح', 'يبين', 'يظهر'},
    {'تعبر', 'تصور', 'تصف', 'تجسد', 'توضح', 'تبين', 'تظهر'},
    {
      'يزداد',
      'تزداد',
      'يكثر',
      'تكثر',
      'يرتفع',
      'ترتفع',
      'يتصاعد',
      'تتصاعد',
      'يتضاعف'
    },
    {
      'يقل',
      'تقل',
      'ينخفض',
      'تنخفض',
      'يتناقص',
      'تتناقص',
      'يهبط',
      'تهبط',
      'يضعف',
      'تضعف'
    },
    {'ينتج', 'تنتج', 'يؤدي', 'تؤدي', 'يسبب', 'تسبب', 'يولد', 'تولد'},
    {'حفظ', 'صون', 'حمايه', 'رعايه', 'وقايه'},
    {'تقليد', 'محاكاه', 'اتباع', 'محافظه', 'موروث'},
    {'تجديد', 'ابتكار', 'حداثه', 'تطوير', 'ابداع'},
    {'تحول', 'تغير', 'تبدل', 'انتقال'},
    {'تتحول', 'تتغير', 'تتبدل', 'تنتقل'},
    {'تثبت', 'تؤكد', 'تبرهن', 'تدل', 'تشير'},
    {'يثبت', 'يؤكد', 'يبرهن', 'يدل', 'يشير'},
    {'سريع', 'فوري', 'مباشر', 'عاجل'},
    {'بطيء', 'متدرج', 'تدريجي'},
    {'ضروري', 'لازم', 'اساسي', 'مهم', 'رئيسي', 'جوهري'},
    {'هدف', 'غايه', 'مقصد', 'غرض'},
    {'اهداف', 'غايات', 'مقاصد', 'اغراض'},
    {'بدايه', 'مطلع', 'استهلال', 'افتتاح'},
    {'نهايه', 'خاتمه', 'ختام'},
    {'تشابه', 'تماثل', 'تطابق', 'تقارب'},
    {'اختلاف', 'تباين', 'تفاوت', 'تضاد', 'تناقض'},
    {'حريه', 'تحرر', 'استقلال'},
    {'الوطن', 'وطن', 'بلاد', 'امة', 'شعب'},
    {'كبير', 'عظيم', 'واسع', 'ضخم', 'كثير'},
    {'صغير', 'قليل', 'محدود', 'ضئيل', 'بسيط'},
  ];

  static String _normalizeMathAndText(String s) {
    const arDigits = '٠١٢٣٤٥٦٧٨٩';
    const enDigits = '0123456789';
    var out = s.trim().toLowerCase();
    for (var i = 0; i < 10; i++) {
      out = out.replaceAll(arDigits[i], enDigits[i]);
    }
    out = out
        // إزالة التشكيل والتطويل
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640]'), '')
        // توحيد الحروف العربية المتشابهة
        .replaceAll(RegExp(r'[أإآٱ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي')
        // توحيد الرموز الرياضية
        .replaceAll('×', '*')
        .replaceAll('÷', '/')
        .replaceAll('−', '-')
        .replaceAll(RegExp('[،؛,.()\\[\\]{}:؟?!«»"\'`]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return out;
  }

  static List<String> _extractKeywords(String normalizedText) {
    final raw = normalizedText.split(' ').where((w) => w.isNotEmpty);
    final out = <String>[];
    for (var w in raw) {
      if (_arabicStopWords.contains(w)) continue;
      if (w.startsWith('ال') && w.length > 3) {
        w = w.substring(2);
      } else if ((w.startsWith('وال') ||
              w.startsWith('بال') ||
              w.startsWith('كال') ||
              w.startsWith('فال') ||
              w.startsWith('لل')) &&
          w.length > 4) {
        w = w.startsWith('لل') ? w.substring(2) : w.substring(3);
      }
      if (w.length >= 2 && !_arabicStopWords.contains(w)) {
        out.add(w);
      }
    }
    return out;
  }

  static int _levenshtein(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;
    var prev = List<int>.generate(b.length + 1, (j) => j);
    var curr = List<int>.filled(b.length + 1, 0);
    for (var i = 1; i <= a.length; i++) {
      curr[0] = i;
      for (var j = 1; j <= b.length; j++) {
        final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        final del = prev[j] + 1;
        final ins = curr[j - 1] + 1;
        final sub = prev[j - 1] + cost;
        curr[j] = del < ins ? (del < sub ? del : sub) : (ins < sub ? ins : sub);
      }
      final tmp = prev;
      prev = curr;
      curr = tmp;
    }
    return prev[b.length];
  }

  static bool _areSynonyms(String a, String b) {
    for (final group in _synonymGroups) {
      if (group.contains(a) && group.contains(b)) return true;
    }
    return false;
  }

  static int _countNegations(String normalizedText) {
    var count = 0;
    for (final w in normalizedText.split(' ')) {
      if (_negationWords.contains(w)) count++;
    }
    return count;
  }

  static bool _isFuzzyTokenMatch(String a, String b) {
    if (a == b) return true;
    if (_areSynonyms(a, b)) return true;
    if (a.length >= 4 && b.length >= 4) {
      if (a.contains(b) || b.contains(a)) return true;
    }
    final maxLen = a.length > b.length ? a.length : b.length;
    final dist = _levenshtein(a, b);
    if (maxLen >= 8) return dist <= 2;
    if (maxLen >= 4) return dist <= 1;
    return false;
  }

  static List<BankQuestionModel>? _cachedAllQuestions;

  static List<BankQuestionModel> allBankQuestions() {
    if (_cachedAllQuestions != null) return _cachedAllQuestions!;
    if (kMinisterialQuestions2027.isEmpty) return const [];
    final out = <BankQuestionModel>[];
    for (var i = 0; i < kMinisterialQuestions2027.length; i++) {
      final item = kMinisterialQuestions2027[i];
      out.add(BankQuestionModel(
        id: '$localQuestionPrefix${item.originalIndex ?? i}',
        subject: item.subject,
        chapter: item.chapter,
        type: 'written',
        text: item.question,
        modelAnswer: item.answer,
        points: 10,
      ));
    }
    _cachedAllQuestions = List<BankQuestionModel>.unmodifiable(out);
    return _cachedAllQuestions!;
  }

  static List<BankQuestionModel> filterBankQuestions({
    String? subject,
    String? chapter,
    String? query,
  }) {
    final qLower = (query ?? '').trim().toLowerCase();
    return allBankQuestions().where((item) {
      if (subject != null &&
          subject.isNotEmpty &&
          subject != 'الكل' &&
          item.subject != subject) {
        return false;
      }
      if (chapter != null &&
          chapter.isNotEmpty &&
          chapter != 'الكل' &&
          chapter != 'الفصل كامل' &&
          item.chapter != chapter) {
        return false;
      }
      if (qLower.isNotEmpty &&
          !item.text.toLowerCase().contains(qLower) &&
          !item.chapter.toLowerCase().contains(qLower)) {
        return false;
      }
      return true;
    }).toList();
  }

  static Map<String, int> countsBySubject() {
    final map = <String, int>{};
    for (final item in kMinisterialQuestions2027) {
      map[item.subject] = (map[item.subject] ?? 0) + 1;
    }
    return map;
  }

  static List<String> chaptersForSubject(String? subject) {
    final set = <String>{};
    for (final item in kMinisterialQuestions2027) {
      if (subject == null ||
          subject.isEmpty ||
          subject == 'الكل' ||
          item.subject == subject) {
        if (item.chapter.trim().isNotEmpty) {
          set.add(item.chapter.trim());
        }
      }
    }
    return set.toList();
  }

  static Map<String, int> chapterCountsForSubject(String subject) {
    final map = <String, int>{};
    for (final item in kMinisterialQuestions2027) {
      if (item.subject == subject) {
        final ch = item.chapter.trim();
        if (ch.isNotEmpty) {
          map[ch] = (map[ch] ?? 0) + 1;
        }
      }
    }
    return map;
  }

  static Map<String, dynamic> gradeLocalBankAnswer(
    BankQuestionModel q, {
    String? writtenAnswer,
    int? choice,
    bool giveUp = false,
  }) {
    if (giveUp) {
      return {
        'correct': false,
        'score': 0,
        'feedback': q.modelAnswer.isNotEmpty ? q.modelAnswer : 'راجع الملزمة',
        'correctIndex': q.correctIndex,
      };
    }
    if ((q.type == 'mcq' || q.type == 'tf') &&
        q.options.isNotEmpty &&
        choice != null) {
      final ok = q.correctIndex >= 0 && choice == q.correctIndex;
      return {
        'correct': ok,
        'score': ok ? q.points : 0,
        'feedback': q.modelAnswer.isNotEmpty
            ? q.modelAnswer
            : (ok ? 'إجابة صحيحة!' : 'راجع الحل النموذجي'),
        'correctIndex': q.correctIndex,
      };
    }
    final userAns = (writtenAnswer ?? '').trim();
    final model = q.modelAnswer.trim();
    final eval = _evaluateWrittenSimilarity(userAns, model, q.points);
    return {
      'correct': eval.correct,
      'score': eval.score,
      'similarity': eval.percent,
      'feedback': eval.feedback,
      'correctIndex': q.correctIndex,
    };
  }

  static ({bool correct, int score, int percent, String feedback})
      _evaluateWrittenSimilarity(String userAns, String model, int maxPoints) {
    if (userAns.isEmpty) {
      return (
        correct: false,
        score: 0,
        percent: 0,
        feedback: model.isNotEmpty ? model : 'لم يتم إدخال إجابة',
      );
    }
    if (model.isEmpty) {
      return (
        correct: false,
        score: 0,
        percent: 0,
        feedback: 'لا يوجد حل نموذجي محفوظ لهذا السؤال',
      );
    }

    final uNorm = _normalizeMathAndText(userAns);
    final mNorm = _normalizeMathAndText(model);
    final finalResNorm = _normalizeMathAndText(extractFinalResult(model));

    // 1) مطابقة مباشرة أو مطابقة الناتج النهائي للمسائل الرياضية والعلمية
    final uCompact = uNorm.replaceAll(' ', '');
    final mCompact = mNorm.replaceAll(' ', '');
    final finalCompact = finalResNorm.replaceAll(' ', '');
    if (finalCompact.isNotEmpty &&
        uCompact.isNotEmpty &&
        (uCompact == finalCompact || finalCompact.endsWith('=$uCompact'))) {
      return (
        correct: true,
        score: maxPoints,
        percent: 100,
        feedback: 'إجابة صحيحة (تطابق الناتج النهائي 100%)\n$model',
      );
    }

    if (uCompact.isNotEmpty &&
        (uCompact == mCompact ||
            (uNorm.length >= 6 && mNorm.contains(uNorm)) ||
            (mNorm.length >= 6 && uNorm.contains(mNorm)))) {
      return (
        correct: true,
        score: maxPoints,
        percent: 100,
        feedback: 'إجابة صحيحة (مطابقة تامة 100%)\n$model',
      );
    }

    // 2) مقارنة الكلمات المفتاحية بالتقريب الإملائي (Fuzzy Matching)
    final uTokens = _extractKeywords(uNorm).toSet().toList();
    final mTokens = _extractKeywords(mNorm).toSet().toList();
    if (uTokens.isEmpty || mTokens.isEmpty) {
      return (
        correct: false,
        score: 0,
        percent: 0,
        feedback: 'الحل النموذجي:\n$model',
      );
    }

    var modelHits = 0;
    for (final mt in mTokens) {
      if (uTokens.any((ut) => _isFuzzyTokenMatch(ut, mt))) {
        modelHits++;
      }
    }

    var userHits = 0;
    for (final ut in uTokens) {
      if (mTokens.any((mt) => _isFuzzyTokenMatch(ut, mt))) {
        userHits++;
      }
    }

    final recall = modelHits / mTokens.length;
    final precision = userHits / uTokens.length;
    // فحص تضاد النفي والإثبات (مثلاً: "لا يستخدم" مقابل "يستخدم")
    final uNeg = _countNegations(uNorm);
    final mNeg = _countNegations(mNorm);
    final hasNegationConflict = (uNeg == 0) != (mNeg == 0);

    // وزن أعلى لتغطية نقاط الحل النموذجي مع مراعاة دقة ما كتبه الطالب
    var combined = (recall * 0.70) + (precision * 0.30);
    if (hasNegationConflict && combined >= 0.35) {
      combined = (combined * 0.45).clamp(0.0, 0.34);
    }
    final pct = (combined * 100).round().clamp(0, 100);

    if (hasNegationConflict && recall >= 0.40) {
      return (
        correct: false,
        score: 0,
        percent: pct,
        feedback:
            'انتبه للنفي أو الإثبات في الجملة (المعنى معكوس) — راجع الحل النموذجي:\n$model',
      );
    }

    if (recall >= 0.55 || combined >= 0.60) {
      return (
        correct: true,
        score: maxPoints,
        percent: pct,
        feedback:
            'إجابة صحيحة وموفّقة (نسبة التطابق ~$pct%)\nالحل النموذجي: $model',
      );
    }

    if (recall >= 0.35 || combined >= 0.40) {
      final partial = (maxPoints * combined).round().clamp(1, maxPoints);
      return (
        correct: true,
        score: partial,
        percent: pct,
        feedback:
            'إجابة قريبة (نسبة التطابق ~$pct%) — أكمل باقي النقاط من الحل النموذجي:\n$model',
      );
    }

    return (
      correct: false,
      score: 0,
      percent: pct,
      feedback:
          'إجابة غير مكتملة (نسبة التطابق ~$pct%) — الحل النموذجي:\n$model',
    );
  }

  static String student = '';
  static final _recent = <String, List<String>>{};
  static List<String> history(String code) => _recent.putIfAbsent(code, () {
        try {
          return (jsonDecode(PrefsStorage.getString('recent4_$code')) as List)
              .cast<String>()
              .toList();
        } catch (_) {
          return <String>[];
        }
      });
  static void remember(String code, String text) {
    if (code.isEmpty) return;
    final key = text.split('\n\nالإجابة المقترحة: ').first.trim();
    final items = history(code)..remove(key);
    items.insert(0, key);
    if (items.length > 100) items.removeLast();
    PrefsStorage.setString('recent4_$code', jsonEncode(items));
  }

  /// بناء اختبار أونلاين مخصّص حسب المادة والموضوع/المواضيع/الفصل كامل والوقت (5، 10، 15، 30 دقيقة) وعدد الأسئلة (10، 15، 30) والنمط (الأنماط الأربعة أو مختلط).
  static OnlineQuizModel buildCustomOnlineQuiz({
    required String subject,
    List<String> chapters = const [],
    bool fullChapter = true,
    required int durationMins,
    required int questionCount,
    required String mode, // 'mixed' | 'mcq' | 'tf' | 'fill' | 'written'
  }) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final clampedMins = [5, 10, 15, 30].contains(durationMins)
        ? durationMins
        : durationMins.clamp(5, 30);
    final targetCount = [10, 15, 20, 30].contains(questionCount)
        ? questionCount
        : questionCount.clamp(10, 30);
    final subjectItems = kMinisterialQuestions2027
        .where((item) => item.subject == subject)
        .toList();
    final isFullChapter = fullChapter || chapters.isEmpty;
    final selectedSet = chapters.toSet();
    final matched = isFullChapter
        ? List<MinisterialQaItem>.from(subjectItems)
        : subjectItems
            .where((item) => selectedSet.contains(item.chapter))
            .toList();
    final rng = Random();
    final recent = history(student).toSet();
    final groups = <String, List<MinisterialQaItem>>{};
    String group(MinisterialQaItem item) =>
        '${item.chapter}\u0000${item.topic}';
    String option(MinisterialQaItem i) =>
        i.answer.trim().replaceAll(RegExp(r'\s+'), ' ');
    String norm(String s) =>
        s.toLowerCase().replaceAll(RegExp(r'[\u064B-\u065Fـ،.؟!\s]'), '');
    final unique = <String, String>{};
    final ambiguous = <String>{};
    for (final row in subjectItems) {
      final stem = row.question.trim();
      final identity = group(row) + option(row);
      if (unique.putIfAbsent(stem, () => identity) != identity) {
        ambiguous.add(stem);
      }
    }
    final eligible = matched.where((i) {
      final a = option(i);
      return !ambiguous.contains(i.question.trim()) &&
          !i.needsEducationalReview &&
          i.question.trim().isNotEmpty &&
          i.question.length <= 180 &&
          a.isNotEmpty &&
          a.length <= 95 &&
          a.split(' ').length <= 16;
    }).toList()
      ..shuffle(rng);
    for (final item in eligible) {
      (groups[group(item)] ??= []).add(item);
    }
    final questions = <QuizQuestionModel>[];
    final used = <String>{};
    for (final item in [
      ...eligible.where((x) => !recent.contains(x.question.trim())),
      ...eligible.where((x) => recent.contains(x.question.trim()))
    ]) {
      if (questions.length >= targetCount) break;
      final stem = item.question.trim();
      if (used.contains(stem)) continue;
      final answer = option(item);
      final arabic = RegExp('[ء-ي]');
      final numbers = RegExp('[0-9٠-٩]');
      final seen = {norm(answer)};
      final alternatives = groups[group(item)]!
          .where((x) => x.question.trim() != stem)
          .map(option)
          .where((s) =>
              arabic.hasMatch(s) == arabic.hasMatch(answer) &&
              numbers.hasMatch(s) == numbers.hasMatch(answer) &&
              s.length * 3 >= answer.length &&
              answer.length * 3 >= s.length &&
              seen.add(norm(s)))
          .toList();
      final words = answer.split(' ').toSet();
      int distance(String s) =>
          (s.length - answer.length).abs() -
          s.split(' ').where(words.contains).length * 4;
      alternatives.sort((a, b) => distance(a).compareTo(distance(b)));
      var kind = mode;
      if (mode == 'mixed') {
        final choices = [
          'written',
          'fill',
          if (alternatives.isNotEmpty) 'tf',
          if (alternatives.length >= 3) 'mcq'
        ]..shuffle(rng);
        kind = choices.first;
      }
      var text = stem;
      var index = -1;
      var opts = <String>[];
      if (kind == 'mcq') {
        if (alternatives.length < 3) continue;
        opts = [answer, ...alternatives.take(3)]..shuffle(rng);
        index = opts.indexOf(answer);
      } else if (kind == 'tf') {
        if (alternatives.isEmpty) continue;
        index = rng.nextInt(2);
        final shown = index == 0 ? answer : alternatives.first;
        text = '$stem\n\nالإجابة المقترحة: $shown';
        opts = ['صح', 'خطأ'];
      }
      used.add(stem);
      questions.add(QuizQuestionModel(
          type: kind,
          text: text,
          options: opts,
          correctIndex: index,
          modelAnswer: item.answer,
          explanation: item.answer,
          points: 10));
    }

    final chapLabel = isFullChapter
        ? 'الفصل كامل'
        : (chapters.length == 1 ? chapters.first : '${chapters.length} مواضيع');
    return OnlineQuizModel(
      id: '${localQuizPrefix}custom_${nowMs}_$mode',
      title: 'اختبار $subject — $chapLabel ($clampedMins د)',
      subject: subject,
      start: nowMs - 60000,
      mins: clampedMins,
      ended: false,
      questions: questions,
    );
  }

  /// توليد تحديات أونلاين محلية من بنك الأسئلة لجميع المواد السبعة (15 سؤال عشوائي مختلط لكل موضوع)
  static List<OnlineQuizModel> localOnlineQuizzes({int sampleCount = 15}) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final quizzes = <OnlineQuizModel>[];
    for (var sIdx = 0; sIdx < allSevenSubjects.length; sIdx++) {
      final subj = allSevenSubjects[sIdx];
      final byChapter = <String, List<MinisterialQaItem>>{};
      for (final item in kMinisterialQuestions2027) {
        if (item.subject == subj) {
          byChapter.putIfAbsent(item.chapter, () => []).add(item);
        }
      }
      var idx = 0;
      for (final entry in byChapter.entries) {
        idx++;
        if (entry.value.isEmpty) continue;
        final built = buildCustomOnlineQuiz(
          subject: subj,
          chapters: [entry.key],
          fullChapter: false,
          durationMins: 10,
          questionCount: sampleCount.clamp(10, 20),
          mode: 'mixed',
        );
        if (built.questions.isEmpty) continue;
        quizzes.add(OnlineQuizModel(
          id: '${localQuizPrefix}s${sIdx}_ch$idx',
          title: 'تحدي $subj — ${entry.key}',
          subject: subj,
          start: nowMs - 60000,
          mins: 10,
          ended: false,
          questions: built.questions,
        ));
      }
    }
    return quizzes;
  }

  static ({int score, List<QuizReviewItem> review}) gradeLocalOnlineQuiz(
    OnlineQuizModel quiz,
    List<dynamic> answers,
  ) {
    var total = 0;
    final review = <QuizReviewItem>[];
    for (var i = 0; i < quiz.questions.length; i++) {
      final q = quiz.questions[i];
      final ans = i < answers.length ? answers[i] : null;
      var ok = false;
      if (q.type == 'mcq' || q.type == 'tf') {
        ok = ans is int && ans == q.correctIndex;
      } else {
        ok = _evaluateWrittenSimilarity(
                (ans ?? '').toString(), q.modelAnswer, q.points)
            .correct;
      }
      if (ok) total += q.points;
      review.add(QuizReviewItem(
        correctIndex: q.correctIndex,
        modelAnswer: q.modelAnswer,
        explanation: q.explanation,
        ok: ok,
      ));
    }
    return (score: total, review: review);
  }
}
