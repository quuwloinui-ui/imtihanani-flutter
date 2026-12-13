import 'package:flutter/foundation.dart';
import '../core/l10n/app_strings.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../core/config/app_config.dart';
import '../core/storage/prefs_storage.dart';
import '../core/utils/formatters.dart';
import '../models/exam_model.dart';
import '../models/submission_model.dart';
import '../core/utils/app_log.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  Future<void>? _initFuture;

  static const _channelId = 'imtihanani_exams_high';
  static const _channelName = 'تنبيهات الامتحانات والنتائج';

  /// آمن عند الاستدعاء المتزامن؛ يُنفَّذ مرة واحدة، ولا يُسقط التطبيق إن فشل (يُسجَّل ويمكن إعادة المحاولة).
  Future<void> init() =>
      _initFuture ??= _doInit().catchError((Object e, StackTrace st) {
        AppLog.error('notification_service.init', e, st);
        _initFuture = null;
      });

  Future<void> _doInit() async {
    if (kIsWeb) return;
    tz.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation('Asia/Baghdad'));
    } catch (e, st) {
      AppLog.error('notification_service', e, st);
    }

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const settings = InitializationSettings(android: androidInit, iOS: iosInit);
    await _plugin.initialize(settings);

    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.requestNotificationsPermission();

    if (AppConfig.oneSignalAppId.isNotEmpty) {
      OneSignal.initialize(AppConfig.oneSignalAppId);
      await OneSignal.Notifications.requestPermission(true);
    }
  }

  Future<void> bindUser(String userCode) async {
    if (AppConfig.oneSignalAppId.isEmpty || userCode.isEmpty) return;
    try {
      await OneSignal.login(userCode.toLowerCase());
    } catch (e, st) {
      AppLog.error('notification_service', e, st);
    }
  }

  Future<void> unbindUser() async {
    if (AppConfig.oneSignalAppId.isEmpty) return;
    try {
      await OneSignal.logout();
    } catch (e, st) {
      AppLog.error('notification_service', e, st);
    }
  }

  /// إعدادات الظهور كإشعار منبثق (Heads-Up) في شريط الإشعارات وشاشة القفل
  NotificationDetails _details() => const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          importance: Importance.max,
          priority: Priority.max,
          visibility: NotificationVisibility.public,
          ticker: AppStrings.appName,
          playSound: true,
          enableVibration: true,
          channelShowBadge: true,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBanner: true,
          presentList: true,
          presentBadge: true,
          presentSound: true,
        ),
      );

  int _idFor(String examId, String kind) {
    var hash = 0x811c9dc5;
    for (final unit in '$examId:$kind'.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0x7FFFFFFF;
    }
    return hash;
  }

  Future<void> _scheduleAt({
    required int id,
    required String title,
    required String body,
    required int targetMs,
    required int nowMs,
  }) async {
    if (targetMs <= nowMs + 2000) return;
    final scheduled =
        tz.TZDateTime.fromMillisecondsSinceEpoch(tz.local, targetMs);
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      scheduled,
      _details(),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  Future<void> showNow({
    required int id,
    required String title,
    required String body,
  }) async {
    await init();
    await _plugin.show(id, title, body, _details());
  }

  /// جدولة إشعارات النظام المنبثقة لبداية الامتحان، قبل نهايته بساعة، ونهايته، وصدور النتيجة
  Future<void> syncExamNotifications({
    required List<ExamModel> exams,
    required Map<String, SubmissionModel> submissions,
    required int nowMs,
  }) async {
    await init();
    for (final e in exams) {
      final sub = submissions[e.id];
      final endMs = e.start + e.mins * 60000;
      final oneHourBeforeEndMs = endMs - 3600000;

      // 1) بداية الامتحان
      await _scheduleAt(
        id: _idFor(e.id, 'start'),
        title: '📝 بدأ امتحان ${e.title}',
        body: 'الامتحان مفتوح الآن (${e.mins} دقيقة). ادخل لتسليم إجابتك.',
        targetMs: e.start,
        nowMs: nowMs,
      );

      // 2) قبل انتهاء الامتحان بساعة (إن لم ينهِ الطالب التسليم)
      if (e.mins > 60 && !(sub?.done ?? false)) {
        await _scheduleAt(
          id: _idFor(e.id, '1h'),
          title: '⏰ بقيت ساعة واحدة — ${e.title}',
          body: 'سارع بتصوير ورفع صفحات إجابتك قبل إغلاق الامتحان.',
          targetMs: oneHourBeforeEndMs,
          nowMs: nowMs,
        );
      } else {
        await _plugin.cancel(_idFor(e.id, '1h'));
      }

      // 3) نهاية الامتحان
      await _scheduleAt(
        id: _idFor(e.id, 'end'),
        title: '🏁 انتهى وقت امتحان ${e.title}',
        body: 'تم إغلاق التسليم. يمكنك الآن مراجعة الإجابة النموذجية.',
        targetMs: endMs,
        nowMs: nowMs,
      );

      // 4) عند تصحيح الدرجة وعرض النتيجة
      if (sub != null && sub.graded) {
        final key = 'ntf_graded_${e.id}';
        if (PrefsStorage.getString(key) != '1') {
          await PrefsStorage.setString(key, '1');
          await showNow(
            id: _idFor(e.id, 'graded'),
            title: '🎉 صدرت درجتك في ${e.title}',
            body:
                'حصلت على ${Formatters.formatNum(sub.total)} / ${Formatters.formatNum(e.maxScore)}. اضغط لمشاهدة ورقتك مصحّحة.',
          );
        }
      }
    }
  }
}
