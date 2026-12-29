import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/app_config.dart';
import 'vault_bank.dart';

/// UTC calendar date representing the Baghdad day, independent of device zone.
DateTime baghdadDay(DateTime instant) {
  final local = instant.toUtc().add(const Duration(hours: 3));
  return DateTime.utc(local.year, local.month, local.day);
}

String dayCode(DateTime date) =>
    date.toIso8601String().substring(0, 10).replaceAll('-', '');

class VaultInvite {
  const VaultInvite(this.day, this.score);
  final DateTime day;
  // A friendly benchmark only. Never used as a score or as account data.
  final int? score;

  static VaultInvite? parse(Uri uri, DateTime today) {
    final value = uri.queryParameters['vault'];
    if (value == null) return null;
    final match = RegExp(r'^v1-([0-9]{8})-([0-9])$').firstMatch(value);
    if (match == null) return null;
    final date = DateTime.tryParse('${match[1]}T00:00:00Z');
    if (date == null || dayCode(date) != match[1]) return null;
    final age = today.difference(date).inDays;
    if (age < 0 || age > 6) return VaultInvite(today, null);
    return VaultInvite(date, int.parse(match[2]!));
  }

  Uri get link =>
      Uri.parse(AppConfig.baseUrl)
          .resolve('/')
          .replace(queryParameters: {'vault': 'v1-${dayCode(day)}-$score'});
}

typedef VaultLock = ({String subject, Riddle riddle, List<String> options});

// Fixed portable permutation. Products stay below the JS exact integer limit.
List<T> _mix<T>(List<T> source, int seed) {
  final result = source.toList();
  for (var i = result.length - 1; i > 0; i--) {
    seed = (seed * 48271) % 2147483647;
    final j = seed % (i + 1);
    final tmp = result[i];
    result[i] = result[j];
    result[j] = tmp;
  }
  return result;
}

List<VaultLock> locksFor(DateTime day) {
  final n = day.difference(DateTime.utc(2025)).inDays;
  final pair = (n - n % 2) ~/ 2;
  // Two consecutive days cover all six subjects. Keep the assignment
  // periodic so any rolling 40 days contain all 120 riddles exactly once.
  final subjects = _mix(List.generate(6, (i) => i), 901 + (pair % 20) * 97);
  return subjects.skip((n % 2) * 3).take(3).map((index) {
    final topic = vaultBank[index];
    final slot = (pair * 7 + index * 9) % 20;
    final group = topic.groups[slot % 5];
    return (
      subject: topic.subject,
      riddle: group[slot ~/ 5],
      options: _mix(
        group.map((q) => q.answer).toList(),
        31 + n * 263 + index * 13,
      ),
    );
  }).toList();
}

class VaultRound {
  VaultRound(this.day, [String history = '']) : locks = locksFor(day) {
    // Rebuild from valid actions only, never trust stored totals.
    if (history.length <= 12) {
      for (final event in history.split('')) {
        if (!play(event)) break;
      }
    }
  }
  final DateTime day;
  final List<VaultLock> locks;
  final scores = <int>[];
  final wrong = <int>{};
  int index = 0;
  int keys = 3;
  String history = '';
  bool get complete => scores.length == 3;
  bool get summary => index == 3;
  bool get revealed => scores.length > index;
  VaultLock get current => locks[index];
  int get total => scores.fold(0, (a, b) => a + b);
  String get shareText {
    final link = VaultInvite(day, total).link;
    return 'خزنة السادس | امتحاناتي\nجمعت $total من 9 مفاتيح. شكد تگدر تجمع؟\n'
        'جرّب نفس الألغاز بدون تسجيل 👇\n$link';
  }

  // h = hint, n = continue, 0..3 = an option. Mistakes also unlock a clue.
  bool play(String event) {
    if (summary) return false;
    if (revealed) {
      if (event != 'n') return false;
      index++;
      keys = 3;
      wrong.clear();
    } else if (event == 'h') {
      if (keys <= 1) return false;
      keys--;
    } else {
      final i = int.tryParse(event);
      if (event.length != 1 ||
          i == null ||
          i < 0 ||
          i > 3 ||
          wrong.contains(i)) {
        return false;
      }
      if (current.options[i] == current.riddle.answer) {
        scores.add(keys);
      } else {
        wrong.add(i);
        if (--keys == 0) scores.add(0);
      }
    }
    history += event;
    return true;
  }
}

/// Seven rotating slots per local profile, also usable without a network.
class VaultStore {
  VaultStore(this.prefs, this.profile);
  final SharedPreferences prefs;
  final String profile;
  String _key(DateTime d) => 'vault.v1.$profile.${d.weekday}';
  VaultRound read(DateTime d) {
    final raw = prefs.getString(_key(d)) ?? '';
    final prefix = '${dayCode(d)}:';
    return VaultRound(
      d,
      raw.startsWith(prefix) ? raw.substring(prefix.length) : '',
    );
  }

  Future<bool> save(VaultRound round) => prefs.setString(
    _key(round.day),
    '${dayCode(round.day)}:${round.history}',
  );
  int week(DateTime day) => List.generate(
    7,
    (i) => day.subtract(Duration(days: i)),
  ).where((d) => read(d).complete).length;
}
