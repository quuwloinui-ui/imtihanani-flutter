import 'dart:async';
import 'package:flutter/widgets.dart';
import '../../core/utils/app_log.dart';

/// مؤقت فحص ذكي يطيل الفاصل عند السكون ويتوقف تلقائياً في الخلفية
class SmartPoller with WidgetsBindingObserver {
  final Future<bool> Function() onPoll;
  final List<int> delaysSeconds;

  Timer? _timer;
  int _idleCount = 0;
  bool _running = false;
  bool _disposed = false;
  bool _paused = false;

  SmartPoller({
    required this.onPoll,
    this.delaysSeconds = const [20, 30, 45, 60, 90],
  });

  bool _started = false;
  bool _pendingTrigger = false;

  void start() {
    if (_disposed || _started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    _scheduleNext();
  }

  void triggerNow({bool resetIdle = true}) {
    if (_disposed || _paused) return;
    if (resetIdle) _idleCount = 0;
    if (_running) {
      _pendingTrigger = true;
      return;
    }
    _timer?.cancel();
    _execute();
  }

  void _scheduleNext() {
    if (_disposed || _paused || delaysSeconds.isEmpty) return;
    _timer?.cancel();
    final idx = _idleCount.clamp(0, delaysSeconds.length - 1);
    _timer = Timer(Duration(seconds: delaysSeconds[idx]), _execute);
  }

  Future<void> _execute() async {
    if (_disposed || _paused || _running) return;
    _running = true;
    try {
      final changed = await onPoll();
      _idleCount = changed ? 0 : _idleCount + 1;
    } catch (e, st) {
      AppLog.error('smart_poller', e, st);
      _idleCount++;
    } finally {
      _running = false;
      if (_pendingTrigger && !_disposed && !_paused) {
        _pendingTrigger = false;
        _execute();
      } else if (!_disposed && !_paused) {
        _scheduleNext();
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _paused = true;
      _timer?.cancel();
    } else if (state == AppLifecycleState.resumed) {
      final wasPaused = _paused;
      _paused = false;
      if (wasPaused) triggerNow(resetIdle: true);
    }
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
  }
}
