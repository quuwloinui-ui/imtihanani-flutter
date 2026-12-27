import 'package:imtihanani/core/utils/app_log.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'dart:async';

import '../../core/constants/app_constants.dart';
import '../../core/data/local_bank_exporter.dart';
import '../../core/theme/app_theme.dart';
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
import 'widgets/challenge_setup_sheet.dart';
import 'widgets/create_quiz_dialog.dart';
import 'widgets/matchmaking_radar_dialog.dart';
import 'widgets/online_quizzes_view.dart';

class OnlineQuizzesScreen extends StatelessWidget {
  const OnlineQuizzesScreen({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) {
      LocalBankExporter.student = context.read<AuthProvider>().user?.code ?? '';
      QuizRepository.instance.preload();
      return OnlineQuizzesController()..load();
    },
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

  Future<OnlineQuizModel?> _pickChallengeQuiz({
    String? opponentName,
    bool isRandom = false,
  }) {
    final nowMs = context.read<AuthProvider>().nowMs();
    final serverQuizzes = controller.quizzes
        .where(
          (q) =>
              !LocalBankExporter.isLocalQuizId(q.id) &&
              q.statusAt(nowMs) == 'open',
        )
        .toList();
    final colors = context.read<ThemeProvider>().colors(context);
    return showChallengeSetupSheet(
      context: context,
      colors: colors,
      serverQuizzes: serverQuizzes,
      opponentName: opponentName,
      isRandom: isRandom,
    );
  }

  Future<void> _startRandom() async {
    final picked = await _pickChallengeQuiz(isRandom: true);
    if (picked == null || !mounted) return;
    final userProv = context.read<AuthProvider>().user?.prov ?? '';
    final prov = userProv.isNotEmpty
        ? userProv
        : AppConstants.iraqiGovernorates.first;
    final isCustom = LocalBankExporter.isLocalQuizId(picked.id);
    try {
      final response = await controller.randomChallenge(
        picked.id,
        prov,
        customQuiz: isCustom ? picked : null,
      );
      if (!mounted) return;
      final challenge = ChallengeModel.fromJson(
        Map<String, dynamic>.from(response['challenge']),
      );
      final quiz = challenge.questions.isNotEmpty
          ? challenge.toOnlineQuizModel()
          : controller.quizzes.firstWhere(
              (q) => q.id == challenge.quizId,
              orElse: () => picked,
            );
      if (response['matched'] == true) {
        showAppToast(
          context,
          'تم العثور على متسابق: ${challenge.fromName}! انطلقا ⚔️',
        );
        await AppNav.push(
          context,
          QuizPlayScreen(quiz: quiz, challengeId: challenge.id),
        );
      } else {
        final matched = await showDialog<ChallengeModel>(
          context: context,
          barrierDismissible: false,
          builder: (_) =>
              MatchmakingRadarDialog(challenge: challenge, myProv: prov),
        );
        if (!mounted) return;
        if (matched != null) {
          final matchedQuiz = matched.questions.isNotEmpty
              ? matched.toOnlineQuizModel()
              : quiz;
          showAppToast(context, 'تم العثور على منافس! ابدأ التحدي الآن 🔥');
          await AppNav.push(
            context,
            QuizPlayScreen(quiz: matchedQuiz, challengeId: matched.id),
          );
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
      final res = await controller.sendFriendRequest(code);
      if (!mounted) return;
      _friendCodeController.clear();
      if (res['alreadyFriends'] == true) {
        showAppToast(context, 'هذا الصديق مضاف لديك مسبقاً');
      } else if (res['autoAccepted'] == true) {
        showAppToast(
          context,
          'كان لديك طلب صداقة منه — تم قبول الصداقة فوراً! 🤝',
        );
      } else if (res['already'] == true) {
        showAppToast(context, 'تم إرسال طلب الصداقة مسبقاً، بانتظار موافقته');
      } else {
        showAppToast(context, 'تم إرسال طلب الصداقة! بانتظار موافقة صديقك 🤝');
      }
    } catch (error) {
      _error(error);
    }
  }

  Future<void> _challengeFriend(String code, String name) async {
    final picked = await _pickChallengeQuiz(
      opponentName: name,
      isRandom: false,
    );
    if (picked == null || !mounted) return;
    final isCustom = LocalBankExporter.isLocalQuizId(picked.id);
    try {
      final response = await controller.createChallenge(
        code,
        picked.id,
        customQuiz: isCustom ? picked : null,
      );
      if (!mounted) return;
      final challenge = ChallengeModel.fromJson(
        Map<String, dynamic>.from(response['challenge']),
      );
      final quiz = challenge.questions.isNotEmpty
          ? challenge.toOnlineQuizModel()
          : controller.quizzes.firstWhere(
              (q) => q.id == challenge.quizId,
              orElse: () => picked,
            );
      final accepted = await _waitForFriendAcceptance(
        challenge.id,
        name,
        quiz.title,
        quiz.questions.length,
        quiz.mins,
      );
      if (!mounted) return;
      if (accepted == true) {
        showAppToast(context, 'وافق $name على التحدي! دخلتما الجولة معاً ⚔️');
        await AppNav.push(
          context,
          QuizPlayScreen(quiz: quiz, challengeId: challenge.id),
        );
      } else if (accepted == false) {
        showAppToast(context, 'رفض $name طلب اللعب', isError: true);
      }
      await controller.load();
    } catch (error) {
      _error(error);
    }
  }

  Future<bool?> _waitForFriendAcceptance(
    String challengeId,
    String name,
    String quizTitle,
    int qCount,
    int mins,
  ) {
    final colors = context.read<ThemeProvider>().colors(context);
    final myName = context.read<AuthProvider>().user?.name ?? 'أنت';
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _DuelWaitingDialog(
        challengeId: challengeId,
        opponentName: name,
        myName: myName,
        quizTitle: quizTitle,
        qCount: qCount,
        mins: mins,
        colors: colors,
      ),
    );
  }

  Future<void> _respond(ChallengeModel challenge, bool accept) async {
    try {
      await controller.respondChallenge(challenge.id, accept);
      if (!mounted) return;
      if (accept) {
        final quiz = challenge.questions.isNotEmpty
            ? challenge.toOnlineQuizModel()
            : controller.quizzes.firstWhere(
                (q) => q.id == challenge.quizId,
                orElse: () => controller.quizzes.first,
              );
        await AppNav.push(
          context,
          QuizPlayScreen(quiz: quiz, challengeId: challenge.id),
        );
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
      final colors = context.read<ThemeProvider>().colors(context);
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        builder: (sheetCtx) => Container(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 22),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(sheetCtx).size.height * 0.75,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: colors.border,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: colors.primarySoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.emoji_events_rounded,
                        color: colors.primary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'لوحة المتصدرين',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: colors.text,
                            ),
                          ),
                          Text(
                            quiz.title,
                            style: TextStyle(fontSize: 12, color: colors.muted),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(sheetCtx),
                      icon: Icon(Icons.close_rounded, color: colors.muted),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Divider(height: 1, color: colors.border),
                const SizedBox(height: 12),
                if (rows.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Column(
                      children: [
                        Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            color: colors.primarySoft,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.leaderboard_rounded,
                            size: 34,
                            color: colors.primary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'لا توجد مشاركات بعد',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: colors.text,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'كن أول من يدخل البطولة ويسجل اسمه في الصدارة!',
                          style: TextStyle(fontSize: 12.5, color: colors.muted),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: rows.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 6),
                      itemBuilder: (_, i) {
                        final row = rows[i];
                        final medal = switch (row.rank) {
                          1 => '🥇',
                          2 => '🥈',
                          3 => '🥉',
                          _ => '${row.rank}',
                        };
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: row.me ? colors.primarySoft : colors.bg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: row.me ? colors.primary : colors.border,
                            ),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 16,
                                backgroundColor: row.rank <= 3
                                    ? colors.warnBg
                                    : colors.surface,
                                child: Text(
                                  medal,
                                  style: TextStyle(
                                    fontSize: row.rank <= 3 ? 16 : 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: colors.text,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  row.name,
                                  style: TextStyle(
                                    fontWeight: row.me
                                        ? FontWeight.w900
                                        : FontWeight.w700,
                                    color: colors.text,
                                  ),
                                ),
                              ),
                              StatusTag(
                                '${row.score} ن · ${row.timeSec}ث',
                                tone: row.me ? TagTone.primary : TagTone.orange,
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () => Navigator.pop(sheetCtx),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text('إغلاق'),
                ),
              ],
            ),
          ),
        ),
      );
    } catch (error) {
      _error(error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<OnlineQuizzesController>();
    final auth = context.watch<AuthProvider>();
    final colors = context.watch<ThemeProvider>().colors(context);
    return Material(
      type: MaterialType.transparency,
      child: Column(
        children: [
          Expanded(
            child: OnlineQuizzesView(
              controller: controller,
              colors: colors,
              isManager: AppConstants.isManager(auth.user?.role ?? 'student'),
              myCode: auth.user?.code ?? '',
              myProvince: auth.user?.prov ?? '',
              nowMs: auth.nowMs(),
              friendCodeController: _friendCodeController,
              onRefresh: () async {
                await controller.load();
                if (controller.tabIndex == 3) {
                  await controller.loadMonthlyLeaderboard();
                }
              },
              onSelectTab: controller.selectTab,
              onStartRandom: _startRandom,
              onAddFriend: _addFriend,
              onChallengeFriend: _challengeFriend,
              onRespondChallenge: _respond,
              onCreateQuiz: () async {
                if (await showCreateQuizDialog(context) == true &&
                    context.mounted) {
                  await controller.load();
                }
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
                  if (context.mounted) {
                    showAppToast(context, 'تم حذف البطولة بنجاح');
                  }
                }
              },
              onPlayQuiz: (q) async {
                await AppNav.push(context, QuizPlayScreen(quiz: q));
                if (context.mounted) {
                  await controller.load();
                }
              },
              onShowLeaderboard: _leaderboard,
              onSelfTest: () => AppNav.push(context, const SelfTestScreen()),
              onRetryMonthly: controller.loadMonthlyLeaderboard,
            ),
          ),
        ],
      ),
    );
  }
}

