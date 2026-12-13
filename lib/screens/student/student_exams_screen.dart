import '../../core/utils/telegram_launcher.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/navigation/app_nav.dart';
import '../../providers/student_exams_provider.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/theme_provider.dart';
import '../../core/utils/formatters.dart';
import '../../models/exam_model.dart';
import '../../models/submission_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/skeleton_loader.dart';
import '../../widgets/status_tag.dart';
import '../../providers/dream_radar_provider.dart';
import 'dream_radar_screen.dart';
import 'student_exam_detail_screen.dart';
import 'widgets/dream_radar_summary_card.dart';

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

  Future<void> _load() async {
    final auth = context.read<AuthProvider>();
    final radar = context.read<DreamRadarProvider>();
    await radar.ensureLoaded(auth.user?.code ?? 'guest');
    await _vm.load(auth);
    if (mounted) {
      radar.syncFromExams(_vm.exams, _vm.mine);
    }
  }

  @override
  void dispose() {
    _vm.removeListener(_onVmChanged);
    _vm.dispose();
    super.dispose();
  }

  void _openExam(ExamModel exam) async {
    await AppNav.push(context, StudentExamDetailScreen(exam: exam));
    if (!mounted) return;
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

          // بطاقة رادار حلمك (مُحاكي القبول المركزي)
          DreamRadarSummaryCard(
            onOpen: () => AppNav.push(context, const DreamRadarScreen()),
          ),
          const SizedBox(height: 6),

          // بطاقة أحدث نتيجة مصححة — تصميم الزمرد الملكي الفاخر
          if (latestGraded != null)
            Container(
              margin: const EdgeInsets.symmetric(vertical: 6),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: c.heroGradient,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: c.gold.withValues(alpha: 0.45)),
                boxShadow: [
                  BoxShadow(
                    color: c.primary.withValues(alpha: 0.22),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: const Text(
                      '✦ صدرت درجتك بامتياز',
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 11.5),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    latestGraded.title,
                    style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Colors.white),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'اضغط لترى ورقتك مصحّحة وتعرف مواضع الدرجات',
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.88),
                        fontSize: 12.5),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton(
                    onPressed: () => _openExam(latestGraded),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white.withValues(alpha: 0.18),
                      foregroundColor: Colors.white,
                      minimumSize: const Size(double.infinity, 46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: Colors.white.withValues(alpha: 0.28)),
                      ),
                    ),
                    child: const Text('شاهد ورقتك مصحّحة ←'),
                  ),
                ],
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
                            onPressed: () => openTelegramDirect(
                              context,
                              username: bot,
                              startParam: user.code,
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
