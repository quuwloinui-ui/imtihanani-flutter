import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/quiz_model.dart';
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
    const tabs = [
      ('عشوائي', Icons.radar_rounded),
      ('المبارزات', Icons.people_outline_rounded),
      ('البطولات', Icons.emoji_events_outlined),
      ('المتصدرون', Icons.leaderboard_outlined),
    ];
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
              child: Row(
                children: [
                  for (var i = 0; i < tabs.length; i++)
                    Expanded(
                      child: _ArenaTabPill(
                        label: tabs[i].$1,
                        icon: tabs[i].$2,
                        requests: i == 1
                            ? controller.incomingFriendRequests.length
                            : 0,
                        selected: controller.tabIndex == i,
                        colors: colors,
                        onTap: () => onSelectTab(i),
                      ),
                    ),
                ],
              ),
            ),
            if (controller.loading) const LinearProgressIndicator(minHeight: 2),
            if (controller.loadFailed)
              TextButton.icon(
                onPressed: controller.load,
                icon: const Icon(Icons.refresh),
                label: const Text('تعذّر تحديث بعض البيانات، أعد المحاولة'),
              ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: onRefresh,
                child: OnlineQuizzesTabs(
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
    required this.requests,
    required this.colors,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final int requests;
  final AppThemeColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tint = selected ? colors.primary : colors.muted;
    return Semantics(
      button: true,
      selected: selected,
      value: requests > 0 ? 'طلبات صداقة واردة $requests' : null,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.fromLTRB(3, 8, 3, 6),
          decoration: BoxDecoration(
            color: selected ? colors.primarySoft : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Badge(
                isLabelVisible: requests > 0,
                label: Text(requests > 9 ? '9+' : '$requests'),
                child: Icon(icon, size: 23, color: tint),
              ),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.55,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                    color: selected ? colors.primary : colors.text,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
