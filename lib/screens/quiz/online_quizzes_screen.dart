import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:async';
import '../../core/constants/app_constants.dart';
import '../../repositories/quiz_repository.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/navigation/app_nav.dart';
import '../../core/theme/theme_provider.dart';
import '../../models/quiz_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/status_tag.dart';
import 'online_quizzes_controller.dart';
import 'quiz_play_screen.dart';
import 'self_test_screen.dart';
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

  String _cleanTopicLabel(OnlineQuizModel q, String subj) {
    var t = q.title.trim();
    t = t.replaceFirst(RegExp('^تحدي\\s+\${RegExp.escape(subj)}\\s*[—\\-:]?\\s*'), '');
    return t.isNotEmpty ? t : q.title;
  }

  Future<String?> _pickQuizId() async {
    final quizzes = controller.quizzes;
    if (quizzes.isEmpty) {
      showAppToast(context, 'لا توجد مسابقات متاحة حالياً', isError: true);
      return null;
    }
    if (quizzes.length == 1) return quizzes.first.id;

    // Organize quizzes cleanly by Subject -> Chapter/Topic
    final subjects = <String>[];
    for (final q in quizzes) {
      final s = q.subject.trim().isNotEmpty ? q.subject.trim() : 'عام';
      if (!subjects.contains(s)) subjects.add(s);
    }

    var selectedSubject = subjects.first;
    List<OnlineQuizModel> forSubject(String s) => quizzes
        .where((q) => (q.subject.trim().isNotEmpty ? q.subject.trim() : 'عام') == s)
        .toList();

    var topicList = forSubject(selectedSubject);
    var selectedQuizId = topicList.first.id;

    return showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          topicList = forSubject(selectedSubject);
          if (!topicList.any((q) => q.id == selectedQuizId)) {
            selectedQuizId = topicList.first.id;
          }
          return AlertDialog(
            title: const Text('اختر المادة والموضوع للتحدي'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  value: selectedSubject,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: '1. اختر المادة',
                    prefixIcon: Icon(Icons.menu_book_rounded),
                  ),
                  items: subjects
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) {
                    if (v == null) return;
                    setDialogState(() {
                      selectedSubject = v;
                      final nextList = forSubject(v);
                      selectedQuizId = nextList.first.id;
                    });
                  },
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  value: selectedQuizId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: '2. اختر الفصل والموضوع',
                    prefixIcon: Icon(Icons.topic_rounded),
                  ),
                  items: topicList
                      .map((q) => DropdownMenuItem(
                            value: q.id,
                            child: Text(
                              _cleanTopicLabel(q, selectedSubject),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v == null) return;
                    setDialogState(() => selectedQuizId = v);
                  },
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text(AppStrings.cancel),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(dialogContext, selectedQuizId),
                child: const Text('متابعة'),
              ),
            ],
          );
        },
      ),
    );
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
      final quiz = controller.quizzes.firstWhere(
          (q) => q.id == challenge.quizId,
          orElse: () => controller.quizzes.first);
      if (response['matched'] == true) {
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
      await controller.sendFriendRequest(code);
      if (!mounted) return;
      _friendCodeController.clear();
      showAppToast(context, 'تم إرسال طلب الصداقة! بانتظار موافقة صديقك 🤝');
    } catch (error) {
      _error(error);
    }
  }

  Future<void> _challengeFriend(String code, String name) async {
    final quizId = await _pickQuizId();
    if (quizId == null || !mounted) return;
    try {
      final response = await controller.createChallenge(code, quizId);
      if (!mounted) return;
      final challenge = ChallengeModel.fromJson(
          Map<String, dynamic>.from(response['challenge']));
      final quiz = controller.quizzes.firstWhere(
          (q) => q.id == challenge.quizId,
          orElse: () => controller.quizzes.first);
      final accepted = await _waitForFriendAcceptance(challenge.id, name);
      if (!mounted) return;
      if (accepted == true) {
        showAppToast(context, 'وافق $name على التحدي! دخلتما الجولة معاً ⚔️');
        await AppNav.push(
            context, QuizPlayScreen(quiz: quiz, challengeId: challenge.id));
      } else if (accepted == false) {
        showAppToast(context, 'رفض $name طلب اللعب', isError: true);
      }
      await controller.load();
    } catch (error) {
      _error(error);
    }
  }


  Future<bool?> _waitForFriendAcceptance(String challengeId, String name) async {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        Timer? timer;
        bool closed = false;
        timer = Timer.periodic(const Duration(seconds: 2), (_) async {
          try {
            final res = await QuizRepository.instance.challengeStatus(challengeId);
            final ch = res['challenge'];
            if (ch is Map) {
              final st = (ch['status'] ?? '').toString();
              if (st == 'accepted' && !closed && dialogContext.mounted) {
                closed = true;
                timer?.cancel();
                Navigator.pop(dialogContext, true);
              } else if (st == 'declined' && !closed && dialogContext.mounted) {
                closed = true;
                timer?.cancel();
                Navigator.pop(dialogContext, false);
              }
            }
          } catch (e) {
            debugPrint('challenge_poll: $e');
          }
        });
        return AlertDialog(
          title: const Text('بانتظار قبول طلب اللعب ⚔️'),
          content: Text('تم إرسال طلب الجولة إلى $name.\nستدخلان المسابقة في نفس الوقت فور موافقته.'),
          actions: [
            TextButton(
              onPressed: () {
                closed = true;
                timer?.cancel();
                Navigator.pop(dialogContext, null);
              },
              child: const Text('إلغاء الانتظار'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _respond(ChallengeModel challenge, bool accept) async {
    try {
      await controller.respondChallenge(challenge.id, accept);
      if (!mounted) return;
      if (accept) {
        final quiz = controller.quizzes.firstWhere(
            (q) => q.id == challenge.quizId,
            orElse: () => controller.quizzes.first);
        await AppNav.push(
            context, QuizPlayScreen(quiz: quiz, challengeId: challenge.id));
      } else {
        showAppToast(context, 'تم رفض التحدي');
      }
      await controller.load();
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
      onChallengeFriend: _challengeFriend,
      onRespondChallenge: _respond,
      onCreateQuiz: () async {
        if (await showCreateQuizDialog(context) == true) controller.load();
      },
      onDeleteQuiz: (quiz) async {
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('حذف البطولة؟'),
            content: Text('هل تريد حذف بطولة "${quiz.title}"؟'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text(AppStrings.cancel),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('حذف'),
              ),
            ],
          ),
        );
        if (ok == true) {
          await controller.deleteQuiz(quiz.id);
          if (mounted) showAppToast(context, 'تم حذف البطولة بنجاح');
        }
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
