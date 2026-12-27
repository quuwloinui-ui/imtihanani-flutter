import 'dart:ui' show ImageFilter;
import 'dart:async' show unawaited;

import 'study_pulse.dart';
import 'question_bank_gate.dart';
import 'ai/local_assistant_screen.dart';
import 'student/smart_coach.dart';
import 'subscription/renewal.dart';
import '../core/l10n/app_strings.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/constants/app_constants.dart';
import '../core/theme/theme_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/chat_provider.dart';
import '../providers/dream_radar_provider.dart';
import '../widgets/app_header.dart';
import '../widgets/skeleton_loader.dart';
import '../widgets/status_tag.dart';
import '../widgets/assistant_welcome_overlay.dart';
import 'account/account_screen.dart';
import 'account/profile_setup_sheet.dart';
import 'admin/admin_exams_screen.dart';
import 'admin/groups_screen.dart';
import 'admin/monthly_ranking_screen.dart';
import 'admin/students_screen.dart';
import 'admin/team_screen.dart';
import 'ai/ai_assistant_screen.dart';
import 'chat/chat_screen.dart';
import 'grading/grading_exams_screen.dart';
import 'ministerial/ministerial_screen.dart';
import 'ministerial/ministerial_simulator_screen.dart';
import 'mistakes/mistake_notebook_screen.dart';
import 'notes/spaced_review_screen.dart';
import 'notes/exam_night_review_screen.dart';
import 'notes/subject_notes_screen.dart';
import 'achievements/achievements_screen.dart';
import 'student/dream_radar_screen.dart';
import 'qa/booklet_qa_screen.dart';
import 'quiz/online_quizzes_screen.dart';
import 'schedule/study_schedule_screen.dart';
import 'study_room/study_room_screen.dart';
import 'subscription/subscription_lock_screen.dart';
import 'quiz/self_test_screen.dart';
import 'student/student_exams_screen.dart';
import 'student/student_home_hub.dart';

class _TabDef {
  final String key;
  final String label;
  final IconData icon;
  const _TabDef(this.key, this.label, this.icon);
}

