import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/utils/app_log.dart';
import 'secure_storage.dart';

class PrefsStorage {
  static SharedPreferences? _prefs;
  static String? _dvCache;

  static Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
    // تحميل مسبق لمعرّف الجهاز من التخزين المشفّر (مع ترحيل القيمة القديمة إن وجدت)
    final secureDv = await SecureStorage.read('dv', fallbackPrefs: _prefs);
    if (secureDv.isNotEmpty) {
      _dvCache = secureDv;
    }
  }

  static String getString(String key) => _prefs?.getString(key) ?? '';

  static Future<void> setString(String key, String value) async {
    await saveString(key, value);
  }

  static Future<bool> saveString(String key, String value) async {
    if (_prefs == null) await init();
    final prefs = _prefs;
    if (prefs == null) return false;
    return value.isEmpty ? prefs.remove(key) : prefs.setString(key, value);
  }

  static String getDeviceId() {
    final cached = _dvCache;
    if (cached != null && cached.isNotEmpty) return cached;
    var dv = getString('dv');
    if (dv.isEmpty) {
      final rng = Random.secure();
      dv = List.generate(3, (_) => rng.nextInt(0xFFFFFFFF)).join('-');
    }
    _dvCache = dv;
    SecureStorage.write('dv', dv);
    return dv;
  }

  static List<String> getQuickPhrases() {
    try {
      final raw = getString('qc');
      if (raw.isEmpty) return [];
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.whereType<String>().take(12).toList();
      }
    } catch (e, st) {
      AppLog.error('prefs_storage', e, st);
    }
    return [];
  }

  static Future<void> setQuickPhrases(List<String> list) async {
    await setString(
      'qc',
      list.isEmpty ? '' : jsonEncode(list.take(12).toList()),
    );
  }

  static int getNewsSeen() => int.tryParse(getString('nwSeen')) ?? 0;
  static Future<void> setNewsSeen(int ts) => setString('nwSeen', ts.toString());

  static Map<String, int> getChatSeen() {
    try {
      final raw = getString('chSeen');
      if (raw.isEmpty) return {};
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return decoded.map(
          (k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0),
        );
      }
    } catch (e, st) {
      AppLog.error('prefs_storage', e, st);
    }
    return {};
  }

  static Future<void> setChatSeen(Map<String, int> map) async {
    await setString('chSeen', map.isEmpty ? '' : jsonEncode(map));
  }

  static bool hasCelebrated(String code, String examId) =>
      getString('cf_${code}_$examId') == '1';

  static Future<void> markCelebrated(String code, String examId) =>
      setString('cf_${code}_$examId', '1');

  static Future<void> clearUserSessionPrefs() async {
    await init();
    await SecureStorage.delete('tk');
    for (final k in ['tk', 'thm', 'thc', 'ink', 'qc', 'nwSeen', 'chSeen']) {
      await setString(k, '');
    }
    final keys = _prefs?.getKeys().toList() ?? const <String>[];
    for (final k in keys) {
      if (k.startsWith('cf_')) await _prefs?.remove(k);
    }
  }
}
