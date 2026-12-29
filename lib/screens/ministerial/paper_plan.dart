import 'dart:math';

import '../../core/data/ministerial_questions_2027.dart';

enum BranchPattern {
  mixed('متنوّع'),
  two('فرعان'),
  three('ثلاثة فروع');

  const BranchPattern(this.label);
  final String label;

  int requiredItems(int questions) => questions * (this == three ? 3 : 2);

  // The first two questions of the standard six-question form have A/B/C.
  List<int> sizes(int questions, int available) {
    final minCount = requiredItems(questions);
    if (available < minCount) return const [];
    final extra = switch (this) {
      two => 0,
      three => questions,
      mixed => min(available - minCount, (questions / 3).ceil()),
    };
    return List.generate(questions, (i) => i < extra ? 3 : 2);
  }
}

class PaperPart {
  final String letter;
  final int points;
  final List<MinisterialQaItem> prompts;
  const PaperPart(this.letter, this.points, this.prompts);
}

typedef PaperSection = List<PaperPart>;

// Strip the source paper's question number, never the numeric data of a problem.
final _oldNumber = RegExp(
  r'^\s*(?:س(?:ؤال)?\s*[0-9٠-٩]+(?:\s*[:/،.ـ)-])?|سؤال\s*:|س\s*(?:كتاب|مثال|مسائل)?\s*[:/])\s*',
);
final _spacing = RegExp(r'\s+');
final _decorations = RegExp(r'[\u064B-\u065F\u0670ـ؟?.,،:؛!\s]+');
final _needsFigure = RegExp(
  r'(?:حسب|كما في|من|في|لاحظ|الموضح في)\s+الشكل\s*(?:الآتي|التالي|المجاور|أدناه|ادناه|المقابل|أعلاه)|انظر (?:إلى )?الرسم|(?:السؤال|المثال|التمرين|المسألة|الشكل|الرسم|المخطط) (?:أعلاه|اعلاه|السابق|المجاور|أدناه|التالي)|تابع للسؤال',
);
// Keep a scientific value and its exponent in reading order inside Arabic.
final _value = RegExp(
  // Include the parentheses so compound fractions and units stay together.
  r'\((?:[0-9A-Za-zα-ωΑ-Ωµ²³⁰-⁹⁺⁻=×÷°√%+*/^−.,_ \-]|\([^()ء-ي\n]{1,32}\)){1,64}\)'
  r'|[0-9]+(?:\.[0-9]+)?°'
  r'|(?:(?:[0-9]+(?:\.[0-9]+)?)[×xX*])?10(?:\^[+\-−]?\d+|[⁺⁻]?[⁰¹²³⁴⁵⁶⁷⁸⁹]+)(?:\s?[A-Za-zΩμµ]+)?'
  r'|[0-9]+(?:\.[0-9]+)?\s?(?:[A-Za-zΩμµ]+)(?:/[A-Za-z]+)?[²³]?'
  r'|[A-Za-zα-ωΑ-Ω][A-Za-zα-ωΑ-Ω₀-₉_]*\s*=\s*[+\-−]?\d+(?:\.\d+)?(?:×10[⁺⁻⁰-⁹]+)?[A-Za-zΩμµ]*(?:\s+[\w]+\([^()ء-ي\n]{1,32}\))?',
);
String scientificText(String text) => !RegExp('[ء-ي]').hasMatch(text)
    ? text
    : text.replaceAllMapped(_value, (m) => '\u2066${m[0]}\u2069');

final _choices = RegExp(r'\n\s*a\s+.+\n\s*b\s+');
final _choiceLabel = RegExp(r'\n\s*([a-d])\s+');
final _sourceIndex = RegExp(r'^[0-9]{1,2}\s+(?=[ء-ي])', multiLine: true);
final _oldPrefix = RegExp(r'^(?:(?:كتاب|واجب|مثال)\s*:\s*|[a-d] +(?=[ء-ي]))');
final _subNumber = RegExp(r' ([1-5a-d])[)-] ');
final _numbered = RegExp(r' 1[)-] .+ 2[)-] | a\) .+ b\) ');

