import 'daily_review.dart';
import 'student_exam_detail_screen.dart';
import '../ai/ai_assistant_screen.dart';
import '../../core/theme/app_theme.dart';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../models/exam_model.dart';
import '../../models/submission_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/dream_radar_provider.dart';
import '../../providers/student_exams_provider.dart';
import 'dream_radar_screen.dart';

class SubjectProgress {
  SubjectProgress(this.name, this.scores);
  final String name;
  final List<double> scores;
  double get mean => scores.reduce((a, b) => a + b) / scores.length;
  double? get trend =>
      scores.length < 2 ? null : scores.last - scores[scores.length - 2];
}

class StudyPlan {
  StudyPlan(
    List<ExamModel> exams,
    Map<String, SubmissionModel> mine,
    this.target,
  ) {
    final results = <String, List<double>>{};
    for (final e
        in exams.toList()..sort((a, b) => a.start.compareTo(b.start))) {
      final s = mine[e.id];
      if (s == null || !s.graded || e.maxScore <= 0) continue;
      final name = DreamRadarProvider.matchSubject(e.title);
      if (name == null) {
        unknown++;
        continue;
      }
      // The most recent marked paper supersedes older weak questions.
      review.remove(name);
      papers.remove(name);
      double lost = 0;
      for (final (i, q) in e.qs.indexed) {
        final score = i < s.scores.length ? s.scores[i] : null;
        if (score == null || q.max - score <= lost) continue;
        lost = q.max - score;
        papers[name] = e;
        review[name] =
            'في «${e.title}» راجع السؤال ${q.n}. فقدت فيه ${lost.toStringAsFixed(1)} درجة.';
      }
      results
          .putIfAbsent(name, () => [])
          .add((s.total * 100 / e.maxScore).clamp(0.0, 100.0));
    }
    for (final entry in results.entries) {
      subjects.add(SubjectProgress(entry.key, entry.value));
    }
    subjects.sort((a, b) => a.mean.compareTo(b.mean));
  }
  final double target;
  final papers = <String, ExamModel>{};
  final review = <String, String>{};
  final subjects = <SubjectProgress>[];
  int unknown = 0;
  List<String> get missing => AppConstants.iraqi6thSubjects
      .where((s) => !subjects.any((e) => e.name == s))
      .toList();
  double get sum => subjects.fold(0.0, (total, e) => total + e.mean);
  double? get average => subjects.isEmpty ? null : sum / subjects.length;
  double? get needed => missing.isEmpty
      ? null
      : ((target * AppConstants.iraqi6thSubjects.length - sum) / missing.length)
            .clamp(0.0, double.infinity);
  String get guidance {
    if (subjects.isEmpty) {
      return 'ابدأ بامتحان مصحّح حتى نحدد أولويات المراجعة.';
    }
    final required = needed;
    if (required == null) {
      final deficit = target * subjects.length - sum;
      return deficit <= 0
          ? 'معدّل المواد المرصودة بلغ هدفك. حافظ عليه باختبار أسبوعي.'
          : 'لبلوغ الهدف تحتاج رفع مجموع متوسطات المواد بمقدار ${deficit.toStringAsFixed(1)} درجة. ابدأ بمادة ${subjects.first.name}.';
    }
    if (required > 100) {
      return 'حتى مع ١٠٠ في المواد المتبقية، تحتاج رفع مجموع متوسطات المواد المرصودة بمقدار ${((required - 100) * missing.length).toStringAsFixed(1)} درجة.';
    }
    return 'إذا بقيت نتائجك الحالية ثابتة، تحتاج متوسط ${required.toStringAsFixed(1)} في المواد المتبقية.';
  }
}

class SmartCoach extends StatefulWidget {
  const SmartCoach({super.key});
  @override
  State<SmartCoach> createState() => _SmartCoachState();
}

