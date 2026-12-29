import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoSlidingSegmentedControl;

import 'dart:async' show unawaited;

import '../../core/l10n/app_strings.dart';
import '../../core/navigation/app_nav.dart';
import '../../providers/student_exams_provider.dart';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/theme_provider.dart';
import '../../core/utils/formatters.dart';
import '../../models/exam_model.dart';
import '../../models/submission_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/skeleton_loader.dart';
import '../../widgets/status_tag.dart';
import '../../providers/dream_radar_provider.dart';

import 'student_exam_detail_screen.dart';

class StudentExamsScreen extends StatefulWidget {
  const StudentExamsScreen({super.key});

  @override
  State<StudentExamsScreen> createState() => _StudentExamsScreenState();
}

class _StudentExamsScreenState extends State<StudentExamsScreen> {
  int _filter = 0;
  late final StudentExamsProvider _vm;

  bool get _loading => _vm.loading;
  String? get _error => _vm.error;
  List<ExamModel> get _exams => _vm.exams;
  Map<String, SubmissionModel> get _mine => _vm.mine;

  @override
  void initState() {
    super.initState();
    _vm = context.read<StudentExamsProvider>();
    _vm.addListener(_onVmChanged);
    _load(reuse: true);
  }

  void _onVmChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _load({bool reuse = false}) async {
    final auth = context.read<AuthProvider>();
    final radar = context.read<DreamRadarProvider>();
    await radar.ensureLoaded(auth.user?.code ?? 'guest');
    if (!mounted) return;
    await (reuse ? _vm.ensureRecent(auth) : _vm.load(auth));
    if (mounted) {
      radar.syncFromExams(_vm.exams, _vm.mine);
    }
  }

  @override
  void dispose() {
    _vm.removeListener(_onVmChanged);

    super.dispose();
  }

