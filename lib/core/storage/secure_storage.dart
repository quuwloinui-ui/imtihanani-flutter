import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/app_log.dart';

/// تخزين آمن ومشفّر للبيانات الحساسة (معرّف الجهاز ورمز الجلسة)
/// مع ترحيل تلقائي من SharedPreferences وتوافق كامل مع بيئة الاختبارات.
class SecureStorage {
  SecureStorage._();

  static const FlutterSecureStorage _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static final Map<String, String> _memoryCache = {};

  static Future<String> read(String key,
      {SharedPreferences? fallbackPrefs}) async {
    if (_memoryCache.containsKey(key)) {
      return _memoryCache[key] ?? '';
    }
    try {
      final val = await _storage.read(key: key);
      if (val != null && val.isNotEmpty) {
        _memoryCache[key] = val;
        return val;
      }
      // ترحيل تلقائي من SharedPreferences إن وُجدت قيمة قديمة
      final legacy = fallbackPrefs?.getString(key) ?? '';
      if (legacy.isNotEmpty) {
        await write(key, legacy);
        await fallbackPrefs?.remove(key);
        return legacy;
      }
      return '';
    } on MissingPluginException {
      return fallbackPrefs?.getString(key) ?? '';
    } catch (e, st) {
      AppLog.error('secure_storage.read', e, st);
      return fallbackPrefs?.getString(key) ?? '';
    }
  }

  static Future<void> write(String key, String value) async {
    if (value.isEmpty) {
      await delete(key);
      return;
    }
    _memoryCache[key] = value;
    try {
      await _storage.write(key: key, value: value);
    } on MissingPluginException {
      // في اختبارات الوحدات بدون قناة المنصة نكتفي بالذاكرة المؤقتة
    } catch (e, st) {
      AppLog.error('secure_storage.write', e, st);
    }
  }

  static Future<void> delete(String key) async {
    _memoryCache.remove(key);
    try {
      await _storage.delete(key: key);
    } on MissingPluginException {
      // تجاهل في بيئة الاختبارات
    } catch (e, st) {
      AppLog.error('secure_storage.delete', e, st);
    }
  }
}
