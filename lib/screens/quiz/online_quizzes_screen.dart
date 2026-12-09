import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/navigation/app_nav.dart';
import '../../core/theme/theme_provider.dart';
import '../../models/quiz_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/status_tag.dart';
import 'online_quizzes_controller.dart';
import 'quiz_play_screen.dart';
import 'self_test_screen.dart';
import 'widgets/challenge_room_dialog.dart';
import 'widgets/create_quiz_dialog.dart';
import 'widgets/matchmaking_radar_dialog.dart';
import 'widgets/online_quizzes_view.dart';

class OnlineQuizzesScreen extends StatelessWidget {
  const OnlineQuizzesScreen({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (_) => OnlineQuizzesController()..load(),
        child: const _OnlineQuizzesContent(),
      );
}

class _OnlineQuizzesContent extends StatefulWidget {
  const _OnlineQuizzesContent();
  @override
  State<_OnlineQuizzesContent> createState() => _OnlineQuizzesContentState();
}

class _OnlineQuizzesContentState extends State<_OnlineQuizzesContent> {
  final _friendCodeController = TextEditingController();
  OnlineQuizzesController get controller =>
      context.read<OnlineQuizzesController>();

  @override
  void dispose() {
    _friendCodeController.dispose();
    super.dispose();
  }

  void _error(Object error) {
    if (mounted) showAppToast(context, error.toString(), isError: true);
  }

