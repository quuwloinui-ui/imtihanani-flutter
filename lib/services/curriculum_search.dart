import '../core/data/ministerial_questions_2027.dart';
import 'local_kb_service.dart';

class CurriculumSearch {
  static final _punctuation = RegExp('[؟،؛ـ]');
  static String normalize(String text) => LocalKbService.normalizeAr(text
      .replaceAll(_punctuation, ' ')
      .replaceAll('گ', 'ق')
      .replaceAll('چ', 'ج'));
  static final _hello = RegExp(
      r'^(?:السلام عليكم(?: ورحمه الله(?: وبركاته)?)?|عليكم السلام|سلام عليكم|سلام|هلا(?:و| بيك| والله| وغلا| حبيبي)?|مرحبا|مرحبتين|اهلين|اهلا(?: وسهلا)?|صباح (?:الخير|النور)|مساء (?:الخير|النور)|هاي|hello|hi)(?: |$)');
  static String? smallTalk(String text) {
    final q = normalize(text);
    final hello = _hello.firstMatch(q);
    final rest = q.substring(hello?.end ?? 0).trim();
    final lead = q.contains('سلام') ? 'وعليكم السلام ورحمة الله' : 'هلا بيك';
    if (RegExp(
            r'^(?:شلونك|شلونكم|شلونج|اشلونك|اشلونكم|شلونج انتي|شخبارك|شكو ماكو|شلون الحال|كيف حالك|شلون صحتك)(?: استاذ| حبيبي)?$')
        .hasMatch(rest)) {
      return '$lead! بخير، تسلم. إنت شلونك؟ شنو تحب نراجع اليوم؟';
    }
    if (hello != null && {'', 'استاذ', 'حبيبي', 'يا استاذ'}.contains(rest)) {
      return '$lead! شنو تحب نراجع من منهج السادس؟';
    }
    if (RegExp(
            r'^(?:شكرا|ممنون|تسلم|عاشت ايدك|الله يخليك|بارك الله فيك)(?: هوايه| الك| استاذ)?$')
        .hasMatch(rest)) {
      return 'تدلّل، بالتوفيق بدراستك!';
    }
    if (RegExp(r'^(?:منو انت|من انت|شسمك|شنو اسمك|شنو تكدر تسوي|شلون استخدمك)$')
        .hasMatch(rest)) {
      return 'آني مساعدك المحلي. اكتب اسم موضوع أو سؤال مثل «شنو قانون أوم؟» وأدوّر لك بالمنهج بدون إنترنت.';
    }
    if (RegExp(
            r'^(?:شلون ادرس|شلون اقرا|شلون احفظ|منين ابدي|ما اعرف شلون ادرس)$')
        .hasMatch(rest)) {
      return 'ابدأ بموضوع واحد. اقراه ربع ساعة، سدّ الكتاب وجرّب تجاوب سؤالين، وبعدها راجع أخطاءك. شنو اسم الموضوع؟';
    }
    return null;
  }

  static String clean(String q) => normalize(q)
      .replaceAll('شنو هو', 'شنو')
      .replaceAll('شنو هي', 'شنو')
      .replaceFirst(_hello, '')
      .replaceAll(
          RegExp(
              r'(?:^| )(?:شنو|شنهي|شني|شلون|شكد|ليش|شنوهو|اريد|اكدر|تكدر|تشرحلي|اشرحلي|عرفلي|وضحلي|احجيلي|انطيني|يعني|هو|هي|عن|ممكن|سؤال|اسئله|استاذ|زين)(?= |$)',
              unicode: true),
          ' ')
      .trim();
  static Future<List<MinisterialQaItem>> find(
      String raw, List<MinisterialQaItem> bank) async {
    final q = clean(raw);
    final terms = LocalKbService.extractKeywords(q)
        .map((t) => t.replaceFirst(RegExp('^ال'), ''))
        .where((t) => t.length >= 2)
        .toSet();
    if (terms.isEmpty) return [];
    final matches = <({int score, int index})>[];
    for (var i = 0; i < bank.length; i++) {
      if (i % 250 == 249) await Future<void>.delayed(Duration.zero);
      final item = bank[i];
      if (item.needsEducationalReview) continue;
      final title = normalize(item.question);
      final tags = normalize('${item.chapter} ${item.topic} ${item.subject}');
      int score = 0, hits = 0;
      for (final term in terms) {
        if (title.contains(term)) {
          score += 5;
          hits++;
        } else if (tags.contains(term)) {
          score += 2;
          hits++;
        }
      }
      if (hits < (terms.length * 0.65).ceil()) continue;
      if (title.contains(q)) score += 20;
      matches.add((score: score, index: i));
    }
    matches.sort((a, b) => b.score.compareTo(a.score) != 0
        ? b.score.compareTo(a.score)
        : a.index.compareTo(b.index));
    return matches.take(8).map((m) => bank[m.index]).toList();
  }
}
