import '../../core/l10n/app_strings.dart';
import '../../core/navigation/app_nav.dart';
import '../../providers/student_exams_provider.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/theme_provider.dart';
import '../../core/utils/formatters.dart';
import '../../models/exam_model.dart';
import '../../models/submission_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/skeleton_loader.dart';
import '../../widgets/status_tag.dart';
import 'student_exam_detail_screen.dart';

class StudentExamsScreen extends StatefulWidget {
  const StudentExamsScreen({super.key});

  @override
  State<StudentExamsScreen> createState() => _StudentExamsScreenState();
}

class _StudentExamsScreenState extends State<StudentExamsScreen> {
  final StudentExamsProvider _vm = StudentExamsProvider();

  bool get _loading => _vm.loading;
  String? get _error => _vm.error;
  List<ExamModel> get _exams => _vm.exams;
  Map<String, SubmissionModel> get _mine => _vm.mine;

  @override
  void initState() {
    super.initState();
    _vm.addListener(_onVmChanged);
    _load();
  }

  void _onVmChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _load() => _vm.load(context.read<AuthProvider>());

  @override
  void dispose() {
    _vm.removeListener(_onVmChanged);
    _vm.dispose();
    super.dispose();
  }

  void _openExam(ExamModel exam) async {
    await AppNav.push(context, StudentExamDetailScreen(exam: exam));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final auth = context.watch<AuthProvider>();
    final user = auth.user!;
    final bot = auth.botUsername;
    final nowMs = auth.nowMs();

    if (_loading) {
      return const SkeletonList(count: 4);
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('تعذّر التحميل: $_error',
                      style: TextStyle(color: c.error)),
                  const SizedBox(height: 12),
                  ElevatedButton(
                      onPressed: _load, child: const Text('إعادة المحاولة')),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final submittedCount = _mine.values.where((s) => s.n > 0).length;
    final pendingCount = _mine.values.where((s) => s.n > 0 && !s.graded).length;
    final gradedExams = _exams
        .where((e) => _mine[e.id]?.graded == true)
        .toList()
      ..sort((a, b) => b.start.compareTo(a.start));
    final latestGraded = gradedExams.isNotEmpty ? gradedExams.first : null;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          // 3 بطاقات إحصائية
          Row(
            children: [
              _StatTile(
                  icon: Icons.check_circle_outline,
                  count: submittedCount,
                  label: 'مُسلّم'),
              const SizedBox(width: 10),
              _StatTile(
                  icon: Icons.hourglass_empty_rounded,
                  count: pendingCount,
                  label: 'قيد التصحيح'),
              const SizedBox(width: 10),
              _StatTile(
                  icon: Icons.calendar_today_outlined,
                  count: _exams.length,
                  label: AppStrings.myExams),
            ],
          ),
          const SizedBox(height: 12),

          // بطاقة أحدث نتيجة مصححة
          if (latestGraded != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('صدرت درجتك',
                        style: TextStyle(
                            color: c.ok,
                            fontWeight: FontWeight.w600,
                            fontSize: 13)),
                    const SizedBox(height: 4),
                    Text(latestGraded.title,
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: c.text)),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: c.okBg,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          alignment: Alignment.center,
                          child: Text('✓',
                              style: TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w700,
                                  color: c.ok)),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('درجتك جاهزة',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: c.text)),
                              Text('اضغط لترى ورقتك مصحّحة وأين خسرت الدرجات',
                                  style:
                                      TextStyle(color: c.muted, fontSize: 13)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton(
                      onPressed: () => _openExam(latestGraded),
                      style: ElevatedButton.styleFrom(
                          minimumSize: const Size(double.infinity, 48)),
                      child: const Text('شاهد ورقتك مصحّحة'),
                    ),
                  ],
                ),
              ),
            ),

          // ربط تليكرام الاختياري
          if (!user.tg)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('اربط حسابك بتليكرام (اختياري)',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, color: c.text)),
                    const SizedBox(height: 4),
                    Text(
                      'لتصلك التذكيرات والدرجة. اضغط الزر ثم Start في البوت وسيرتبط حسابك تلقائياً:',
                      style: TextStyle(color: c.muted, fontSize: 13),
                    ),
                    const SizedBox(height: 10),
                    if (bot.isNotEmpty) ...[
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ElevatedButton(
                            onPressed: () => launchUrl(
                              Uri.parse('https://t.me/$bot?start=${user.code}'),
                              mode: LaunchMode.externalApplication,
                            ),
                            child: const Text('فتح في تطبيق تليكرام'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                    ],
                    Text(
                      'أو أرسل له كودك يدوياً: ${user.code.toUpperCase()}',
                      style: TextStyle(color: c.muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ),

          // قائمة الامتحانات
          if (_exams.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Text('لا توجد امتحانات بعد',
                      style: TextStyle(color: c.muted)),
                ),
              ),
            )
          else
            ..._exams.map((e) {
              final sub = _mine[e.id];
              final st = e.statusAt(nowMs);
              final dayBg = st == ExamStatus.open
                  ? c.okBg
                  : (st == ExamStatus.up ? c.warnBg : c.bg);
              final dayFg = st == ExamStatus.open
                  ? c.ok
                  : (st == ExamStatus.up ? c.warn : c.muted);

              return Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => _openExam(e),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          width: 64,
                          color: dayBg,
                          padding: const EdgeInsets.symmetric(
                              vertical: 10, horizontal: 4),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                Formatters.formatDay(e.start),
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  color: dayFg,
                                ),
                              ),
                              Text(
                                Formatters.formatMonthShort(e.start),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: dayFg,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  e.title,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 15,
                                    color: c.text,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${Formatters.formatWeekdayTime(e.start)} · ${e.mins} دقيقة${sub != null && sub.n > 0 ? " · ${sub.n} صفحة" : ""}',
                                  style:
                                      TextStyle(fontSize: 12.5, color: c.muted),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 12),
                          child: Center(
                            child: sub != null && sub.graded
                                ? StatusTag(
                                    '${Formatters.formatNum(sub.total)}/${Formatters.formatNum(e.maxScore)}',
                                    tone: TagTone.green,
                                  )
                                : examStatusTag(st),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final IconData icon;
  final int count;
  final String label;

  const _StatTile(
      {required this.icon, required this.count, required this.label});

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    return Expanded(
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          child: Column(
            children: [
              Icon(icon, color: c.primary, size: 22),
              const SizedBox(height: 4),
              Text(
                '$count',
                style: TextStyle(
                    fontSize: 22, fontWeight: FontWeight.w700, color: c.text),
              ),
              Text(label, style: TextStyle(fontSize: 12, color: c.muted)),
            ],
          ),
        ),
      ),
    );
  }
}