class _DuelWaitingDialog extends StatefulWidget {
  const _DuelWaitingDialog({
    required this.challengeId,
    required this.opponentName,
    required this.myName,
    required this.quizTitle,
    required this.qCount,
    required this.mins,
    required this.colors,
  });

  final String challengeId;
  final String opponentName;
  final String myName;
  final String quizTitle;
  final int qCount;
  final int mins;
  final AppThemeColors colors;

  @override
  State<_DuelWaitingDialog> createState() => _DuelWaitingDialogState();
}

class _DuelWaitingDialogState extends State<_DuelWaitingDialog> {
  Timer? _pollTimer;
  Timer? _secTimer;
  int _remainingSec = 300;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _secTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _closed) return;
      if (_remainingSec <= 1) {
        _close(null);
      } else {
        setState(() => _remainingSec--);
      }
    });
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) async {
      try {
        final res = await QuizRepository.instance.challengeStatus(
          widget.challengeId,
        );
        final ch = res['challenge'];
        if (ch is Map && mounted && !_closed) {
          final st = (ch['status'] ?? '').toString();
          if (st == 'accepted') {
            _close(true);
          } else if (st == 'declined' || st == 'expired' || st == 'cancelled') {
            _close(false);
          }
        }
      } catch (e) {
        AppLog.error('challenge_poll', e);
      }
    });
  }

  void _close(bool? result) {
    if (_closed) return;
    _closed = true;
    _pollTimer?.cancel();
    _secTimer?.cancel();
    if (mounted) Navigator.pop(context, result);
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _secTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    final minsStr = (_remainingSec ~/ 60).toString().padLeft(2, '0');
    final secsStr = (_remainingSec % 60).toString().padLeft(2, '0');

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await QuizRepository.instance
            .cancelChallenge(widget.challengeId)
            .catchError((_) => <String, dynamic>{});
        _close(null);
      },
      child: Dialog(
        backgroundColor: c.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _DuelAvatar(name: widget.myName, colors: c, isMe: true),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: c.primarySoft,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: c.primary.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Text(
                        'VS',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                          color: c.primary,
                        ),
                      ),
                    ),
                  ),
                  _DuelAvatar(
                    name: widget.opponentName,
                    colors: c,
                    isMe: false,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'بانتظار قبول ${widget.opponentName}',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                  color: c.text,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                widget.quizTitle,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: c.primary,
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  if (widget.qCount > 0)
                    StatusTag('${widget.qCount} سؤال', tone: TagTone.primary),
                  StatusTag('${widget.mins} دقائق', tone: TagTone.orange),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: c.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '$minsStr:$secsStr',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: c.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'ستدخلان الجولة معاً فور موافقة صديقك.',
                style: TextStyle(fontSize: 12, color: c.muted),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () async {
                  await QuizRepository.instance
                      .cancelChallenge(widget.challengeId)
                      .catchError((_) => <String, dynamic>{});
                  _close(null);
                },
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text('إلغاء الانتظار'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DuelAvatar extends StatelessWidget {
  const _DuelAvatar({
    required this.name,
    required this.colors,
    required this.isMe,
  });
  final String name;
  final AppThemeColors colors;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isNotEmpty ? name.trim()[0] : '؟';
    return Column(
      children: [
        CircleAvatar(
          radius: 24,
          backgroundColor: isMe ? colors.primary : colors.primarySoft,
          child: Text(
            initial,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 18,
              color: isMe ? colors.onPrimary : colors.primary,
            ),
          ),
        ),
        const SizedBox(height: 5),
        SizedBox(
          width: 76,
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: colors.text,
            ),
          ),
        ),
      ],
    );
  }
}
