import 'dart:convert';
import '../../core/storage/prefs_storage.dart';

/// The view only samples the clock. Navigation never owns or stops the session.
class SoloClock {
  SoloClock(this.owner);
  final String owner;
  static final _sessions = <String, SoloClock>{};
  static SoloClock forStudent(String code) => _sessions.putIfAbsent(code,
      () => SoloClock.restore(code, PrefsStorage.getString('solo3_$code')));
  int? startedAt;
  int carriedMs = 0,
      duration = 1500,
      method = 0,
      customStudy = 35,
      customBreak = 7,
      sessions = 0,
      minutes = 0;
  bool resting = false;
  String subject = '';
  bool get running => startedAt != null;
  bool get underway => running || carriedMs > 0;
  int elapsed(int now) =>
      carriedMs +
      (startedAt == null ? 0 : (now - startedAt!).clamp(0, duration * 1000));
  int remaining(int now) =>
      (duration - elapsed(now) ~/ 1000).clamp(0, duration);
  void toggle(int now) {
    if (running) {
      carriedMs = elapsed(now);
      startedAt = null;
    } else {
      startedAt = now;
    }
  }

  void reset(int seconds) {
    startedAt = null;
    carriedMs = 0;
    duration = seconds;
  }

  String encode() => jsonEncode({
        'start': startedAt,
        'elapsed': carriedMs,
        'duration': duration,
        'method': method,
        'study': customStudy,
        'break': customBreak,
        'rest': resting,
        'subject': subject,
        'count': sessions,
        'minutes': minutes
      });
  Future<void> save() => PrefsStorage.setString('solo3_$owner', encode());
  factory SoloClock.restore(String code, String raw) {
    if (raw.isEmpty) return SoloClock(code);
    try {
      final d = jsonDecode(raw);
      return SoloClock(code)
        ..startedAt = d['start']
        ..carriedMs = d['elapsed']
        ..duration = d['duration']
        ..method = d['method']
        ..customStudy = d['study']
        ..customBreak = d['break']
        ..resting = d['rest']
        ..subject = d['subject']
        ..sessions = d['count']
        ..minutes = d['minutes'];
    } catch (_) {
      return SoloClock(code);
    }
  }
}
