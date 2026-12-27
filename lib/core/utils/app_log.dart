import 'package:flutter/foundation.dart';

/// تسجيل مركزي للأخطاء بدل ابتلاعها بصمت.
/// اربط [sink] بـ Crashlytics أو Sentry عند الإنتاج، مثال:
/// AppLog.sink = (w, e, st) => FirebaseCrashlytics.instance.recordError(e, st, reason: w);
class AppLog {
  AppLog._();

  static void Function(String where, Object error, StackTrace? stack)? sink;
  static final List<String> _recent = <String>[];

  static List<String> get recent => List.unmodifiable(_recent);

  static void error(String where, Object error, [StackTrace? stack]) {
    final description =
        kDebugMode &&
            error is String &&
            RegExp(r'^[a-zA-Z_]{1,32}$').hasMatch(error)
        ? error
        : error.runtimeType.toString();
    final line = '[$where] $description';
    _recent.add(line);
    if (_recent.length > 50) _recent.removeAt(0);
    if (kDebugMode) debugPrint(line);
    if (stack != null && kDebugMode) {
      debugPrintStack(stackTrace: stack, maxFrames: 6);
    }
    try {
      sink?.call(where, error, stack);
    } catch (e, st) {
      // لا نعيد استدعاء sink حتى لا يؤدي عطل أداة التقارير إلى حلقة تسجيل.
      if (kDebugMode) debugPrint('AppLog sink failed');
      if (kDebugMode) debugPrintStack(stackTrace: st, maxFrames: 4);
    }
  }
}
