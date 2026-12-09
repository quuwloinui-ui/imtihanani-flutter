import 'package:intl/intl.dart';
import 'app_log.dart';

class Formatters {
  static String formatDateTime(int ms) {
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    try {
      return DateFormat('EEE، d MMM hh:mm a', 'ar').format(dt);
    } catch (e, st) {
      AppLog.error('formatDateTime.arabic', e, st);
      return DateFormat('yyyy/MM/dd HH:mm').format(dt);
    }
  }

  static String formatDay(int ms) {
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    return dt.day.toString();
  }

  static String formatMonthShort(int ms) {
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    try {
      return DateFormat('MMM', 'ar').format(dt);
    } catch (e, st) {
      AppLog.error('formatMonthShort.arabic', e, st);
      return dt.month.toString();
    }
  }

  static String formatWeekdayTime(int ms) {
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    try {
      return '${DateFormat('EEEE', 'ar').format(dt)} ${DateFormat('hh:mm a', 'ar').format(dt)}';
    } catch (e, st) {
      AppLog.error('formatWeekdayTime.arabic', e, st);
      return DateFormat('HH:mm').format(dt);
    }
  }

  static String formatClock(int ms) {
    final clamped = ms < 0 ? 0 : ms;
    final s = clamped ~/ 1000;
    final h = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    final x = s % 60;
    final mm = m.toString().padLeft(2, '0');
    final xx = x.toString().padLeft(2, '0');
    return h > 0 ? '$h:$mm:$xx' : '$mm:$xx';
  }

  static String formatNum(num? v) {
    if (v == null) return '—';
    final r = (v * 10).round() / 10;
    return r == r.roundToDouble() ? r.toInt().toString() : r.toString();
  }

  static String expiryText(int? expMs) {
    if (expMs == null || expMs <= 0) return '';
    final now = DateTime.now().millisecondsSinceEpoch;
    if (expMs <= now) return 'انتهى الكود';
    final dt = DateTime.fromMillisecondsSinceEpoch(expMs);
    try {
      return 'ينتهي ${DateFormat('d MMM yyyy', 'ar').format(dt)}';
    } catch (e, st) {
      AppLog.error('expiryText.arabic', e, st);
      return 'ينتهي ${dt.year}-${dt.month}-${dt.day}';
    }
  }

  static String verdict(int pct) {
    if (pct >= 90) return 'ممتاز 🌟';
    if (pct >= 80) return 'جيد جداً 🎉';
    if (pct >= 65) return 'جيد 👍';
    if (pct >= 50) return 'مقبول';
    return 'يحتاج إلى مراجعة 💪';
  }
}
