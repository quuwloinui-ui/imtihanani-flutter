import 'package:imtihanani/core/utils/app_log.dart';

import 'dart:convert';

import 'prefs_storage.dart';

class DailyStudyStat {
  final String dateKey;
  final String label;
  final int minutes;
  final int questions;

  const DailyStudyStat({
    required this.dateKey,
    required this.label,
    required this.minutes,
    required this.questions,
  });
}

class StudyStreakService {
  static const String _minsKey = 'study_streak_mins_v1';
  static const String _qsKey = 'study_streak_qs_v1';

  static String _dateKey(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static Map<String, int> _loadMap(String key) {
    final raw = PrefsStorage.getString(key);
    if (raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return decoded.map(
          (k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0),
        );
      }
    } catch (error, stack) {
      AppLog.error('study_streak_service', error, stack);
    }
    return {};
  }

  static Future<void> recordActivity({
    int minutes = 0,
    int questions = 0,
  }) async {
    final today = _dateKey(DateTime.now());
    if (minutes > 0) {
      final m = _loadMap(_minsKey);
      m[today] = (m[today] ?? 0) + minutes;
      await PrefsStorage.setString(_minsKey, jsonEncode(m));
    }
    if (questions > 0) {
      final q = _loadMap(_qsKey);
      q[today] = (q[today] ?? 0) + questions;
      await PrefsStorage.setString(_qsKey, jsonEncode(q));
    }
  }

  static int todayMinutes() =>
      _loadMap(_minsKey)[_dateKey(DateTime.now())] ?? 0;

  static int todayQuestions() =>
      _loadMap(_qsKey)[_dateKey(DateTime.now())] ?? 0;

  static int currentStreakDays() {
    final m = _loadMap(_minsKey);
    final q = _loadMap(_qsKey);
    var streak = 0;
    var day = DateTime.now();
    for (var i = 0; i < 365; i++) {
      final k = _dateKey(day);
      final active = (m[k] ?? 0) > 0 || (q[k] ?? 0) > 0;
      if (active) {
        streak++;
      } else if (i > 0) {
        break;
      }
      day = day.subtract(const Duration(days: 1));
    }
    return streak;
  }

  static List<DailyStudyStat> last7Days() {
    final m = _loadMap(_minsKey);
    final q = _loadMap(_qsKey);
    const weekdays = ['ن', 'ث', 'ر', 'خ', 'ج', 'س', 'ح'];
    final now = DateTime.now();
    final out = <DailyStudyStat>[];
    for (var i = 6; i >= 0; i--) {
      final dt = now.subtract(Duration(days: i));
      final k = _dateKey(dt);
      out.add(
        DailyStudyStat(
          dateKey: k,
          label: weekdays[(dt.weekday - 1) % 7],
          minutes: m[k] ?? 0,
          questions: q[k] ?? 0,
        ),
      );
    }
    return out;
  }
}