  Future<String?> _pickQuizId() async {
    final nowMs = context.read<AuthProvider>().nowMs();
    final openQuizzes = controller.quizzes
        .where((q) => q.statusAt(nowMs) == 'open')
        .toList();
    if (openQuizzes.isEmpty) return 'BANK_24H';

    var selected = 'BANK_24H';
    return showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
              title: const Text('اختر التحدي أو المسابقة'),
              content: DropdownButtonFormField<String>(
                  value: selected,
                  isExpanded: true,
                  items: [
                    const DropdownMenuItem(
                      value: 'BANK_24H',
                      child: Text('⚡ تحدي بنك الأسئلة المفتوح (24 ساعة)'),
                    ),
                    ...openQuizzes.map((q) =>
                        DropdownMenuItem(value: q.id, child: Text(q.title))),
                  ],
                  onChanged: (v) => selected = v ?? 'BANK_24H'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text(AppStrings.cancel)),
                ElevatedButton(
                    onPressed: () => Navigator.pop(dialogContext, selected),
                    child: const Text('متابعة'))
              ],
            ));
  }

  Future<OnlineQuizModel?> _resolveQuiz(
      ChallengeModel challenge, dynamic rawQuiz) async {
    if (rawQuiz is Map) {
      return OnlineQuizModel.fromJson(Map<String, dynamic>.from(rawQuiz));
    }
    return controller.fetchQuizById(challenge.quizId);
  }

  Future<void> _startRandom() async {
    final quizId = await _pickQuizId();
    if (quizId == null || !mounted) return;
    final userProv = context.read<AuthProvider>().user?.prov ?? '';
    final prov =
        userProv.isNotEmpty ? userProv : AppConstants.iraqiGovernorates.first;
    try {
      final response = await controller.randomChallenge(quizId, prov);
      if (!mounted) return;
      final challenge = ChallengeModel.fromJson(
          Map<String, dynamic>.from(response['challenge']));
      if (response['matched'] == true) {
        final quiz = await _resolveQuiz(challenge, response['quiz']);
        if (!mounted || quiz == null) return;
        showAppToast(
            context, 'تم العثور على متسابق: ${challenge.fromName}! انطلقا ⚔️');
        await AppNav.push(
            context, QuizPlayScreen(quiz: quiz, challengeId: challenge.id));
      } else {
        final matched = await showDialog<ChallengeModel>(
            context: context,
            barrierDismissible: false,
            builder: (_) =>
                MatchmakingRadarDialog(challenge: challenge, myProv: prov));
        if (!mounted) return;
        if (matched != null) {
          final quiz = await controller.fetchQuizById(matched.quizId);
          if (!mounted || quiz == null) return;
          showAppToast(context, 'تم العثور على منافس! ابدأ التحدي الآن 🔥');
          await AppNav.push(
              context, QuizPlayScreen(quiz: quiz, challengeId: matched.id));
        }
      }
      await controller.load();
    } catch (error) {
      _error(error);
    }
  }

  Future<void> _addFriend() async {
    final code = _friendCodeController.text.trim();
    if (code.isEmpty) {
      showAppToast(context, 'أدخل كود / معرف صديقك', isError: true);
      return;
    }
    try {
      final res = await controller.addFriend(code);
      if (!mounted) return;
      _friendCodeController.clear();
      if (res['alreadyFriend'] == true) {
        showAppToast(context, 'هذا الطالب موجود في قائمة أصدقائك بالفعل ✓');
      } else {
        showAppToast(
            context, 'تم إرسال طلب الصداقة، بانتظار موافقة الطرف الآخر ⏳');
      }
    } catch (error) {
      _error(error);
    }
  }

  Future<void> _respondFriend(String fromCode, bool accept) async {
    try {
      await controller.respondFriend(fromCode, accept);
      if (!mounted) return;
      showAppToast(
        context,
        accept ? 'تمت الموافقة على طلب الصداقة ✅' : 'تم رفض طلب الصداقة',
      );
    } catch (error) {
      _error(error);
    }
  }

  Future<void> _enterChallengeRoom(
      ChallengeModel challenge, dynamic rawQuiz) async {
    final myCode = context.read<AuthProvider>().user?.code ?? '';
    final readyChallenge = await showDialog<ChallengeModel>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          ChallengeRoomDialog(challenge: challenge, myCode: myCode),
    );
    if (!mounted || readyChallenge == null) {
      await controller.load();
      return;
    }
    final quiz = await _resolveQuiz(readyChallenge, rawQuiz);
    if (!mounted || quiz == null) return;
    showAppToast(context, 'دخل الحسابان إلى غرفة التحدي! انطلقا ⚔️');
    await AppNav.push(
      context,
      QuizPlayScreen(quiz: quiz, challengeId: readyChallenge.id),
    );
    await controller.load();
  }

  Future<void> _challengeFriend(String code, String name) async {
    final quizId = await _pickQuizId();
    if (quizId == null || !mounted) return;
    try {
      final response = await controller.createChallenge(code, quizId);
      if (!mounted) return;
      final challenge = ChallengeModel.fromJson(
          Map<String, dynamic>.from(response['challenge']));
      showAppToast(
          context, 'تم إرسال التحدي إلى $name! ادخل غرفة التحدي وانتظره ⚔️');
      await _enterChallengeRoom(challenge, response['quiz']);
    } catch (error) {
      _error(error);
    }
  }

  Future<void> _respond(ChallengeModel challenge, bool accept) async {
    try {
      await controller.respondChallenge(challenge.id, accept);
      if (!mounted) return;
      if (accept) {
        await _enterChallengeRoom(challenge, null);
      } else {
        showAppToast(context, 'تم رفض التحدي');
        await controller.load();
      }
    } catch (error) {
      _error(error);
    }
  }

  Future<void> _leaderboard(OnlineQuizModel quiz) async {
    try {
      final rows = await controller.leaderboard(quiz.id);
      if (!mounted) return;
      showDialog(
          context: context,
          builder: (dialogContext) => AlertDialog(
                title: Text('🏆 المتصدرون — ${quiz.title}'),
                content: SizedBox(
                    width: 380,
                    child: rows.isEmpty
                        ? const Text('لا توجد مشاركات بعد')
                        : ListView.builder(
                            shrinkWrap: true,
                            itemCount: rows.length,
                            itemBuilder: (_, i) {
                              final row = rows[i];
                              return ListTile(
                                  dense: true,
                                  leading: CircleAvatar(
                                      radius: 14,
                                      child: Text('${row.rank}',
                                          style:
                                              const TextStyle(fontSize: 12))),
                                  title: Text(row.name,
                                      style: TextStyle(
                                          fontWeight: row.me
                                              ? FontWeight.w800
                                              : FontWeight.w500)),
                                  trailing: Text(
                                      '${row.score} نقطة · ${row.timeSec}ث'));
                            })),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('إغلاق'))
                ],
              ));
    } catch (error) {
      _error(error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<OnlineQuizzesController>();
    final auth = context.watch<AuthProvider>();
    final colors = context.watch<ThemeProvider>().colors(context);
    return OnlineQuizzesView(
      controller: controller,
      colors: colors,
      isManager: AppConstants.isManager(auth.user?.role ?? 'student'),
      myCode: auth.user?.code ?? '',
      myProvince: auth.user?.prov ?? '',
      nowMs: auth.nowMs(),
      friendCodeController: _friendCodeController,
      onRefresh: () async {
        await controller.load();
        if (controller.tabIndex == 3) await controller.loadMonthlyLeaderboard();
      },
      onSelectTab: controller.selectTab,
      onStartRandom: _startRandom,
      onAddFriend: _addFriend,
      onRespondFriend: _respondFriend,
      onChallengeFriend: _challengeFriend,
      onRespondChallenge: _respond,
      onEnterChallengeRoom: (c) => _enterChallengeRoom(c, null),
      onCreateQuiz: () async {
        if (await showCreateQuizDialog(context) == true) controller.load();
      },
      onPlayQuiz: (q) async {
        await AppNav.push(context, QuizPlayScreen(quiz: q));
        controller.load();
      },
      onShowLeaderboard: _leaderboard,
      onSelfTest: () => AppNav.push(context, const SelfTestScreen()),
      onRetryMonthly: controller.loadMonthlyLeaderboard,
    );
  }
}
