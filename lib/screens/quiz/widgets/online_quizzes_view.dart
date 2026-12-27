import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/quiz_model.dart';
import '../../../widgets/skeleton_loader.dart';
import '../../../widgets/status_tag.dart';
import '../online_quizzes_controller.dart';
import 'online_quizzes_tabs.dart';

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
      ('عشوائي', Icons.radar_rounded),
      (
        controller.incomingFriendRequests.isNotEmpty
            ? 'المبارزات (${controller.friends.length}) · ${controller.incomingFriendRequests.length} طلب'
            : 'المبارزات (${controller.friends.length})',
        Icons.people_outline_rounded,
      ),
      ('البطولات', Icons.emoji_events_outlined),
      ('المتصدرون', Icons.leaderboard_outlined),
    ];

    return Column(
      children: [
        // بطاقة ملخص هادئة وبسيطة بدون تدرجات صارخة
        Container(
          margin: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: colors.primarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.sports_esports_outlined,
                        color: colors.primary, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ساحة التحدي',
                          style: TextStyle(
                            color: colors.text,
                            fontWeight: FontWeight.w800,
                            fontSize: 15.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          myProvince.isNotEmpty
                              ? '$myProvince · ${myCode.toUpperCase()}'
                              : myCode.toUpperCase(),
                          style: TextStyle(
                            color: colors.muted,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (myCode.isNotEmpty)
                    IconButton(
                      tooltip: 'نسخ كودي',
                      onPressed: () {
                        Clipboard.setData(
                            ClipboardData(text: myCode.toUpperCase()));
                        showAppToast(context, 'تم نسخ كودك');
                      },
                      icon: Icon(Icons.copy_rounded,
                          size: 18, color: colors.muted),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                decoration: BoxDecoration(
                  color: colors.bg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    _QuietStat(
                      label: 'بطولات متاحة',
                      value: '$openCount',
                      colors: colors,
                    ),
                    Container(width: 1, height: 24, color: colors.border),
                    _QuietStat(
                      label: 'الأصدقاء',
                      value: '${controller.friends.length}',
                      colors: colors,
                    ),
                    Container(width: 1, height: 24, color: colors.border),
                    _QuietStat(
                      label: (myRank ?? 0) > 0 ? 'الترتيب' : 'نقاط الشهر',
                      value: (myRank ?? 0) > 0
                          ? '#$myRank'
                          : (myScore != null ? '$myScore' : '—'),
                      colors: colors,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        // شريط تبويبات نظيف
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(14),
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

class _QuietStat extends StatelessWidget {
  const _QuietStat({
    required this.label,
    required this.value,
    required this.colors,
  });

  final String label;
  final String value;
  final AppThemeColors colors;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              color: colors.text,
              fontWeight: FontWeight.w800,
              fontSize: 14,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 1),
          Text(
            label,
            style: TextStyle(
              color: colors.muted,
              fontSize: 11,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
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
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? colors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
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
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? colors.onPrimary : colors.text,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
