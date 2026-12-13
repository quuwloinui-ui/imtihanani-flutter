import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../online_quizzes_controller.dart';
import '../../../models/quiz_model.dart';
import 'online_quizzes_tabs.dart';
import '../../../widgets/skeleton_loader.dart';

class OnlineQuizzesView extends StatelessWidget {
  const OnlineQuizzesView({
    super.key,
    required this.controller,
    required this.colors,
    required this.isManager,
    required this.myCode,
    required this.myProvince,
    required this.nowMs,
    required this.friendCodeController,
    required this.onRefresh,
    required this.onSelectTab,
    required this.onStartRandom,
    required this.onAddFriend,
    required this.onChallengeFriend,
    required this.onRespondChallenge,
    required this.onCreateQuiz,
    this.onDeleteQuiz,
    required this.onPlayQuiz,
    required this.onShowLeaderboard,
    required this.onSelfTest,
    required this.onRetryMonthly,
  });
  final OnlineQuizzesController controller;
  final AppThemeColors colors;
  final bool isManager;
  final String myCode;
  final String myProvince;
  final int nowMs;
  final TextEditingController friendCodeController;
  final Future<void> Function() onRefresh;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onStartRandom;
  final VoidCallback onAddFriend;
  final void Function(String code, String name) onChallengeFriend;
  final void Function(ChallengeModel challenge, bool accept) onRespondChallenge;
  final VoidCallback onCreateQuiz;
  final Future<void> Function(OnlineQuizModel quiz)? onDeleteQuiz;
  final Future<void> Function(OnlineQuizModel quiz) onPlayQuiz;
  final void Function(OnlineQuizModel quiz) onShowLeaderboard;
  final VoidCallback onSelfTest;
  final Future<void> Function() onRetryMonthly;

  @override
  Widget build(BuildContext context) {
    final openCount =
        controller.quizzes.where((q) => q.statusAt(nowMs) == 'open').length;
    final myRank = controller.monthlyLeaderboard?['myRank'];
    final myScore = controller.monthlyLeaderboard?['myScore'];

    final tabs = <(String, IconData)>[
      ('بحث عشوائي', Icons.radar_rounded),
      ('المبارزات (${controller.friends.length})', Icons.sports_kabaddi_rounded),
      ('البطولات', Icons.emoji_events_rounded),
      ('أفضل 50', Icons.leaderboard_rounded),
    ];

    return Column(
      children: [
        Container(
          margin: const EdgeInsets.fromLTRB(16, 10, 16, 8),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                colors.primary,
                colors.primary.withValues(alpha: 0.78),
              ],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: colors.primary.withValues(alpha: 0.25),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: colors.onPrimary.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(Icons.sports_esports_rounded,
                        color: colors.onPrimary, size: 24),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ساحة التحدي — السادس الإعدادي',
                          style: TextStyle(
                            color: colors.onPrimary,
                            fontWeight: FontWeight.w900,
                            fontSize: 15.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          myProvince.isNotEmpty
                              ? 'محافظة $myProvince · كودك: ${myCode.toUpperCase()}'
                              : 'كودك: ${myCode.toUpperCase()}',
                          style: TextStyle(
                            color: colors.onPrimary.withValues(alpha: 0.85),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _ArenaStatPill(
                    icon: Icons.emoji_events_rounded,
                    label: 'مفتوحة 24 ساعة',
                    value: '$openCount',
                    onPrimary: colors.onPrimary,
                  ),
                  const SizedBox(width: 8),
                  _ArenaStatPill(
                    icon: Icons.group_rounded,
                    label: 'الأصدقاء',
                    value: '${controller.friends.length}',
                    onPrimary: colors.onPrimary,
                  ),
                  const SizedBox(width: 8),
                  _ArenaStatPill(
                    icon: Icons.bolt_rounded,
                    label: myRank != null ? 'ترتيبك' : 'نقاط الشهر',
                    value: myRank != null
                        ? '#$myRank'
                        : (myScore != null ? '$myScore' : '—'),
                    onPrimary: colors.onPrimary,
                  ),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.border),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var i = 0; i < tabs.length; i++) ...[
                    _ArenaTabPill(
                      label: tabs[i].$1,
                      icon: tabs[i].$2,
                      selected: controller.tabIndex == i,
                      colors: colors,
                      onTap: () => onSelectTab(i),
                    ),
                    if (i < tabs.length - 1) const SizedBox(width: 4),
                  ],
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: onRefresh,
            child: controller.loading
                ? const SkeletonList(count: 3)
                : OnlineQuizzesTabs(
                    controller: controller,
                    colors: colors,
                    isManager: isManager,
                    myCode: myCode,
                    myProvince: myProvince,
                    nowMs: nowMs,
                    friendCodeController: friendCodeController,
                    onStartRandom: onStartRandom,
                    onAddFriend: onAddFriend,
                    onChallengeFriend: onChallengeFriend,
                    onRespondChallenge: onRespondChallenge,
                    onCreateQuiz: onCreateQuiz,
                    onDeleteQuiz: onDeleteQuiz,
                    onPlayQuiz: onPlayQuiz,
                    onShowLeaderboard: onShowLeaderboard,
                    onSelfTest: onSelfTest,
                    onRetryMonthly: onRetryMonthly,
                  ),
          ),
        ),
      ],
    );
  }
}

class _ArenaStatPill extends StatelessWidget {
  const _ArenaStatPill({
    required this.icon,
    required this.label,
    required this.value,
    required this.onPrimary,
  });
  final IconData icon;
  final String label;
  final String value;
  final Color onPrimary;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: BoxDecoration(
          color: onPrimary.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 15, color: onPrimary),
            const SizedBox(width: 5),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: TextStyle(
                      color: onPrimary,
                      fontWeight: FontWeight.w900,
                      fontSize: 13,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    label,
                    style: TextStyle(
                      color: onPrimary.withValues(alpha: 0.8),
                      fontSize: 10,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ArenaTabPill extends StatelessWidget {
  const _ArenaTabPill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.colors,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final bool selected;
  final AppThemeColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? colors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 16, color: selected ? colors.onPrimary : colors.muted),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: selected ? colors.onPrimary : colors.text,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