String paperText(String question) {
  var text = question.replaceFirst(_oldNumber, '').trim();
  if (_choices.hasMatch(text) && RegExp('[ء-ي]').hasMatch(text)) {
    // These source rows carry both a legacy question index and bare a/b/c/d.
    text = text.replaceFirst(_sourceIndex, '');
    return text.replaceAllMapped(
      _choiceLabel,
      (m) => '\n\u2066${m[1]})\u2069 ',
    );
  }
  text = text.replaceFirst(_oldPrefix, '').replaceAll(_spacing, ' ');
  if (_numbered.hasMatch(text)) {
    return text.replaceAllMapped(_subNumber, (m) => '\n\u2066${m[1]})\u2069 ');
  }
  return text;
}

// Some chapter exercises and Arabic grammar extracts are indexed with a
// bare number. Do not strip leading quantities in general science problems.
final _exercise = RegExp(r'^[أا]سئلة الفصل ');
final _index = RegExp(r'^[0-9٠-٩]{1,3}\s+(?=[ء-ي])');

extension PaperQuestionText on MinisterialQaItem {
  String get printedPrompt {
    final indexed = subject == 'اللغة العربية' || _exercise.hasMatch(topic);
    return paperText(indexed ? question.replaceFirst(_index, '') : question);
  }
}

// Pair simple prompts only. An existing list already has its own numbering.
bool _simple(MinisterialQaItem item) =>
    item.question.length <= 100 && !item.printedPrompt.contains('\n');

class PaperBank {
  PaperBank(
    Iterable<MinisterialQaItem> source,
    String subject,
    Set<String> chapters,
    Set<String> topics,
  ) {
    final seen = <String>{};
    for (final q in source) {
      if (q.subject != subject ||
          q.needsEducationalReview ||
          (chapters.isNotEmpty && !chapters.contains(q.chapter)) ||
          (topics.isNotEmpty && !topics.contains(q.topic))) {
        continue;
      }
      final text = q.printedPrompt;
      if (text.length < 6 ||
          text.length > 800 ||
          text.contains('للاطلاع') ||
          _needsFigure.hasMatch(text)) {
        continue;
      }
      final key = text.replaceAll(_decorations, '');
      if (key.isNotEmpty && seen.add(key)) {
        _pool.add(q);
      }
    }
  }
  final _pool = <MinisterialQaItem>[];
  int get size => _pool.length;

  List<PaperSection> generate({
    required int questions,
    required int marks,
    required BranchPattern pattern,
    Random? random,
  }) {
    final counts = pattern.sizes(questions, size);
    if (counts.isEmpty) return const [];
    final rng = random ?? Random();
    // Give each selected chapter a turn before drawing twice from one chapter.
    final groups = <String, List<MinisterialQaItem>>{};
    for (final item in _pool) {
      (groups[item.chapter] ??= []).add(item);
    }
    for (final group in groups.values) {
      group.shuffle(rng);
    }
    final chapters = groups.keys.toList()..shuffle(rng);
    int next = 0;
    MinisterialQaItem draw(bool extended) {
      final group = groups[chapters[next]]!;
      final index = group.indexWhere((q) {
        final n = q.question.length;
        return extended ? n >= 115 && n <= 260 : n <= 110;
      });
      final item = group.removeAt(index < 0 ? group.length - 1 : index);
      if (group.isEmpty) {
        chapters.removeAt(next);
      } else {
        next++;
      }
      if (next == chapters.length) next = 0;
      return item;
    }

    final result = <PaperSection>[];
    int spare = size - counts.fold(0, (a, b) => a + b);
    for (final (i, n) in counts.indexed) {
      final first = (marks / 2).round();
      final second = n == 2
          ? marks - first
          : (marks * (i.isEven ? .2 : .25)).round();
      final split = [first, second, marks - first - second];
      final parts = <PaperPart>[];
      for (int j = 0; j < n; j++) {
        final q = draw(j == 0);
        final prompts = [q];
        // Number short items under B. Never invent material, repeat a prompt,
        // or use up the last item reserved for a required branch.
        if (j == 1 && spare > 0 && _simple(q)) {
          final group = groups[q.chapter]!;
          final extra = group.indexWhere(
            (item) => item.topic == q.topic && _simple(item),
          );
          if (extra >= 0) {
            prompts.add(group.removeAt(extra));
            spare--;
            if (group.isEmpty) {
              final index = chapters.indexOf(q.chapter);
              chapters.removeAt(index);
              if (index < next) next--;
              if (next == chapters.length) next = 0;
            }
          }
        }
        parts.add(PaperPart('ABC'[j], split[j], prompts));
      }
      result.add(parts);
    }
    return result;
  }
}
