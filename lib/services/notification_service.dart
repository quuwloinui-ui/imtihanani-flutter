import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../core/l10n/app_strings.dart';
import '../core/storage/prefs_storage.dart';
import '../core/utils/app_log.dart';
import '../core/utils/formatters.dart';
import '../models/exam_model.dart';
import '../models/submission_model.dart';
import '../repositories/user_repository.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (_) {}
}

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  Future<void>? _initFuture;
  bool _firebaseReady = false;
  String? _boundUserCode;
  final Set<String> _subscribedTopics = <String>{};
  StreamSubscription<RemoteMessage>? _fgSub;
  StreamSubscription<String>? _tokenSub;

  static const _channelId = 'imtihanani_exams_high';
  static const _channelName = 'تنبيهات الامتحانات والنتائج';

  /// آمن عند الاستدعاء المتزامن؛ يُنفَّذ مرة واحدة، ولا يُسقط التطبيق إن فشل.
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
    await androidPlugin?.createNotificationChannel(
      const AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: 'إشعارات الامتحانات، الدرجات، الدردشة والتبليغات',
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
      ),
    );

    await _initFirebaseMessaging();
  }

  Future<void> _initFirebaseMessaging() async {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      _firebaseReady = true;
    } catch (e, st) {
      // التطبيق يستمر بالإشعارات المحلية حتى لو لم يُضف google-services.json بعد
      _firebaseReady = false;
      AppLog.error('notification_service.firebase_init', e, st);
      return;
    }

    try {
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
      await FirebaseMessaging.instance
          .setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      await _fgSub?.cancel();
      _fgSub = FirebaseMessaging.onMessage.listen((RemoteMessage msg) {
        final notif = msg.notification;
        final title = notif?.title ?? (msg.data['title'] ?? '').toString();
        final body = notif?.body ?? (msg.data['body'] ?? '').toString();
        if (title.isEmpty && body.isEmpty) return;
        showNow(
          id: msg.messageId?.hashCode ?? DateTime.now().millisecondsSinceEpoch,
          title: title.isNotEmpty ? title : AppStrings.appName,
          body: body,
        );
      });

      await _tokenSub?.cancel();
      _tokenSub =
          FirebaseMessaging.instance.onTokenRefresh.listen((String newToken) {
        if ((_boundUserCode ?? '').isEmpty || newToken.isEmpty) return;
        UserRepository.instance
            .registerPushToken(
              newToken,
              platform: defaultTargetPlatform.name,
            )
            .catchError((Object e, StackTrace st) {
          AppLog.error('notification_service.token_refresh', e, st);
          return <String, dynamic>{};
        });
      });
    } catch (e, st) {
      AppLog.error('notification_service.fcm_setup', e, st);
    }
  }

  String _sanitizeTopic(String raw) =>
      raw.replaceAll(RegExp(r'[^a-zA-Z0-9_.~%-]'), '_');

  Future<void> bindUser(
    String userCode, {
    String role = 'student',
    List<String> gids = const [],
  }) async {
    if (userCode.isEmpty) return;
    _boundUserCode = userCode.toLowerCase();
    await init();
    if (!_firebaseReady || kIsWeb) return;

    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await UserRepository.instance.registerPushToken(
          token,
          platform: defaultTargetPlatform.name,
        );
      }
      if (role == 'student') {
        final desired = <String>{
          'students',
          for (final g in gids.where((x) => x.isNotEmpty).take(15))
            _sanitizeTopic('group_$g'),
        };
        for (final topic in desired) {
          if (!_subscribedTopics.contains(topic)) {
            await FirebaseMessaging.instance.subscribeToTopic(topic);
            _subscribedTopics.add(topic);
          }
        }
      }
    } catch (e, st) {
      AppLog.error('notification_service.bind', e, st);
    }
  }

  Future<void> unbindUser() async {
    _boundUserCode = null;
    if (!_firebaseReady || kIsWeb) return;

    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await UserRepository.instance.unregisterPushToken(token);
      }
    } catch (e, st) {
      AppLog.error('notification_service.unbind_token', e, st);
    }

    try {
      for (final topic in _subscribedTopics.toList()) {
        await FirebaseMessaging.instance.unsubscribeFromTopic(topic);
      }
      _subscribedTopics.clear();
    } catch (e, st) {
      AppLog.error('notification_service.unbind_topics', e, st);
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
