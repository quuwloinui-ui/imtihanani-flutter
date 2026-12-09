import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../core/utils/app_log.dart';
import '../../../models/quiz_model.dart';
import '../../../repositories/quiz_repository.dart';
import '../../../widgets/status_tag.dart';

class ChallengeRoomDialog extends StatefulWidget {
  final ChallengeModel challenge;
  final String myCode;
  const ChallengeRoomDialog({
    super.key,
    required this.challenge,
    required this.myCode,
  });

  @override
  State<ChallengeRoomDialog> createState() => _ChallengeRoomDialogState();
}

class _ChallengeRoomDialogState extends State<ChallengeRoomDialog> {
  late ChallengeModel _ch;
  Timer? _pollTimer;
  bool _cancelling = false;

  @override
  void initState() {
    super.initState();
    _ch = widget.challenge;
    _enterAndPoll();
  }

  Future<void> _enterAndPoll() async {
    try {
      final res = await QuizRepository.instance.enterChallenge(_ch.id);
      if (!mounted) return;
      if (res['challenge'] is Map) {
        _ch = ChallengeModel.fromJson(
            Map<String, dynamic>.from(res['challenge']));
      }
      if (res['bothReady'] == true || _ch.bothReady) {
        Navigator.pop(context, _ch);
        return;
      }
      setState(() {});
    } catch (e, st) {
      AppLog.error('challenge_room.enter', e, st);
      if (mounted) {
        showAppToast(context, e.toString(), isError: true);
        Navigator.pop(context, null);
        return;
      }
    }
    _pollTimer =
        Timer.periodic(const Duration(seconds: 2), (_) => _checkStatus());
  }

  Future<void> _checkStatus() async {
    try {
      final res = await QuizRepository.instance.challengeStatus(_ch.id);
      if (!mounted) return;
      if (res['challenge'] is Map) {
        final updated = ChallengeModel.fromJson(
            Map<String, dynamic>.from(res['challenge']));
        _ch = updated;
        if (updated.status == 'declined' || updated.status == 'cancelled') {
          _pollTimer?.cancel();
          showAppToast(context, 'تم رفض أو إلغاء التحدي', isError: true);
          Navigator.pop(context, null);
          return;
        }
        if (res['bothReady'] == true || updated.bothReady) {
          _pollTimer?.cancel();
          Navigator.pop(context, updated);
          return;
        }
        setState(() {});
      }
    } catch (e, st) {
      AppLog.error('challenge_room.poll', e, st);
    }
  }

  Future<void> _leaveOrCancel() async {
    setState(() => _cancelling = true);
    _pollTimer?.cancel();
    if (!_ch.bothReady) {
      await QuizRepository.instance
          .cancelChallenge(_ch.id)
          .catchError((_) => <String, dynamic>{});
    }
    if (mounted) Navigator.pop(context, null);
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    return AlertDialog(
      title: const Text('غرفة التحدي المباشر ⚔️', textAlign: TextAlign.center),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _ch.quizTitle,
            style: TextStyle(fontWeight: FontWeight.w700, color: c.primary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          _PlayerRoomTile(
            name: _ch.fromName,
            inRoom: _ch.fromInRoom,
            colors: c,
          ),
          const SizedBox(height: 8),
          _PlayerRoomTile(
            name: _ch.toName,
            inRoom: _ch.toInRoom,
            colors: c,
          ),
          const SizedBox(height: 14),
          const CircularProgressIndicator(),
          const SizedBox(height: 10),
          Text(
            'لن يبدأ التحدي إلا بعد دخول الحسابين معاً إلى غرفة التحدي…',
            style: TextStyle(fontSize: 12.5, color: c.muted, height: 1.45),
            textAlign: TextAlign.center,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _cancelling ? null : _leaveOrCancel,
          child: const Text('إلغاء ومغادرة الغرفة'),
        ),
      ],
    );
  }
}

class _PlayerRoomTile extends StatelessWidget {
  const _PlayerRoomTile({
    required this.name,
    required this.inRoom,
    required this.colors,
  });
  final String name;
  final bool inRoom;
  final AppThemeColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: inRoom ? colors.primarySoft : colors.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: inRoom ? colors.primary : colors.border),
      ),
      child: Row(
        children: [
          Icon(
            inRoom ? Icons.check_circle_rounded : Icons.hourglass_top_rounded,
            color: inRoom ? colors.ok : colors.muted,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              name,
              style: const TextStyle(fontWeight: FontWeight.w700),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          StatusTag(
            inRoom ? 'داخل الغرفة' : 'بانتظار الدخول',
            tone: inRoom ? TagTone.green : TagTone.orange,
          ),
        ],
      ),
    );
  }
}
