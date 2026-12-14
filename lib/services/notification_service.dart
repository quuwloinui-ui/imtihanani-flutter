import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../core/l10n/app_strings.dart';
import '../core/navigation/app_nav.dart';
import '../core/storage/prefs_storage.dart';
import '../core/utils/app_log.dart';
import '../core/utils/formatters.dart';
import '../models/exam_model.dart';
import '../models/submission_model.dart';
import '../repositories/exam_repository.dart';
import '../repositories/user_repository.dart';
import '../screens/chat/chat_screen.dart';
import '../screens/quiz/tournament_bracket_screen.dart';
import '../screens/quiz/conquest_map_screen.dart';
import '../screens/student/student_exam_detail_screen.dart';
import '../screens/student/student_exams_screen.dart';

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
  Map<String, dynamic>? _pendingOpenData;
  final Set<String> _subscribedTopics = <String>{};
  StreamSubscription<RemoteMessage>? _fgSub;
  StreamSubscription<RemoteMessage>? _openedSub;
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
    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: _onLocalNotificationTap,
    );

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
      // نُعطّل العرض التلقائي للتنبيه من النظام في المقدّمة حتى لا يتكرر مع showNow()
      await FirebaseMessaging.instance
          .setForegroundNotificationPresentationOptions(
        alert: false,
        badge: true,
        sound: false,
      );
      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      await _fgSub?.cancel();
      _fgSub = FirebaseMessaging.onMessage.listen((RemoteMessage msg) {
        final type = (msg.data['type'] ?? '').toString().trim();
        final examId = (msg.data['examId'] ?? '').toString().trim();
        if (type == 'grade' && examId.isNotEmpty) {
          unawaited(PrefsStorage.setString('ntf_graded_$examId', '1'));
        }
        final notif = msg.notification;
        final title = notif?.title ?? (msg.data['title'] ?? '').toString();
        final body = notif?.body ?? (msg.data['body'] ?? '').toString();
        if (title.isEmpty && body.isEmpty) return;
        showNow(
          id: (msg.messageId?.hashCode ?? DateTime.now().millisecondsSinceEpoch) & 0x7FFFFFFF,
          title: title.isNotEmpty ? title : AppStrings.appName,
          body: body,
          payload: msg.data.isNotEmpty ? jsonEncode(msg.data) : null,
        );
      });

      await _openedSub?.cancel();
      _openedSub = FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage msg) {
        unawaited(_openFromData(msg.data));
      });

      final initialMsg = await FirebaseMessaging.instance.getInitialMessage();
      if (initialMsg != null) {
        _pendingOpenData = Map<String, dynamic>.from(initialMsg.data);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if ((_boundUserCode ?? '').isNotEmpty) {
            final pending = _pendingOpenData;
            _pendingOpenData = null;
            if (pending != null) unawaited(_openFromData(pending));
          }
        });
      }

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

  /// تحليل بيانات الإشعار إلى مسار تنقل قابل للاختبار دون الاعتماد على Firebase.
  @visibleForTesting
  static Map<String, String>? routeFromData(Map<String, dynamic> data) {
    final type = (data['type'] ?? '').toString().trim();
    if (type == 'chat') {
      return <String, String>{
        'screen': 'chat',
        'room': (data['room'] ?? '').toString().trim(),
      };
    }
    if (type == 'grade' || type == 'exam') {
      return <String, String>{
        'screen': type,
        'examId': (data['examId'] ?? '').toString().trim(),
      };
    }
    if (type == 'tournament') {
      return <String, String>{
        'screen': 'tournament',
        'tournamentId': (data['tournamentId'] ?? '').toString().trim(),
      };
    }
    if (type == 'conquest') {
      return <String, String>{'screen': 'conquest'};
    }
    return null;
  }

  void _onLocalNotificationTap(NotificationResponse response) {
    final raw = response.payload;
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        unawaited(_openFromData(Map<String, dynamic>.from(decoded)));
      }
    } catch (e, st) {
      AppLog.error('notification_service.local_tap', e, st);
    }
  }

  Future<void> _openFromData(Map<String, dynamic> data) async {
    final route = routeFromData(data);
    if (route == null) return;
    final nav = AppNav.navigatorKey.currentState;
    if ((_boundUserCode ?? '').isEmpty || nav == null) {
      _pendingOpenData = Map<String, dynamic>.from(data);
      return;
    }
    final screen = route['screen'];
    if (screen == 'conquest') {
      await nav.push(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: 'ConquestMapScreen'),
          builder: (_) => const ConquestMapScreen(),
        ),
      );
      return;
    }
    if (screen == 'tournament') {
      final trnId = route['tournamentId'] ?? '';
      await nav.push(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: 'TournamentBracketScreen'),
          builder: (_) => TournamentBracketScreen(
            initialTournamentId: trnId.isNotEmpty ? trnId : null,
          ),
        ),
      );
      return;
    }
    if (screen == 'chat') {
      final room = route['room'] ?? '';
      await nav.push(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: 'ChatScreen'),
          builder: (_) => ChatScreen(
            initialRoomId: room.isNotEmpty ? room : null,
          ),
        ),
      );
      return;
    }
    if (screen == 'grade' || screen == 'exam') {
      final examId = route['examId'] ?? '';
      if (screen == 'grade' && examId.isNotEmpty) {
        await PrefsStorage.setString('ntf_graded_$examId', '1');
      }
      ExamModel? match;
      if (examId.isNotEmpty) {
        try {
          var res = await ExamRepository.instance.getExams();
          for (final ex in res.exams) {
            if (ex.id == examId) {
              match = ex;
              break;
            }
          }
          if (match == null) {
            res = await ExamRepository.instance.getExams(forceRefresh: true);
            for (final ex in res.exams) {
              if (ex.id == examId) {
                match = ex;
                break;
              }
            }
          }
        } catch (e, st) {
          AppLog.error('notification_service.open_exam', e, st);
        }
      }
      final currentNav = AppNav.navigatorKey.currentState;
      if (currentNav == null) return;
      if (match != null) {
        final targetExam = match;
        await currentNav.push(
          MaterialPageRoute<void>(
            settings: const RouteSettings(name: 'StudentExamDetailScreen'),
            builder: (_) => StudentExamDetailScreen(exam: targetExam),
          ),
        );
      } else {
        await currentNav.push(
          MaterialPageRoute<void>(
            settings: const RouteSettings(name: 'StudentExamsScreen'),
            builder: (_) => const StudentExamsScreen(),
          ),
        );
      }
    }
  }

  String _sanitizeTopic(String raw) =>
      raw.replaceAll(RegExp(r'[^a-zA-Z0-9_.~%-]'), '_');

  /// مزامنة اشتراكات المواضيع (FCM topics) مع مجموعات الطالب الحالية،
  /// وإلغاء الاشتراك من المجموعات التي أُزيل منها.
  Future<void> syncTopics(String role, List<String> gids) async {
    if (!_firebaseReady || kIsWeb) return;
    final desired = role == 'student'
        ? <String>{
            'students',
            for (final g in gids.where((x) => x.isNotEmpty).take(15))
              _sanitizeTopic('group_$g'),
          }
        : <String>{};
    try {
      for (final topic in _subscribedTopics.toList()) {
        if (!desired.contains(topic)) {
          await FirebaseMessaging.instance.unsubscribeFromTopic(topic);
          _subscribedTopics.remove(topic);
        }
      }
      for (final topic in desired) {
        if (!_subscribedTopics.contains(topic)) {
          await FirebaseMessaging.instance.subscribeToTopic(topic);
          _subscribedTopics.add(topic);
        }
      }
    } catch (e, st) {
      AppLog.error('notification_service.sync_topics', e, st);
    }
  }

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
      await syncTopics(role, gids);
      final pending = _pendingOpenData;
      if (pending != null) {
        _pendingOpenData = null;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          unawaited(_openFromData(pending));
        });
      }
    } catch (e, st) {
      AppLog.error('notification_service.bind', e, st);
    }
  }

  Future<void> unbindUser() async {
    _boundUserCode = null;
    _pendingOpenData = null;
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
    if (kIsWeb) return;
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
    String? payload,
  }) async {
    if (kIsWeb) return;
    await init();
    await _plugin.show(id, title, body, _details(), payload: payload);
  }

  /// جدولة إشعارات النظام المنبثقة لبداية الامتحان، قبل نهايته بساعة، ونهايته، وصدور النتيجة
  static const _scheduledExamsKey = 'scheduled_exam_ids';

  Future<void> syncExamNotifications({
    required List<ExamModel> exams,
    required Map<String, SubmissionModel> submissions,
    required int nowMs,
  }) async {
    if (kIsWeb) return;
    await init();
    final prevRaw = PrefsStorage.getString(_scheduledExamsKey);
    final prevIds = prevRaw
        .split(',')
        .map((x) => x.trim())
        .where((x) => x.isNotEmpty)
        .toSet();
    final currentIds = exams.map((e) => e.id).where((x) => x.isNotEmpty).toSet();
    for (final staleId in prevIds.difference(currentIds)) {
      await _plugin.cancel(_idFor(staleId, 'start'));
      await _plugin.cancel(_idFor(staleId, '1h'));
      await _plugin.cancel(_idFor(staleId, 'end'));
    }
    await PrefsStorage.setString(_scheduledExamsKey, currentIds.join(','));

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
      if (e.mins >= 60 && !(sub?.done ?? false)) {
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
            payload: jsonEncode({'type': 'grade', 'examId': e.id}),
          );
        }
      }
    }
  }
}
