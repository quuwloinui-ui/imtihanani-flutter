import 'package:imtihanani/core/utils/app_log.dart';

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../repositories/quiz_repository.dart';
import 'study_room/solo_clock.dart';

class StudyPulse extends StatefulWidget {
  const StudyPulse({
    super.key,
    required this.code,
    required this.page,
    required this.child,
  });
  final String code, page;
  final Widget child;
  @override
  State<StudyPulse> createState() => _StudyPulseState();
}

class _StudyPulseState extends State<StudyPulse> with WidgetsBindingObserver {
  late final Timer timer;
  bool visible = true, last = false;
  DateTime touch = DateTime.now();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    timer = Timer.periodic(const Duration(seconds: 45), (_) => send());
    send();
  }

  @override
  void didUpdateWidget(StudyPulse old) {
    super.didUpdateWidget(old);
    if (old.page != widget.page || old.code != widget.code) {
      touch = DateTime.now();
      send();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    visible = state == AppLifecycleState.resumed;
    if (visible) touch = DateTime.now();
    send();
  }

  Future<void> send() async {
    if (widget.code.isEmpty) return;
    final solo = SoloClock.forStudent(widget.code);
    final active =
        visible &&
        ((solo.running &&
                !solo.resting &&
                solo.remaining(DateTime.now().millisecondsSinceEpoch) > 0) ||
            const {
                  'local',
                  'st_try',
                  'ex',
                  'min',
                  'qa',
                  'notes',
                  'mistakes',
                  'min_sim',
                  'sr_notes',
                  'night_rev',
                  'sr',
                  'qz',
                  'ai',
                }.contains(widget.page) &&
                DateTime.now().difference(touch).inMinutes < 5);
    if (!active && !last) return;
    last = active;
    try {
      await QuizRepository.instance.api.post('study/pulse', {'active': active});
    } catch (error, stack) {
      AppLog.error('study_pulse', error, stack);
    }
  }

  @override
  void dispose() {
    timer.cancel();
    WidgetsBinding.instance.removeObserver(this);
    visible = false;
    send();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) {
      touch = DateTime.now();
      if (!last) send();
    },
    child: widget.child,
  );
}
