import '../core/l10n/app_strings.dart';
import 'package:flutter/material.dart';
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
import 'qa/booklet_qa_screen.dart';
import 'quiz/online_quizzes_screen.dart';
import 'subscription/subscription_lock_screen.dart';
import 'quiz/self_test_screen.dart';
import 'student/student_exams_screen.dart';

class _TabDef {
  final String key;
  final String label;
  final IconData icon;
  const _TabDef(this.key, this.label, this.icon);
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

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
      final user = context.read<AuthProvider>().user;
      final role = user?.role ?? 'student';
      final tabs = _tabsFor(role);
      setState(() => _tab = tabs.first.key);
      context.read<ChatProvider>().refreshBadges(role);
      context.read<DreamRadarProvider>().ensureLoaded(user?.code ?? 'guest');
      if (user != null && role == 'student' && !user.profileCompleted) {
        ProfileSetupSheet.show(context, mandatory: true);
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
        _TabDef('ex', 'الامتحانات', Icons.fact_check_rounded),
        _TabDef('qa', 'الملازم', Icons.menu_book_rounded),
        _TabDef('ai', 'المساعد', Icons.auto_awesome_rounded),
        _TabDef('qz', 'المسابقات', Icons.emoji_events_rounded),
        _TabDef('ac', AppStrings.myAccount, Icons.person_rounded),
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
        _TabDef('ax', AppStrings.exams, Icons.assignment_rounded),
        _TabDef('qa', 'الملازم', Icons.menu_book_rounded),
        _TabDef('ch', AppStrings.chat, Icons.chat_bubble_outline_rounded),
        _TabDef('ac', AppStrings.myAccount, Icons.person_outline_rounded),
      ];
    }
    return const [
      _TabDef('st', 'المستخدمون', Icons.people_outline_rounded),
      _TabDef('ax', AppStrings.exams, Icons.assignment_rounded),
      _TabDef('qa', 'الملازم', Icons.menu_book_rounded),
      _TabDef('ch', AppStrings.chat, Icons.chat_bubble_outline_rounded),
      _TabDef('ac', AppStrings.myAccount, Icons.person_outline_rounded),
    ];
  }

  String? _parentTabOf(String t, String role) {
    if (['st', 'gp', 'tm'].contains(t)) return 'st';
    if (['ax', 'gr', 'mr'].contains(t)) return 'ax';
    if (t == 'qz' && AppConstants.isManager(role)) return 'ax';
    return null;
  }

  String _titleFor(String t, String role) {
    return switch (t) {
      'st_try' => 'اختبر نفسك بالمادة',
      'ex' => 'الامتحانات',
      'qa' => 'الملازم س&ج',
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

  void _selectTab(String t) {
    final role = context.read<AuthProvider>().user?.role ?? 'student';
    setState(() => _tab = t);
    if (t != 'ch') {
      context.read<ChatProvider>().refreshBadges(role);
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

    final navIndex =
        tabs.indexWhere((x) => x.key == cur || (isMgr && x.key == parent));

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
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
        body: Column(
          children: [
            AppHeader(
              title: _titleFor(cur, role),
              onOpenChat: () => _selectTab('ch'),
            ),
            if (isMgr && parent != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      if (parent == 'st') ...[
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
                        if (isFull) ...[
                          const SizedBox(width: 6),
                          _subBtn('mr', AppStrings.monthlyRanking, cur == 'mr'),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            Expanded(child: ResponsiveContainer(child: _buildBody(cur))),
          ],
        ),
        bottomNavigationBar: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Container(
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: c.border),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.18),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: NavigationBar(
                height: 66,
                backgroundColor: Colors.transparent,
                indicatorColor: c.primarySoft,
                selectedIndex: navIndex < 0 ? 0 : navIndex,
                onDestinationSelected: (idx) => _selectTab(tabs[idx].key),
                destinations: tabs.map((t) {
                  final badge = t.key == 'ch' && totalUnread > 0;
                  final isLockedTab = role == 'student' &&
                      !user.isSubscriptionActive &&
                      t.key != 'ac';
                  return NavigationDestination(
                    icon: isLockedTab
                        ? Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Icon(t.icon),
                              Positioned(
                                top: -4,
                                left: -6,
                                child: Icon(Icons.lock_rounded,
                                    size: 13, color: c.error),
                              ),
                            ],
                          )
                        : (badge
                            ? Badge(
                                label: Text(
                                    totalUnread > 9 ? '9+' : '$totalUnread'),
                                child: Icon(t.icon),
                              )
                            : Icon(t.icon)),
                    label: t.label,
                  );
                }).toList(),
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
    if (user != null && user.role == 'student' && !user.isSubscriptionActive) {
      if (cur == 'ex' || cur == 'qa' || cur == 'qz' || cur == 'ai' || cur == 'st_try' || cur == 'ch') {
        return const SubscriptionLockScreen();
      }
    }
    return switch (cur) {
      'st_try' => const SelfTestScreen(),
      'ex' => const StudentExamsScreen(),
      'qa' => const BookletQaScreen(),
      'qz' => const OnlineQuizzesScreen(),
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