class MainShell extends StatefulWidget {
  final String? renewalRef;
  const MainShell({super.key, this.renewalRef});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  String _tab = '';
  DateTime? _lastBackAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final user = context.read<AuthProvider>().user;
      final role = user?.role ?? 'student';
      final tabs = _tabsFor(role);
      setState(() => _tab = tabs.first.key);
      context.read<ChatProvider>().refreshBadges(role);
      context.read<DreamRadarProvider>().ensureLoaded(user?.code ?? 'guest');
      if (AppConstants.isAdmin(role) && widget.renewalRef != null) {
        openRenewal(context, widget.renewalRef!);
      } else if (user != null && role == 'student' && !user.profileCompleted) {
        ProfileSetupSheet.show(context, mandatory: true);
      } else if (mounted) {
        final c = context.read<ThemeProvider>().colors(context);
        AssistantWelcomeOverlay.show(context, c);
      }
    });
  }

  List<_TabDef> _tabsFor(String role) {
    if (role == 'guest') {
      return const [
        _TabDef('st_try', 'اختبر نفسك', Icons.science_outlined),
        _TabDef('ai', AppStrings.assistant, Icons.smart_toy_outlined),
        _TabDef('ac', AppStrings.myAccount, Icons.person_outline_rounded),
      ];
    }
    if (role == 'student') {
      return const [
        _TabDef('home', 'الرئيسية', Icons.home_outlined),
        _TabDef('ex', 'الامتحانات', Icons.assignment_outlined),
        _TabDef('min', 'الوزاريات', Icons.verified_outlined),
        _TabDef('sr', 'غرفة الدراسة', Icons.timer_outlined),
        _TabDef('ai', 'المساعد', Icons.auto_awesome_rounded),
        _TabDef('ac', AppStrings.myAccount, Icons.person_outline_rounded),
      ];
    }
    if (role == 'grader') {
      return const [
        _TabDef('gr', AppStrings.grading, Icons.edit_outlined),
        _TabDef('ai', AppStrings.assistant, Icons.smart_toy_outlined),
        _TabDef('ch', AppStrings.chat, Icons.chat_bubble_outline_rounded),
        _TabDef('ac', AppStrings.myAccount, Icons.person_outline_rounded),
      ];
    }
    if (role == 'assistant') {
      return const [
        _TabDef('gr', AppStrings.followUp, Icons.edit_outlined),
        _TabDef('st', AppStrings.students, Icons.people_outline_rounded),
        _TabDef('ch', AppStrings.chat, Icons.chat_bubble_outline_rounded),
        _TabDef('ac', AppStrings.myAccount, Icons.person_outline_rounded),
      ];
    }
    if (role == 'group_admin') {
      return const [
        _TabDef('st', AppStrings.students, Icons.people_outline_rounded),
        _TabDef('ax', AppStrings.exams, Icons.assignment_outlined),
        _TabDef('qa', 'البنك', Icons.menu_book_rounded),
        _TabDef('ch', AppStrings.chat, Icons.chat_bubble_outline_rounded),
        _TabDef('ac', AppStrings.myAccount, Icons.person_outline_rounded),
      ];
    }
    return const [
      _TabDef('st', 'المستخدمون', Icons.people_outline_rounded),
      _TabDef('ax', AppStrings.exams, Icons.assignment_outlined),
      _TabDef('qa', 'البنك', Icons.menu_book_rounded),
      _TabDef('ch', AppStrings.chat, Icons.chat_bubble_outline_rounded),
      _TabDef('ac', AppStrings.myAccount, Icons.person_outline_rounded),
    ];
  }

  String? _parentTabOf(String t, String role) {
    if (role == 'student' &&
        [
          'local',
          'coach',
          'qa',
          'qz',
          'sch',
          'notes',
          'mistakes',
          'min_sim',
          'sr_notes',
          'night_rev',
        ].contains(t)) {
      return 'home';
    }
    if (role == 'student' && ['dream', 'badges'].contains(t)) return 'ac';
    if (['st', 'gp', 'tm'].contains(t)) return 'st';
    if (['ax', 'gr', 'mr'].contains(t)) return 'ax';
    if ((t == 'qz' || t == 'min' || t == 'sr') &&
        AppConstants.isManager(role)) {
      return 'ax';
    }
    return null;
  }

  String _titleFor(String t, String role) {
    return switch (t) {
      'st_try' => 'اختبر نفسك بالمادة',
      'local' => 'المساعد المحلي',
      'coach' => 'العقل الذكي',
      'home' => 'الرئيسية',
      'ex' => 'الامتحانات',
      'min' => 'الوزاريات ومولد الأسئلة',
      'qa' => 'بنك الأسئلة والملازم',
      'notes' => 'دليل المواد',
      'mistakes' => 'دفتر الأخطاء الذكي',
      'min_sim' => 'محاكي الوزاري (من 100)',
      'sr_notes' => 'خطة الإنقاذ والتكرار المتباعد',
      'dream' => 'رادار المعدّل والكلية',
      'badges' => 'شارات الإنجازات',
      'night_rev' => 'مراجعة ليلة الامتحان',
      'sr' => 'غرفة الدراسة',
      'sch' => 'نظّم جدولي',
      'qz' => 'المسابقات الأونلاين',
      'ai' => 'المساعد الذكي',
      'gr' => role == 'grader' ? AppStrings.grading : AppStrings.followUp,
      'st' => AppStrings.students,
      'gp' => AppStrings.groups,
      'tm' => AppStrings.team,
      'ax' => AppStrings.exams,
      'mr' => AppStrings.monthlyRanking,
      'ch' => AppStrings.chat,
      'ac' => AppStrings.myAccount,
      _ => AppStrings.appName,
    };
  }

  final _studyKey = GlobalKey<StudyRoomState>();
  void _selectTab(String t) async {
    if (_tab == 'sr' && t != 'sr') {
      final room = _studyKey.currentState;
      if (room != null && !await room.requestExit()) return;
      if (!mounted) return;
    }
    final role = context.read<AuthProvider>().user?.role ?? 'student';
    setState(() => _tab = t);
    if (t != 'ch') {
      unawaited(context.read<ChatProvider>().refreshBadges(role));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final user = context.watch<AuthProvider>().user;
    if (user == null) return const SizedBox.shrink();

    final role = user.role;
    final tabs = _tabsFor(role);
    final cur = _tab.isEmpty ? tabs.first.key : _tab;
    final isMgr = AppConstants.isManager(role);
    final isFull = AppConstants.isFullAdmin(role);
    final parent = _parentTabOf(cur, role);
    final totalUnread = context.watch<ChatProvider>().totalUnread;

    final navIndex = tabs.indexWhere(
      (x) => x.key == cur || ((isMgr || role == 'student') && x.key == parent),
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (role == 'student' && cur != 'home') {
          _selectTab('home');
          return;
        }
        final now = DateTime.now();
        if (_lastBackAt == null ||
            now.difference(_lastBackAt!).inSeconds >= 2) {
          _lastBackAt = now;
          showAppToast(context, 'اضغط مرة أخرى للخروج');
        } else {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        extendBody:
            role == 'student' &&
            user.isSubscriptionActive &&
            const {'home', 'ex'}.contains(cur),
        body: Column(
          children: [
            AppHeader(
              title: _titleFor(cur, role),
              onOpenChat: () => _selectTab('ch'),
            ),
            if (parent != null && (isMgr || role == 'student'))
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      if (role == 'student' && parent == 'home') ...[
                        OutlinedButton.icon(
                          onPressed: () => _selectTab('home'),
                          icon: const Icon(Icons.arrow_back_rounded, size: 16),
                          label: const Text(
                            'الرجوع للرئيسية',
                            style: TextStyle(fontSize: 12.5),
                          ),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 34),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (cur == 'ex' || cur == 'qz') ...[
                          _subBtn('ex', 'امتحاناتي', cur == 'ex'),
                          const SizedBox(width: 6),
                          _subBtn('qz', 'المسابقات 🏆', cur == 'qz'),
                        ],
                      ] else if (parent == 'st') ...[
                        _subBtn('st', AppStrings.students, cur == 'st'),
                        const SizedBox(width: 6),
                        _subBtn('gp', AppStrings.groups, cur == 'gp'),
                        const SizedBox(width: 6),
                        _subBtn('tm', AppStrings.team, cur == 'tm'),
                      ] else if (parent == 'ax') ...[
                        _subBtn('ax', 'إدارة الامتحانات', cur == 'ax'),
                        const SizedBox(width: 6),
                        _subBtn('gr', AppStrings.followUp, cur == 'gr'),
                        const SizedBox(width: 6),
                        _subBtn('qz', 'أونلاين', cur == 'qz'),
                        const SizedBox(width: 6),
                        _subBtn('min', 'الوزاريات', cur == 'min'),
                        const SizedBox(width: 6),
                        _subBtn('sr', 'غرفة الدراسة', cur == 'sr'),
                        if (isFull) ...[
                          const SizedBox(width: 6),
                          _subBtn('mr', AppStrings.monthlyRanking, cur == 'mr'),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            Expanded(
              child: ResponsiveContainer(
                child: StudyPulse(
                  code: role == 'student' && user.isSubscriptionActive
                      ? user.code
                      : '',
                  page: cur,
                  child: _buildBody(cur),
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          child: Align(
            heightFactor: 1,
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: c.shadows,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(30),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                    child: Material(
                      color: c.surface.withValues(alpha: c.oled ? 0.84 : .87),
                      child: Padding(
                        padding: const EdgeInsets.all(5),
                        child: Row(
                          children: List.generate(tabs.length, (idx) {
                            final t = tabs[idx];
                            final selected =
                                (navIndex < 0 ? 0 : navIndex) == idx;
                            final badge = t.key == 'ch' && totalUnread > 0;
                            final isLockedTab =
                                role == 'student' &&
                                !user.isSubscriptionActive &&
                                t.key != 'ac';
                            final tint = selected ? c.primary : c.muted;
                            final icon = Icon(t.icon, color: tint, size: 23);
                            return Expanded(
                              child: Semantics(
                                selected: selected,
                                button: true,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(26),
                                  onTap: () => _selectTab(t.key),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 210),
                                    curve: Curves.easeOutCubic,
                                    height: 56,
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? c.primarySoft
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(26),
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        if (isLockedTab)
                                          Stack(
                                            clipBehavior: Clip.none,
                                            children: [
                                              icon,
                                              Positioned(
                                                top: -3,
                                                left: -6,
                                                child: Icon(
                                                  Icons.lock_rounded,
                                                  size: 12,
                                                  color: c.error,
                                                ),
                                              ),
                                            ],
                                          )
                                        else if (badge)
                                          Badge(
                                            label: Text(
                                              totalUnread > 9
                                                  ? '9+'
                                                  : '$totalUnread',
                                            ),
                                            child: icon,
                                          )
                                        else
                                          icon,
                                        const SizedBox(height: 2),
                                        Flexible(
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 2,
                                            ),
                                            child: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: Text(
                                                t.label,
                                                maxLines: 1,
                                                style: TextStyle(
                                                  color: tint,
                                                  fontSize: 11,
                                                  fontWeight: selected
                                                      ? FontWeight.w800
                                                      : FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _subBtn(String key, String label, bool active) {
    return active
        ? ElevatedButton(
            onPressed: () => _selectTab(key),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            child: Text(label, style: const TextStyle(fontSize: 12.5)),
          )
        : OutlinedButton(
            onPressed: () => _selectTab(key),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            child: Text(label, style: const TextStyle(fontSize: 12.5)),
          );
  }

  Widget _buildBody(String cur) {
    final user = context.read<AuthProvider>().user;
    if (user != null &&
        user.role == 'student' &&
        !user.isSubscriptionActive &&
        cur != 'ac') {
      return const SubscriptionLockScreen();
    }
    return switch (cur) {
      'local' => const LocalAssistantScreen(),
      'coach' => const SmartCoach(),
      'home' => StudentHomeHub(onOpenTab: _selectTab),
      'st_try' => const QuestionBankGate(SelfTestScreen()),
      'ex' => const StudentExamsScreen(),
      'min' => const QuestionBankGate(MinisterialScreen()),
      'qa' => const QuestionBankGate(BookletQaScreen()),
      'notes' => const SubjectNotesScreen(),
      'mistakes' => const MistakeNotebookScreen(),
      'min_sim' => const QuestionBankGate(MinisterialSimulatorScreen()),
      'sr_notes' => const SpacedReviewScreen(),
      'dream' => const DreamRadarScreen(),
      'badges' => const AchievementsScreen(),
      'night_rev' => const QuestionBankGate(ExamNightReviewScreen()),
      'sr' => StudyRoomScreen(key: _studyKey),
      'sch' => const StudyScheduleScreen(),
      'qz' => const QuestionBankGate(OnlineQuizzesScreen()),
      'ai' => const AiAssistantScreen(),
      'gr' => const GradingExamsScreen(),
      'st' => const StudentsScreen(),
      'gp' => const GroupsScreen(),
      'tm' => const TeamScreen(),
      'ax' => const AdminExamsScreen(),
      'mr' => const MonthlyRankingScreen(),
      'ch' => const ChatScreen(),
      'ac' => const AccountScreen(),
      _ => const StudentExamsScreen(),
    };
  }
}