class _SmartCoachState extends State<SmartCoach> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) load(reuse: true);
    });
  }

  Future<void> load({bool reuse = false}) async {
    final auth = context.read<AuthProvider>();
    final radar = context.read<DreamRadarProvider>();
    final data = context.read<StudentExamsProvider>();
    await radar.ensureLoaded(auth.user?.code ?? 'guest');
    if (!mounted) return;
    await (reuse ? data.ensureRecent(auth) : data.load(auth));
    if (mounted && data.error == null) {
      radar.syncFromExams(data.exams, data.mine);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<StudentExamsProvider>();
    final radar = context.watch<DreamRadarProvider>();
    if (data.loading) return const Center(child: CircularProgressIndicator());
    if (data.error != null) {
      return Center(
        child: FilledButton(
          onPressed: load,
          child: const Text('إعادة تحميل النتائج'),
        ),
      );
    }
    final colors = AppTheme.colorsFor(Theme.of(context).brightness, null);
    final plan = StudyPlan(data.exams, data.mine, radar.targetAverage);
    return RefreshIndicator(
      onRefresh: load,
      child: AiAssistantScreen(
        coachBuilder: (quickActions) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              decoration: colors
                  .panel(featured: true)
                  .copyWith(
                    gradient: LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: colors.oled
                          ? const [
                              Color(0xff133653),
                              Color(0xff26253f),
                              Color(0xff39253a),
                            ]
                          : const [
                              Color(0xffcde7ff),
                              Color(0xfff0e9ff),
                              Color(0xffffe6ef),
                            ],
                    ),
                  ),
              margin: const EdgeInsets.symmetric(vertical: 14),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          vertical: 7,
                          horizontal: 14,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surface.withValues(alpha: .83),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.auto_awesome_outlined,
                              color: colors.accent,
                              size: 18,
                            ),
                            const SizedBox(width: 7),
                            Text(
                              'تحليل ذكي لأدائك',
                              style: TextStyle(
                                color: colors.accent,
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      plan.guidance,
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(height: 1.55, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'هدفك ${plan.target.toStringAsFixed(1)} من 100',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: colors.text,
                      ),
                    ),
                    if (plan.average != null)
                      Text(
                        'متوسط المواد المصحّحة ${plan.average!.toStringAsFixed(1)} • ${plan.subjects.length} من 7',
                        style: TextStyle(color: colors.muted, fontSize: 13),
                      ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const DreamRadarScreen(),
                        ),
                      ),
                      child: const Text('تعديل الهدف في رادار المعدّل'),
                    ),
                  ],
                ),
              ),
            ),
            DailyReviewLink(
              weak: plan.subjects.firstOrNull?.name,
              onReturn: () => setState(() {}),
            ),
            quickActions,
            const SizedBox(height: 10),
            ExpansionTile(
              title: const Text('تفاصيل الأداء وأولويات المراجعة'),
              childrenPadding: const EdgeInsets.all(10),
              expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'تقدير دراسي مبني على متوسط نسب الامتحانات المصحّحة لكل مادة بأوزان متساوية. لا تدخل الدرجات اليدوية أو المواد الغائبة في المتوسط.',
                ),
                if (plan.missing.isNotEmpty)
                  Text('بانتظار نتائج • ${plan.missing.join('، ')}'),
                if (plan.unknown > 0)
                  Text(
                    'تعذّر تحديد مادة ${plan.unknown} من الامتحانات المصحّحة.',
                  ),
                if (plan.subjects.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    'أولويات المراجعة',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  for (final s in plan.subjects)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${s.name} • ${s.mean.toStringAsFixed(1)}% • ${s.scores.length} امتحان',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: LinearProgressIndicator(
                                borderRadius: BorderRadius.circular(99),
                                minHeight: 7,
                                value: s.mean / 100,
                              ),
                            ),
                            if (plan.review[s.name] != null)
                              Text(plan.review[s.name]!),
                            if (plan.papers[s.name] case final exam?)
                              TextButton.icon(
                                icon: const Icon(Icons.fact_check_outlined),
                                label: const Text('راجع ورقتك المصحّحة'),
                                onPressed: () async {
                                  await Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          StudentExamDetailScreen(exam: exam),
                                    ),
                                  );
                                  if (mounted) await load();
                                },
                              ),
                            if (s.trend != null)
                              Text(
                                'تغيّر آخر امتحان عن السابق ${s.trend! > 0 ? "+" : ""}${s.trend!.toStringAsFixed(1)} نقطة',
                              ),
                            Text(
                              s.mean < plan.target
                                  ? 'الفارق عن هدفك ${(plan.target - s.mean).toStringAsFixed(1)} نقطة. أعد حلّ أكثر سؤال خسرت عليه درجات ثم اختبر نفسك بخمسة أسئلة مشابهة.'
                                  : (s.trend ?? 0) < 0
                                  ? 'راجع أخطاء آخر اختبار قبل الانتقال للموضوع التالي.'
                                  : 'ثبّت مستواك بمراجعة أسبوعية قصيرة.',
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
