import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../online_quizzes_controller.dart';
import '../../../models/quiz_model.dart';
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
    required this.onRespondFriend,
    required this.onChallengeFriend,
    required this.onRespondChallenge,
    required this.onEnterChallengeRoom,
    required this.onCreateQuiz,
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
  final void Function(String fromCode, bool accept) onRespondFriend;
  final void Function(String code, String name) onChallengeFriend;
  final void Function(ChallengeModel challenge, bool accept) onRespondChallenge;
  final void Function(ChallengeModel challenge) onEnterChallengeRoom;
  final VoidCallback onCreateQuiz;
  final Future<void> Function(OnlineQuizModel quiz) onPlayQuiz;
  final void Function(OnlineQuizModel quiz) onShowLeaderboard;
  final VoidCallback onSelfTest;
  final Future<void> Function() onRetryMonthly;

  @override
  Widget build(BuildContext context) {
    final reqCount = controller.friendRequests.length;
    final labels = [
      '🇮🇶 تحدي 24 ساعة',
      reqCount > 0
          ? '⚔️ الأصدقاء (${controller.friends.length}) · $reqCount'
          : '⚔️ الأصدقاء (${controller.friends.length})',
      '🏆 المسابقات',
      '📊 الترتيب الشهري (50)'
    ];
    return Column(children: [
      Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (var i = 0; i < labels.length; i++) ...[
                  ChoiceChip(
                      selected: controller.tabIndex == i,
                      label: Text(labels[i],
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 12.5)),
                      onSelected: (_) => onSelectTab(i)),
                  if (i < labels.length - 1) const SizedBox(width: 6),
                ],
              ]))),
      Expanded(
          child: RefreshIndicator(
              onRefresh: onRefresh,
              child: controller.loading
                  ? const Center(child: CircularProgressIndicator())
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
                      onRespondFriend: onRespondFriend,
                      onChallengeFriend: onChallengeFriend,
                      onRespondChallenge: onRespondChallenge,
                      onEnterChallengeRoom: onEnterChallengeRoom,
                      onCreateQuiz: onCreateQuiz,
                      onPlayQuiz: onPlayQuiz,
                      onShowLeaderboard: onShowLeaderboard,
                      onSelfTest: onSelfTest,
                      onRetryMonthly: onRetryMonthly,
                    ))),
    ]);
  }
}