  void _openExam(ExamModel exam) async {
    await AppNav.push(context, StudentExamDetailScreen(exam: exam));
    if (!mounted) return;
    unawaited(_load());
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final auth = context.watch<AuthProvider>();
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
                  Text(
                    'تعذّر التحميل: $_error',
                    style: TextStyle(color: c.error),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: _load,
                    child: const Text('إعادة المحاولة'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final submittedCount = _mine.values.where((s) => s.n > 0).length;
    final pendingCount = _mine.values.where((s) => s.n > 0 && !s.graded).length;
    final gradedExams =
        _exams.where((e) => _mine[e.id]?.graded == true).toList()
          ..sort((a, b) => b.start.compareTo(a.start));
    final latestGraded = gradedExams.isNotEmpty ? gradedExams.first : null;

    final visible = switch (_filter) {
      1 => _exams.where((e) => e.statusAt(nowMs) == ExamStatus.up).toList(),
      2 => gradedExams,
      _ => _exams,
    };
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        key: PageStorageKey(('exams', auth.user?.code, _filter)),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 108),
        children: [
          // 3 بطاقات إحصائية
          Container(
            decoration: c.panel(),
            child: Row(
              children: [
                _StatTile(
                  icon: Icons.check_circle_outline,
                  count: submittedCount,
                  label: 'مُسلّم',
                ),
                SizedBox(
                  height: 40,
                  child: VerticalDivider(
                    width: 1,
                    thickness: .5,
                    color: c.line,
                  ),
                ),
                _StatTile(
                  icon: Icons.hourglass_empty_rounded,
                  count: pendingCount,
                  label: 'قيد التصحيح',
                ),
                SizedBox(
                  height: 40,
                  child: VerticalDivider(
                    width: 1,
                    thickness: .5,
                    color: c.line,
                  ),
                ),
                _StatTile(
                  icon: Icons.calendar_today_outlined,
                  count: _exams.length,
                  label: AppStrings.myExams,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (latestGraded != null && _filter != 1)
            Container(
              margin: const EdgeInsets.only(top: 4, bottom: 6),
              decoration: c.panel(featured: true),
              clipBehavior: Clip.antiAlias,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => _openExam(latestGraded),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      children: [
                        SizedBox.square(
                          dimension: 78,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Positioned.fill(
                                child: CircularProgressIndicator(
                                  padding: const EdgeInsets.all(4),
                                  strokeCap: StrokeCap.round,
                                  strokeWidth: 7,
                                  color: c.ok,
                                  backgroundColor: c.ok.withValues(alpha: .15),
                                  value: latestGraded.maxScore > 0
                                      ? (_mine[latestGraded.id]!.total /
                                                latestGraded.maxScore)
                                            .clamp(0.0, 1.0)
                                      : 0.0,
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(13),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    Formatters.formatNum(
                                      _mine[latestGraded.id]!.total,
                                    ),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 23,
                                      color: c.text,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'آخر امتحان مصحّح',
                                style: TextStyle(
                                  color: c.oled
                                      ? c.ok
                                      : const Color(0xff168040),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                latestGraded.title,
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 5),
                              Text(
                                'الدرجة من ${Formatters.formatNum(latestGraded.maxScore)}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              const SizedBox(height: 7),
                              Text(
                                'شاهد ورقتك مصحّحة',
                                style: TextStyle(
                                  color: c.primary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 12),
          CupertinoSlidingSegmentedControl<int>(
            groupValue: _filter,
            thumbColor: c.surface,
            backgroundColor: c.line,
            onValueChanged: (v) {
              if (v != null) {
                setState(() => _filter = v);
              }
            },
            children: {
              for (final (index, label) in const [
                'الكل',
                'القادمة',
                'المصحّحة',
              ].indexed)
                index: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: _filter == index ? c.text : c.muted,
                    ),
                  ),
                ),
            },
          ),
          Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 12),
            child: Text(
              'الجدول والنتائج',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          // قائمة الامتحانات
          if (visible.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Text(
                    _filter == 1
                        ? 'لا توجد امتحانات قادمة'
                        : _filter == 2
                        ? 'لا توجد امتحانات مصحّحة'
                        : 'لا توجد امتحانات بعد',
                    style: TextStyle(color: c.muted),
                  ),
                ),
              ),
            )
          else
            ...visible.map((e) {
              final sub = _mine[e.id];
              final st = e.statusAt(nowMs);
              final dayBg = st == ExamStatus.open
                  ? c.okBg
                  : (st == ExamStatus.up ? c.primarySoft : c.field);
              final dayFg = st == ExamStatus.open
                  ? c.ok
                  : (st == ExamStatus.up ? c.primary : c.text);

              return Material(
                color: c.surface,
                clipBehavior: Clip.antiAlias,
                borderRadius: BorderRadius.vertical(
                  top: e == visible.first
                      ? const Radius.circular(24)
                      : Radius.zero,
                  bottom: e == visible.last
                      ? const Radius.circular(24)
                      : Radius.zero,
                ),
                child: Column(
                  children: [
                    if (e != visible.first)
                      const Divider(indent: 80, endIndent: 16),
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        start: 12,
                        top: 6,
                        bottom: 6,
                      ),
                      child: InkWell(
                        onTap: () => _openExam(e),
                        child: IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(
                                width: 54,
                                decoration: BoxDecoration(
                                  color: dayBg,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                  horizontal: 4,
                                ),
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
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        e.title,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                          color: c.text,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '${Formatters.formatWeekdayTime(e.start)} · ${e.mins} دقيقة${sub != null && sub.n > 0 ? " · ${sub.n} صفحة" : ""}',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: c.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  end: 12,
                                ),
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
                    ),
                  ],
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

  const _StatTile({
    required this.icon,
    required this.count,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    return Expanded(
      child: Container(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          child: Column(
            children: [
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: icon == Icons.check_circle_outline
                      ? c.ok
                      : icon == Icons.calendar_today_outlined
                      ? c.primary
                      : c.text,
                ),
              ),
              Text(label, style: TextStyle(fontSize: 12, color: c.muted)),
            ],
          ),
        ),
      ),
    );
  }
}
