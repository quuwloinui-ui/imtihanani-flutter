import 'dart:math';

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

  static bool isCalculationQuestion(String subject, String question, String answer) {
    if (subject == 'الرياضيات') return true;
    if (subject == 'الفيزياء' || subject == 'الكيمياء') {
      final combined = '$question $answer';
      return RegExp(r'(=|\d+[\./×\*]\d+|احسب|جد\s+قيمة|ما\s+مقدار|كم\s+يبلغ|أثبت|برهن|حل\s+المعادلة)')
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

  static String _normalizeMathAndText(String s) {
    const arDigits = '٠١٢٣٤٥٦٧٨٩';
    const enDigits = '0123456789';
    var out = s.trim().toLowerCase();
    for (var i = 0; i < 10; i++) {
      out = out.replaceAll(arDigits[i], enDigits[i]);
    }
    out = out
        .replaceAll('×', '*')
        .replaceAll('÷', '/')
        .replaceAll('−', '-')
        .replaceAll(RegExp(r'\s+'), ' ');
    return out;
  }

  static List<BankQuestionModel> allBankQuestions() {
    final out = <BankQuestionModel>[];
    for (var i = 0; i < kMinisterialQuestions2027.length; i++) {
      final item = kMinisterialQuestions2027[i];
      out.add(BankQuestionModel(
        id: '$localQuestionPrefix$i',
        subject: item.subject,
        chapter: item.chapter,
        type: 'written',
        text: item.question,
        modelAnswer: item.answer,
        points: 10,
      ));
    }
    return out;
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
    final ok = _isWrittenMatch(userAns, model);
    return {
      'correct': ok,
      'score': ok ? q.points : 0,
      'feedback': model.isNotEmpty ? model : 'تمت المطابقة مع الحل النموذجي',
      'correctIndex': q.correctIndex,
    };
  }

  static bool _isWrittenMatch(String userAns, String model) {
    if (userAns.isEmpty || model.isEmpty) return false;
    final uNorm = _normalizeMathAndText(userAns);
    final mNorm = _normalizeMathAndText(model);
    final finalResNorm = _normalizeMathAndText(extractFinalResult(model));

    // مطابقة مباشرة أو مطابقة مع الناتج النهائي للمسألة الرياضية (حتى لو رقم قصير)
    final uCompact = uNorm.replaceAll(' ', '');
    final finalCompact = finalResNorm.replaceAll(' ', '');
    if (finalCompact.isNotEmpty &&
        (uCompact == finalCompact ||
            (uCompact.isNotEmpty && finalCompact.endsWith('=$uCompact')) ||
            (finalCompact.contains(uCompact) && uCompact.isNotEmpty))) {
      return true;
    }

    if (mNorm.contains(uNorm) && uNorm.isNotEmpty) return true;

    final tokens = uNorm
        .split(RegExp(r'[\s،؛,.()\[\]]+'))
        .where((t) => t.length >= 2)
        .toList();
    if (tokens.isEmpty) return false;
    var hits = 0;
    for (final t in tokens) {
      if (mNorm.contains(t)) hits++;
    }
    return hits * 2 >= tokens.length;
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
    final targetCount = [10, 15, 30].contains(questionCount)
        ? questionCount
        : questionCount.clamp(10, 30);
    final subjectItems = kMinisterialQuestions2027
        .where((item) => item.subject == subject)
        .toList();
    final isFullChapter = fullChapter || chapters.isEmpty;
    final selectedSet = chapters.toSet();
    final matched = isFullChapter
        ? List<MinisterialQaItem>.from(subjectItems)
        : subjectItems.where((item) => selectedSet.contains(item.chapter)).toList();
    matched.shuffle(Random(nowMs % 100000));
    final filtered = matched.take(targetCount).toList();

    final pool = subjectItems.isNotEmpty ? subjectItems : kMinisterialQuestions2027;
    final rng = Random(nowMs % 100000);
    const modesCycle = ['mcq', 'tf', 'fill', 'written'];

    String shortOptionText(MinisterialQaItem it) {
      final isCalc = isCalculationQuestion(it.subject, it.question, it.answer);
      final raw = isCalc ? extractFinalResult(it.answer) : it.answer.trim();
      final oneLine = raw.replaceAll('\n', ' ').trim();
      return oneLine.length <= 95 ? oneLine : '${oneLine.substring(0, 92)}…';
    }

    final questions = <QuizQuestionModel>[];
    for (var i = 0; i < filtered.length; i++) {
      final item = filtered[i];
      final qMode = mode == 'mixed' ? modesCycle[i % 4] : mode;

      if (qMode == 'mcq') {
        final correctOpt = shortOptionText(item);
        final distractors = <String>[];
        for (var j = 1; j <= pool.length && distractors.length < 3; j++) {
          final cand = pool[(i + j * 7) % pool.length];
          final txt = shortOptionText(cand);
          if (txt.isNotEmpty && txt != correctOpt && !distractors.contains(txt)) {
            distractors.add(txt);
          }
        }
        while (distractors.length < 3) {
          distractors.add('إجابة بديلة ${distractors.length + 1}');
        }
        final opts = [correctOpt, ...distractors];
        final correctIdx = rng.nextInt(opts.length);
        if (correctIdx != 0) {
          final tmp = opts[0];
          opts[0] = opts[correctIdx];
          opts[correctIdx] = tmp;
        }
        questions.add(QuizQuestionModel(
          type: 'mcq',
          text: item.question,
          options: opts,
          correctIndex: correctIdx,
          modelAnswer: item.answer,
          points: 10,
          explanation: item.answer,
        ));
      } else if (qMode == 'tf') {
        final makeTrue = i % 2 == 0 || pool.length < 2;
        final shownAns = makeTrue
            ? shortOptionText(item)
            : shortOptionText(pool[(i + 5) % pool.length]);
        final actuallyTrue = shownAns == shortOptionText(item);
        questions.add(QuizQuestionModel(
          type: 'tf',
          text: '${item.question}\n\nالإجابة المقترحة: $shownAns',
          options: const ['صح', 'خطأ'],
          correctIndex: actuallyTrue ? 0 : 1,
          modelAnswer: item.answer,
          points: 10,
          explanation: item.answer,
        ));
      } else if (qMode == 'fill') {
        questions.add(QuizQuestionModel(
          type: 'fill',
          text: item.question,
          correctIndex: -1,
          modelAnswer: item.answer,
          points: 10,
          explanation: item.answer,
        ));
      } else {
        questions.add(QuizQuestionModel(
          type: 'written',
          text: item.question,
          correctIndex: -1,
          modelAnswer: item.answer,
          points: 10,
          explanation: item.answer,
        ));
      }
    }

    final chapLabel = isFullChapter
        ? 'الفصل كامل'
        : (chapters.length == 1 ? chapters.first : '${chapters.length} مواضيع');
    return OnlineQuizModel(
      id: '${localQuizPrefix}custom_${nowMs}_${mode}',
      title: 'اختبار $subject — $chapLabel ($clampedMins د)',
      subject: subject,
      start: nowMs - 60000,
      mins: clampedMins,
      ended: false,
      questions: questions,
    );
  }

  /// توليد تحديات أونلاين محلية من بنك الأسئلة لجميع المواد السبعة (كاملة حسب الفصل، بمدة 30 دقيقة)
  static List<OnlineQuizModel> localOnlineQuizzes() {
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
        final qs = entry.value.map((item) {
          return QuizQuestionModel(
            type: 'written',
            text: item.question,
            correctIndex: -1,
            modelAnswer: item.answer,
            points: 10,
            explanation: item.answer,
          );
        }).toList();
        if (qs.isEmpty) continue;
        quizzes.add(OnlineQuizModel(
          id: '${localQuizPrefix}s${sIdx}_ch$idx',
          title: 'تحدي $subj — ${entry.key} (${qs.length} سؤال)',
          subject: subj,
          start: nowMs - 60000,
          mins: 30,
          ended: false,
          questions: qs,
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
        ok = _isWrittenMatch((ans ?? '').toString(), q.modelAnswer);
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
