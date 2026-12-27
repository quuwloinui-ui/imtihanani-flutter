import 'package:confetti/confetti.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../widgets/status_tag.dart';
import '../../core/theme/theme_provider.dart';
import '../../models/quiz_model.dart';
import '../../providers/auth_provider.dart';
import '../../repositories/quiz_repository.dart';
import '../../widgets/app_header.dart';
import 'quiz_play_controller.dart';
import 'widgets/quiz_play_views.dart';

class QuizPlayScreen extends StatefulWidget {
  final OnlineQuizModel quiz;
  final bool viewLeaderboardOnly;
  final String? challengeId;
  final QuizRepository? repository;

  const QuizPlayScreen({
    super.key,
    required this.quiz,
    this.viewLeaderboardOnly = false,
    this.challengeId,
    this.repository,
  });

  @override
  State<QuizPlayScreen> createState() => _QuizPlayScreenState();
}

class _QuizPlayScreenState extends State<QuizPlayScreen> {
  late final ConfettiController _confetti;
  late final QuizPlayController _ctrl;

  @override
  void initState() {
    super.initState();
    _confetti = ConfettiController(duration: const Duration(seconds: 3));
    _ctrl = QuizPlayController(
      quiz: widget.quiz,
      authProvider: context.read<AuthProvider>(),
      viewLeaderboardOnly: widget.viewLeaderboardOnly,
      challengeId: widget.challengeId,
      repository: widget.repository,
      onError: (msg) {
        if (mounted) showAppToast(context, msg, isError: true);
      },
      onCelebrate: () {
        if (mounted) _confetti.play();
      },
    )..init();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _confetti.dispose();
    super.dispose();
  }

  Future<void> _confirmForfeit() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('الخروج من الجولة؟'),
          content: const Text(
            'إذا خرجت من التحدي قبل انتهاء الوقت ستُلغى الجولة ويُعتبر الطرف الآخر فائزاً تلقائياً.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('متابعة اللعب'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('تأكيد الخروج'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && mounted) {
      await _ctrl.forfeitAndExit();
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final myCode = context.read<AuthProvider>().user?.code ?? '';

    return Directionality(
      textDirection: TextDirection.rtl,
      child: ListenableBuilder(
        listenable: _ctrl,
        builder: (context, _) {
          final blockBack = widget.challengeId != null && !_ctrl.finished;
          return PopScope(
            canPop: !blockBack,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop && blockBack) {
                _confirmForfeit();
              }
            },
            child: Scaffold(
              appBar: SubPageHeader(
                title: widget.challengeId != null
                    ? '⚔️ تحدي: ${widget.quiz.title}'
                    : widget.quiz.title,
              ),
              body: Stack(
                children: [
                  if (_ctrl.finished)
                    QuizResultView(
                      colors: c,
                      controller: _ctrl,
                      myCode: myCode,
                    )
                  else if (widget.quiz.questions.isEmpty)
                    Center(
                      child: Text(
                        'لا توجد أسئلة في هذا الامتحان',
                        style: TextStyle(color: c.muted),
                      ),
                    )
                  else
                    QuizQuestionView(colors: c, controller: _ctrl),
                  Align(
                    alignment: Alignment.topCenter,
                    child: ConfettiWidget(
                      confettiController: _confetti,
                      blastDirectionality: BlastDirectionality.explosive,
                      shouldLoop: false,
                      numberOfParticles: 45,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
