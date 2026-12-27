import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../network/api_client.dart';
import 'app_log.dart';

/// يرسل أعطال التطبيق إلى الخادم (`/api/client-log`) ليظهر السجل في Cloudflare Workers Logs.
/// لا يرسل بيانات شخصية: اسم الموضع ونوع الخطأ فقط في الإنتاج.
/// محدود بالمعدل (واحد كل 30 ثانية، وحد أقصى 10 تقارير في الجلسة) ويتجاهل التكرار.
class RemoteErrorReporter {
  RemoteErrorReporter._();

  static const Duration _minGap = Duration(seconds: 30);
  static const int _maxPerSession = 10;
  static const String _version = AppConfig.appVersion;

  static final Set<String> _seen = <String>{};
  static DateTime? _last;
  static int _sent = 0;
  static bool _sending = false;

  /// يربط [AppLog.sink]. لا يعمل في وضع debug حتى لا تُملأ السجلات أثناء التطوير.
  static void install() {
    if (kDebugMode) return;
    AppLog.sink = (where, error, stack) =>
        report(where, error.runtimeType.toString(), null);
  }

  @visibleForTesting
  static void resetForTest() {
    _seen.clear();
    _last = null;
    _sent = 0;
    _sending = false;
  }

  static Future<void> report(
    String where,
    Object error,
    StackTrace? stack, {
    Future<void> Function(Map<String, dynamic> body)? sender,
    DateTime? now,
  }) async {
    final t = now ?? DateTime.now();
    final text = error.toString();
    final key = '$where|${text.length > 120 ? text.substring(0, 120) : text}';
    if (_sending || _sent >= _maxPerSession || _seen.contains(key)) return;
    if (_last != null && t.difference(_last!) < _minGap) return;
    _sending = true;
    try {
      String redact(String input) => input.replaceAll(
        RegExp(
          r'(Bearer\s+|tk=|code=|password=|cookie=)\S+',
          caseSensitive: false,
        ),
        r'$1[REDACTED]',
      );
      final cleanErr = redact(text);
      final safeErr = cleanErr.length > 1000
          ? cleanErr.substring(0, 1000)
          : cleanErr;
      final rawStack = redact(stack?.toString() ?? '');
      final safeStack = rawStack.length > 4000
          ? rawStack.substring(0, 4000)
          : rawStack;
      final body = <String, dynamic>{
        'where': where,
        'error': safeErr,
        'stack': safeStack,
        'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
        'version': _version,
      };
      if (sender != null) {
        await sender(body);
      } else {
        await ApiClient.instance.post('client-log', body);
      }
      _seen.add(key);
      _last = t;
      _sent++;
    } catch (e, st) {
      // فشل الإرسال لا يجوز أن يسبب حلقة تسجيل جديدة.
      if (kDebugMode) debugPrint('RemoteErrorReporter send failed');
      if (kDebugMode) debugPrintStack(stackTrace: st, maxFrames: 4);
    } finally {
      _sending = false;
    }
  }
}
