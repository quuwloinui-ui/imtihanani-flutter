import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../core/utils/app_log.dart';
import '../../../models/quiz_model.dart';
import '../../../repositories/quiz_repository.dart';
import '../../../widgets/status_tag.dart';

class MatchmakingRadarDialog extends StatefulWidget {
  final ChallengeModel challenge;
  final String myProv;
  const MatchmakingRadarDialog(
      {super.key, required this.challenge, required this.myProv});

  @override
  State<MatchmakingRadarDialog> createState() => MatchmakingRadarDialogState();
}

class MatchmakingRadarDialogState extends State<MatchmakingRadarDialog> {
  Timer? _pollTimer;
  Timer? _secTimer;
  int _remainingSec = 300; // 5 دقائق

  @override
  void initState() {
    super.initState();
    _secTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_remainingSec <= 1) {
        _timeoutCancel();
      } else {
        setState(() => _remainingSec--);
      }
    });
    _pollTimer =
        Timer.periodic(const Duration(seconds: 3), (_) => _checkMatch());
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _secTimer?.cancel();
    super.dispose();
  }

  Future<void> _checkMatch() async {
    try {
      final res =
          await QuizRepository.instance.challengeStatus(widget.challenge.id);
      if (!mounted) return;
      if (res['matched'] == true) {
        final ch = ChallengeModel.fromJson(
            Map<String, dynamic>.from(res['challenge']));
        Navigator.pop(context, ch);
      } else if (res['expired'] == true) {
        unawaited(_timeoutCancel());
      }
    } catch (e, st) {
      AppLog.error('matchmaking.check', e, st);
    }
  }

  Future<void> _timeoutCancel() async {
    _pollTimer?.cancel();
    _secTimer?.cancel();
    await QuizRepository.instance
        .cancelChallenge(widget.challenge.id)
        .catchError((_) => <String, dynamic>{});
    if (mounted) {
      showAppToast(
          context, 'انتهت مهلة الـ 5 دقائق ولم يضغط متسابق آخر. حاول مرة أخرى!',
          isError: true);
      Navigator.pop(context, null);
    }
  }

  Future<void> _manualCancel() async {
    _pollTimer?.cancel();
    _secTimer?.cancel();
    await QuizRepository.instance
        .cancelChallenge(widget.challenge.id)
        .catchError((_) => <String, dynamic>{});
    if (mounted) Navigator.pop(context, null);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final mins = (_remainingSec ~/ 60).toString().padLeft(2, '0');
    final secs = (_remainingSec % 60).toString().padLeft(2, '0');

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _manualCancel();
      },
      child: AlertDialog(
      title: const Text('جاري البحث في محافظات العراق 🇮🇶',
          textAlign: TextAlign.center),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 8),
          CircularProgressIndicator(color: c.primary),
          const SizedBox(height: 16),
          Text(
            '$mins:$secs',
            style: TextStyle(
                fontSize: 28, fontWeight: FontWeight.w800, color: c.primary),
          ),
          const SizedBox(height: 8),
          Text(
            'نبحث عن متسابق يضغط معك الآن من أنحاء العراق (${widget.myProv})…\nيُغلق البحث تلقائياً عند انتهاء 5 دقائق.',
            style: TextStyle(fontSize: 13, color: c.muted, height: 1.45),
            textAlign: TextAlign.center,
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: _manualCancel, child: const Text('إلغاء البحث')),
      ],
      ),
    );
  }
}
