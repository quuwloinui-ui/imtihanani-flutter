import 'dart:async';

import '../../core/utils/formatters.dart';
import '../../providers/student_exams_provider.dart';
import '../../models/exam_model.dart';
import 'student_exam_detail_screen.dart';
import 'smart_coach.dart';
import 'daily_review.dart';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/storage/study_streak_service.dart';
import '../../providers/auth_provider.dart';
import '../vault/vault_screen.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_provider.dart';

class StudentHomeHub extends StatefulWidget {
  const StudentHomeHub({super.key, required this.onOpenTab});

  final void Function(String tabKey) onOpenTab;

  @override
  State<StudentHomeHub> createState() => _HomeHubState();
}

class _HomeHubState extends State<StudentHomeHub> with WidgetsBindingObserver {
  Timer? _timeChange;
  void _refresh() {
    if (!mounted) return;
    final auth = context.read<AuthProvider>();
    unawaited(context.read<StudentExamsProvider>().ensureRecent(auth));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      setState(() {});
      _refresh();
    }
  }

  @override
  void dispose() {
    _timeChange?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _schedule(int now, ExamModel? active, ExamModel? upcoming) {
    _timeChange?.cancel();
    final times = [
      if (active != null)
        (active.start + active.mins * 60000 - now) % 60000 + 1,
      if (upcoming != null) upcoming.start - now + 1,
    ];
    if (times.isEmpty) return;
    times.sort();
    _timeChange = Timer(Duration(milliseconds: times.first), () {
      if (mounted) setState(() {});
    });
  }

  void onOpenTab(String key) => widget.onOpenTab(key);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final auth = context.read<AuthProvider>();
    final exams = context.watch<StudentExamsProvider>();
    final now = auth.nowMs();
    final activeExam = exams.error == null
        ? exams.exams
              .where(
                (e) =>
                    e.statusAt(now) == ExamStatus.open &&
                    exams.mine[e.id]?.done != true &&
                    exams.mine[e.id]?.graded != true,
              )
              .firstOrNull
        : null;
    final upcoming = exams.error == null
        ? exams.exams.where((e) => e.statusAt(now) == ExamStatus.up).firstOrNull
        : null;
    _schedule(now, activeExam, upcoming);
    final plan = StudyPlan(
      exams.error == null ? exams.exams : [],
      exams.mine,
      0,
    );
    final weak = plan.subjects.firstOrNull;
    final groupReview = DailyReview.focus(weak?.name);
    final heading =
        activeExam?.title ??
        (groupReview.isNotEmpty
            ? 'راجع أخطاءك في ${groupReview.first.subject}'
            : weak != null
            ? 'تدرّب على ${weak.name}'
            : 'تدرّب على أسئلة الوزاري');
    final detail = activeExam != null
        ? 'امتحان مفتوح الآن • المتبقي ${((activeExam.start + activeExam.mins * 60000 - now) / 60000).ceil()} دقيقة'
        : groupReview.isNotEmpty
        ? DailyReview.summary(groupReview)
        : weak != null
        ? (plan.review[weak.name] ??
              'متوسطك في هذه المادة ${weak.mean.toStringAsFixed(1)}% • راجع أسئلة السنوات السابقة')
        : 'اختر المادة والفصل وراجع أسئلة السنوات السابقة';
    Future<void> start() async {
      if (activeExam != null) {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => StudentExamDetailScreen(exam: activeExam),
          ),
        );
        if (mounted) await exams.load(auth);
      } else if (groupReview.isNotEmpty) {
        await DailyReview.open(context, groupReview);
        if (mounted) setState(() {});
      } else if (weak != null) {
        await DailyReview.practice(context, weak.name);
      } else {
        onOpenTab('min');
      }
    }

    final days = StudyStreakService.last7Days();
    final maxAct = days.fold<int>(
      1,
      (mx, d) => (d.minutes + d.questions * 2) > mx
          ? (d.minutes + d.questions * 2)
          : mx,
    );

    final minutes = days.last.minutes;

    final active = days.where((d) => d.minutes > 0 || d.questions > 0).length;
    final ai = _HubItem(
      keyName: 'ai',
      title: 'المساعد الذكي',
      subtitle: 'اسأل مدرّسك الصوتي',
      icon: Icons.auto_awesome_outlined,
      accent: c.accent,
    );
    final local = _HubItem(
      keyName: 'local',
      title: 'المساعد المحلي',
      subtitle: 'ابحث عن الأسئلة التي في منهجك',
      icon: Icons.manage_search,
      accent: c.files,
    );
    final cards = [
      _HubItem(
        keyName: 'min',
        title: 'الوزاريات',
        subtitle: '2015–2026 + مولد الأوراق',
        icon: Icons.verified_outlined,
        accent: c.primary,
      ),
      _HubItem(
        keyName: 'sr',
        title: 'غرفة الدراسة',
        subtitle: 'بومودورو فردي · 1v1 · أصدقاء',
        icon: Icons.timer_outlined,
        accent: c.ok,
      ),
      _HubItem(
        keyName: 'sch',
        title: 'نظّم جدولي',
        subtitle: 'خطة أسبوعية ومتابعة الإنجاز',
        icon: Icons.calendar_month_outlined,
        accent: c.warn,
      ),
      _HubItem(
        keyName: 'notes',
        title: 'دليل المواد',
        subtitle: 'تعاريف · تعاليل · ملاحظات · مسائل',
        icon: Icons.sticky_note_2_outlined,
        accent: c.files,
      ),
      _HubItem(
        keyName: 'qa',
        title: 'بنك الأسئلة',
        subtitle: 'سؤال وجواب وتحدي',
        icon: Icons.menu_book_outlined,
        accent: c.accent,
      ),
      _HubItem(
        keyName: 'qz',
        title: 'المسابقات',
        subtitle: 'نقاط وتحدي أونلاين',
        icon: Icons.emoji_events_outlined,
        accent: c.warn,
      ),
      _HubItem(
        keyName: 'mistakes',
        title: 'دفتر الأخطاء',
        subtitle: 'راجع أخطاءك وتدرّب عليها',
        icon: Icons.auto_fix_high_rounded,
        accent: c.danger,
      ),
      _HubItem(
        keyName: 'min_sim',
        title: 'محاكي الوزاري',
        subtitle: 'نظام الترك · درجة من 100',
        icon: Icons.assignment_turned_in_outlined,
        accent: c.primary,
      ),
      _HubItem(
        keyName: 'sr_notes',
        title: 'التكرار المتباعد',
        subtitle: 'خطة إنقاذ الملاحظات',
        icon: Icons.psychology_outlined,
        accent: c.accent,
      ),
      _HubItem(
        keyName: 'night_rev',
        title: 'مراجعة ليلة الامتحان',
        subtitle: 'بطاقات سريعة 15 / 30 د',
        icon: Icons.nights_stay_outlined,
        accent: c.files,
      ),
      _HubItem(
        keyName: 'ex',
        title: 'الامتحانات',
        subtitle: 'امتحاناتك ودرجاتك',
        icon: Icons.fact_check_outlined,
        accent: c.primary,
      ),
    ];

    Widget group(List<Widget> entries) => Container(
      decoration: c.panel(),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: Column(
          children: [
            for (final (i, entry) in entries.indexed) ...[
              if (i != 0) const Divider(indent: 68, endIndent: 16),
              entry,
            ],
          ],
        ),
      ),
    );
    Widget link(
      String key,
      String title,
      String subtitle,
      IconData icon,
      Color tint,
    ) => ListTile(
      leading: c.tileIcon(icon, tint),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: Icon(Icons.arrow_forward_ios_rounded, size: 14, color: c.faint),
      onTap: () => onOpenTab(key),
    );
    Widget section(String text) => Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 10),
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    );
    return ListView(
      key: PageStorageKey(('home', auth.user?.code)),
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 108),
      children: [
        Container(
          decoration: c
              .panel(featured: true)
              .copyWith(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: c.oled
                      ? const [
                          Color(0xff103655),
                          Color(0xff171e2e),
                          Color(0xff27274b),
                        ]
                      : const [
                          Color(0xffd2eaff),
                          Color(0xfff6faff),
                          Color(0xffdfe2ff),
                        ],
                ),
              ),
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: c.surface.withValues(alpha: .82),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.circle, color: c.primary, size: 7),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'الخطوة التالية اليوم',
                                style: TextStyle(
                                  color: c.primary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Icon(Icons.schedule_rounded, color: c.muted, size: 16),
                  const SizedBox(width: 5),
                  Text(
                    '$minutes دقيقة',
                    style: TextStyle(
                      color: c.muted,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                heading,
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w900,
                  color: c.text,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                detail,
                style: TextStyle(
                  color: c.muted,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'نشاط الأسبوع',
                                style: TextStyle(
                                  color: c.muted,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            Text(
                              '$active / 7',
                              textDirection: TextDirection.ltr,
                              style: TextStyle(
                                color: c.text,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 9),
                        LinearProgressIndicator(
                          value: active / 7,
                          backgroundColor: c.primarySoft,
                          minHeight: 7,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  FilledButton.icon(
                    onPressed: start,
                    iconAlignment: IconAlignment.end,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 19),
                      minimumSize: const Size(0, 51),
                    ),
                    icon: const Icon(Icons.arrow_forward_rounded, size: 20),
                    label: const Text(
                      'ابدأ الآن',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (upcoming != null) ...[
          group([
            link(
              'ex',
              'القادم • ${upcoming.title}',
              Formatters.formatDateTime(upcoming.start),
              Icons.calendar_month_outlined,
              c.primary,
            ),
          ]),
          const SizedBox(height: 12),
        ],
        if (auth.user?.role == 'student') ...[
          VaultEntry(account: auth.user!.code, now: auth.nowMs),
          const SizedBox(height: 16),
        ],
        _StudyStreakCard(colors: c, days: days),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: Text(
                'الوصول السريع',
                style: TextStyle(
                  color: c.text,
                  fontWeight: FontWeight.w900,
                  fontSize: 19,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: () => onOpenTab('coach'),
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.arrow_forward_ios_rounded, size: 15),
              label: const Text('العقل الذكي'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final pair in [
          [ai, cards[2]],
          [cards[3], local],
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, item) in pair.indexed) ...[
                    if (i != 0) const SizedBox(width: 12),
                    Expanded(
                      child: _HubTile(
                        item: item,
                        colors: c,
                        onTap: () => onOpenTab(item.keyName),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        section('المواد والتدريب'),
        group([
          for (final item in [cards[10], cards[0], cards[1]])
            link(
              item.keyName,
              item.title,
              item.subtitle,
              item.icon,
              item.accent,
            ),
        ]),
        const SizedBox(height: 14),
        group([
          for (final item in cards.sublist(4, 6))
            link(
              item.keyName,
              item.title,
              item.subtitle,
              item.icon,
              item.accent,
            ),
        ]),
        section('المراجعة'),
        group([
          for (final item in cards.sublist(6, 10))
            link(
              item.keyName,
              item.title,
              item.subtitle,
              item.icon,
              item.accent,
            ),
        ]),
        section('نشاط آخر سبعة أيام'),
        Container(
          decoration: c.panel(),
          padding: const EdgeInsets.all(18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: days.map((d) {
              final score = d.minutes + d.questions * 2;
              final h = score == 0 ? 6.0 : (10.0 + (score / maxAct) * 28.0);
              return Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      height: h,
                      width: 14,
                      decoration: BoxDecoration(
                        color: score > 0
                            ? c.primary
                            : c.border.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      d.label,
                      style: TextStyle(fontSize: 10.5, color: c.muted),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

class _HubItem {
  final String keyName;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;

  const _HubItem({
    required this.keyName,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
  });
}

class _HubTile extends StatelessWidget {
  const _HubTile({
    required this.item,
    required this.colors,
    required this.onTap,
  });

  final _HubItem item;
  final AppThemeColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: colors.panel(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            colors.tileIcon(item.icon, item.accent),
            const SizedBox(height: 18),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: colors.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  item.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: colors.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StudyStreakCard extends StatelessWidget {
  const _StudyStreakCard({required this.colors, required this.days});
  final List<DailyStudyStat> days;
  final AppThemeColors colors;

  @override
  Widget build(BuildContext context) {
    final streak = StudyStreakService.currentStreakDays();
    final todayMins = days.last.minutes;
    final todayQs = days.last.questions;
    const dailyGoalMinutes = 180;
    final questions = days.fold<int>(0, (n, d) => n + d.questions);
    final progress = [
      (todayMins / dailyGoalMinutes).clamp(0.0, 1.0),
      questions == 0 ? 0.0 : todayQs / questions,
      (streak / 7).clamp(0.0, 1.0),
    ];
    final tones = [colors.primary, colors.ok, colors.warn];
    final names = ['دقائق اليوم', 'أسئلة اليوم', 'أيام الالتزام'];
    final values = [
      '\u2066$todayMins / $dailyGoalMinutes\u2069 د',
      '$todayQs',
      '$streak يوم',
    ];
    return Container(
      decoration: colors.panel(),
      padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 18),
      child: Row(
        children: [
          Flexible(
            flex: 4,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 132),
              child: AspectRatio(
                aspectRatio: 1,
                child: Semantics(
                  label: 'دقائق اليوم من هدف 180 دقيقة، وحصة اليوم من أسئلة آخر سبعة أيام، وسلسلة الالتزام من سبعة أيام',
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      for (int i = 0; i < 3; i++)
                        FractionallySizedBox(
                          widthFactor: 1 - i * .245,
                          heightFactor: 1 - i * .245,
                          child: SizedBox.expand(
                            child: CircularProgressIndicator(
                              value: progress[i],
                              strokeCap: StrokeCap.round,
                              strokeWidth: 9,
                              padding: const EdgeInsets.all(5),
                              color: tones[i],
                              backgroundColor: tones[i].withValues(
                                alpha: colors.oled ? .18 : .12,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            flex: 7,
            child: Column(
              children: [
                for (int i = 0; i < 3; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Icon(Icons.circle, color: tones[i], size: 10),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            names[i],
                            style: TextStyle(
                              fontSize: 14,
                              color: colors.muted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              values[i],
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: colors.text,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
