import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/theme_provider.dart';
import '../../../core/utils/app_log.dart';
import '../../../models/quiz_model.dart';
import '../../../repositories/quiz_repository.dart';
import '../../../widgets/status_tag.dart';

enum SearchExit { practice }

class MatchmakingRadarDialog extends StatefulWidget {
  final ChallengeModel challenge;
  final String myProv;
  final int Function()? nowMs;
  const MatchmakingRadarDialog({
    super.key,
    required this.challenge,
    required this.myProv,
    this.nowMs,
  });

  @override
  State<MatchmakingRadarDialog> createState() => MatchmakingRadarDialogState();
}

class MatchmakingRadarDialogState extends State<MatchmakingRadarDialog> {
  bool _polling = false, _closing = false;
  Timer? _pollTimer;
  Timer? _secTimer;
  late int _remainingSec;
  late final int _deadline;
  bool _offline = false;
  int get now => widget.nowMs?.call() ?? DateTime.now().millisecondsSinceEpoch;
  int get seconds => ((_deadline - now) / 1000).ceil().clamp(0, 300);
  @override
  void initState() {
    super.initState();
    _deadline = widget.challenge.expiresAt ?? now + 300000;
    _remainingSec = seconds;
    _startPolling();
  }

  void _startPolling() {
    _secTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _closing) return;
      if (seconds == 0) {
        unawaited(_timeoutCancel());
      } else {
        setState(() => _remainingSec = seconds);
      }
    });
    _pollTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => _checkMatch(),
    );
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _secTimer?.cancel();
    super.dispose();
  }

  Future<void> _checkMatch() async {
    if (_polling ||
        _closing ||
        !mounted ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    _polling = true;
    try {
      final res = await QuizRepository.instance.challengeStatus(
        widget.challenge.id,
      );
      if (!mounted || _closing) return;
      if (_offline) setState(() => _offline = false);
      if (res['challenge']?['status'] == 'cancelled') {
        _closing = true;
        Navigator.pop(context);
        return;
      }
      if (res['matched'] == true) {
        final ch = ChallengeModel.fromJson(
          Map<String, dynamic>.from(res['challenge']),
        );
        _closing = true;
        _pollTimer?.cancel();
        _secTimer?.cancel();
        Navigator.pop(context, ch);
      } else if (res['expired'] == true) {
        unawaited(_timeoutCancel());
      }
    } catch (e, st) {
      if (mounted && !_closing && !_offline) setState(() => _offline = true);
      AppLog.error('matchmaking.check', e, st);
    } finally {
      _polling = false;
    }
  }

  Future<void> _timeoutCancel() => _cancel(true);
  Future<void> _manualCancel() => _cancel(false);
  Future<void> _cancel(bool expired, {bool practice = false}) async {
    if (!mounted || _closing) return;
    setState(() => _closing = true);
    _pollTimer?.cancel();
    _secTimer?.cancel();
    final id = widget.challenge.id;
    try {
      final result = await QuizRepository.instance
          .cancelChallenge(id)
          .timeout(const Duration(seconds: 5));
      if (!mounted) return;
      if (result['cancelled'] != true) throw StateError('check status');
      if (expired) showAppToast(context, 'انتهى البحث. يمكنك المحاولة مجدداً.');
      Navigator.pop(context, practice ? SearchExit.practice : null);
    } catch (e, st) {
      AppLog.error('matchmaking.cancel', e, st);
      if (!mounted) return;
      try {
        final state = await QuizRepository.instance
            .challengeStatus(id)
            .timeout(const Duration(seconds: 4));
        if (!mounted) return;
        if (state['matched'] == true) {
          Navigator.pop(
            context,
            ChallengeModel.fromJson(
              Map<String, dynamic>.from(state['challenge']),
            ),
          );
          return;
        }
        if (state['expired'] == true ||
            state['challenge']?['status'] == 'cancelled') {
          Navigator.pop(context, practice ? SearchExit.practice : null);
          return;
        }
      } catch (err, stack) {
        AppLog.error('matchmaking.verify', err, stack);
      }
      if (!mounted) return;
      showAppToast(
        context,
        'لم يتأكد الإلغاء. راجع المبارزات قبل بدء جولة أخرى.',
        isError: true,
      );
      Navigator.pop(context);
    }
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
        scrollable: true,
        title: const Text(
          'جاري البحث في محافظات العراق 🇮🇶',
          textAlign: TextAlign.center,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            CircularProgressIndicator(color: c.primary),
            const SizedBox(height: 16),
            Text(
              '$mins:$secs',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: c.primary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _closing
                  ? 'نتحقق من حالة البحث…'
                  : _offline
                  ? 'ضعف الاتصال، نحاول استعادة البحث…'
                  : 'نبحث عن متسابق يضغط معك الآن من أنحاء العراق (${widget.myProv})…\nيُغلق البحث تلقائياً عند انتهاء 5 دقائق.',
              style: TextStyle(fontSize: 13, color: c.muted, height: 1.45),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _closing ? null : () => _cancel(false, practice: true),
            child: const Text('إلغاء والانتقال للتدريب الفردي'),
          ),
          TextButton(
            onPressed: _closing ? null : _manualCancel,
            child: const Text('إلغاء البحث'),
          ),
        ],
      ),
    );
  }
}
