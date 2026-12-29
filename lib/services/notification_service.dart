import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../core/l10n/app_strings.dart';
import '../core/storage/prefs_storage.dart';
import '../core/utils/app_log.dart';

import '../models/exam_model.dart';
import '../models/submission_model.dart';
import '../repositories/user_repository.dart';
import 'notifications/notification_route_parser.dart';
import 'notifications/fcm_notification_receiver.dart';
import 'notifications/local_notification_presenter.dart';
import 'notifications/notification_navigation_handler.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (error, stack) {
    AppLog.error('notification_service', error, stack);
  }
}

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final LocalNotificationPresenter _localNotifications =
      LocalNotificationPresenter();
  final FcmNotificationReceiver _fcmReceiver = FcmNotificationReceiver();
  final NotificationNavigationHandler _navigation =
      NotificationNavigationHandler();
  Future<void>? _initFuture;
  bool _firebaseReady = false;
  String? _boundUserCode;
  // يتغير عند تسجيل الخروج لإيقاف أي جدولة ما زالت قيد التنفيذ.
  int _session = 0;
  bool _launchChecked = false;
  Map<String, dynamic>? _pendingOpenData;
  static const categories = {
    'conquest': 'حرب المحافظات',
    'royale': 'الباتل رويال',
    'tournament': 'البطولات',
    'raid': 'غارات الفصول',
  };
  static String _muteKey(String code, String type) =>
      'mute_${code.toLowerCase()}_$type';
  static bool enabled(String code, String type) =>
      PrefsStorage.getString(_muteKey(code, type)) != '1';
  Future<void> setCategory(
    String code,
    List<String> gids,
    String type,
    bool value,
  ) async {
    if (!categories.containsKey(type)) return;
    await PrefsStorage.setString(_muteKey(code, type), value ? '' : '1');
    if (_boundUserCode == code.toLowerCase()) {
      unawaited(
        syncTopics('student', gids).catchError((Object e, StackTrace st) {
          AppLog.error('notifications.background', e, st);
        }),
      );
    }
  }

  Future<void> _topicQueue = Future.value();
  final Set<String> _subscribedTopics = <String>{};

  /// آمن عند الاستدعاء المتزامن؛ يُنفَّذ مرة واحدة، ولا يُسقط التطبيق إن فشل.
  Future<void> init() =>
      _initFuture ??= _doInit().catchError((Object e, StackTrace st) {
        AppLog.error('notification_service.init', e, st);
        _initFuture = null;
      });

  Future<void> _doInit() async {
    if (kIsWeb) return;
    await _localNotifications.initialize(onTap: _onLocalNotificationTap);
    await _readLaunchNotification();

    await _initFirebaseMessaging();
  }

  /// النقر على إشعار محلي والتطبيق مغلق لا يمر عبر onTap.
  Future<void> _readLaunchNotification() async {
    if (_launchChecked) return;
    _launchChecked = true;
    try {
      final response = await _localNotifications.launchResponse();
      if (response != null) _onLocalNotificationTap(response);
    } catch (e, st) {
      AppLog.error('notification_service.launch_details', e, st);
    }
  }

  void _openPending() {
    final pending = _pendingOpenData;
    if (pending == null) return;
    _pendingOpenData = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_openFromData(pending));
    });
    WidgetsBinding.instance.ensureVisualUpdate();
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

      await _fcmReceiver.start(
        onForegroundMessage: _handleForegroundMessage,
        onMessageOpened: (msg) => unawaited(_openFromData(msg.data)),
        onTokenRefresh: _handleTokenRefresh,
      );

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
    } catch (e, st) {
      AppLog.error('notification_service.fcm_setup', e, st);
    }
  }

  final _seen = <String>{};
  void _handleForegroundMessage(RemoteMessage msg) {
    if (_boundUserCode == null) return;
    final messageId = msg.messageId;
    if (messageId != null) {
      if (!_seen.add(messageId)) return;
      if (_seen.length > 100) _seen.remove(_seen.first);
    }
    final type = (msg.data['type'] ?? '').toString().trim();
    if (categories.containsKey(type) && !enabled(_boundUserCode ?? '', type)) {
      return;
    }
    final examId = (msg.data['examId'] ?? '').toString().trim();
    if (type == 'grade' && examId.isNotEmpty) {
      unawaited(
        PrefsStorage.setString('ntf_graded_${_boundUserCode}_$examId', '1'),
      );
    }
    final notif = msg.notification;
    final title = notif?.title ?? (msg.data['title'] ?? '').toString();
    final body = notif?.body ?? (msg.data['body'] ?? '').toString();
    if (title.isEmpty && body.isEmpty) return;
    unawaited(
      _localNotifications.show(
        id:
            (msg.messageId?.hashCode ?? DateTime.now().millisecondsSinceEpoch) &
            0x7FFFFFFF,
        title: title.isNotEmpty ? title : AppStrings.appName,
        body: body,
        payload: msg.data.isNotEmpty ? jsonEncode(msg.data) : null,
      ),
    );
  }

  void _handleTokenRefresh(String newToken) {
    if ((_boundUserCode ?? '').isEmpty || newToken.isEmpty) return;
    UserRepository.instance
        .registerPushToken(newToken, platform: defaultTargetPlatform.name)
        .catchError((Object e, StackTrace st) {
          AppLog.error('notification_service.token_refresh', e, st);
          return <String, dynamic>{};
        });
  }

  /// تحليل بيانات الإشعار إلى مسار تنقل قابل للاختبار دون الاعتماد على Firebase.
  @visibleForTesting
  static Map<String, String>? routeFromData(Map<String, dynamic> data) =>
      NotificationRouteParser.parse(data);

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
    final nav = _navigation.navigator;
    if ((_boundUserCode ?? '').isEmpty || nav == null) {
      _pendingOpenData = Map<String, dynamic>.from(data);
      return;
    }
    await _navigation.open(route);
  }

  String _sanitizeTopic(String raw) =>
      raw.replaceAll(RegExp(r'[^a-zA-Z0-9_.~%-]'), '_');

  /// مزامنة اشتراكات المواضيع (FCM topics) مع مجموعات الطالب الحالية،
  /// وإلغاء الاشتراك من المجموعات التي أُزيل منها.
  String _province = '';
  static const _provinces = [
    'بغداد',
    'البصرة',
    'نينوى',
    'أربيل',
    'كركوك',
    'النجف',
    'كربلاء',
    'بابل',
    'الأنبار',
    'ديالى',
    'ذي قار',
    'واسط',
    'ميسان',
    'صلاح الدين',
    'المثنى',
    'القادسية',
    'دهوك',
    'السليمانية',
  ];
  Future<void> syncTopics(
    String role,
    List<String> gids, {
    bool report = false,
    String? province,
  }) {
    if (province != null) _province = province;
    final code = _boundUserCode;
    final next = _topicQueue.then((_) async {
      if (code == null || code != _boundUserCode) return;
      await _syncTopics(role, gids, code, report);
    });
    _topicQueue = next.catchError((Object _) {});
    return next;
  }

  Future<void> _syncTopics(
    String role,
    List<String> gids,
    String code,
    bool report,
  ) async {
    if (!_firebaseReady || kIsWeb) return;
    final desired = role == 'student'
        ? <String>{
            'students',
            for (final type in categories.keys)
              if (type != 'conquest' && enabled(code, type)) 'students_$type',
            if (enabled(code, 'conquest') && _provinces.contains(_province))
              'students_conquest_${_provinces.indexOf(_province)}',
            for (final g in gids.where((x) => x.isNotEmpty).take(15))
              _sanitizeTopic('group_$g'),
          }
        : <String>{};
    try {
      // Firebase retains subscriptions across restarts.
      for (final topic in {
        ..._subscribedTopics,
        if (PrefsStorage.getString('lastConquestTopic')
            .startsWith('students_conquest_'))
          PrefsStorage.getString('lastConquestTopic'),
        for (final type in categories.keys) 'students_$type',
      }) {
        if (!desired.contains(topic)) {
          await FirebaseMessaging.instance
              .unsubscribeFromTopic(topic)
              .timeout(const Duration(seconds: 6));
          _subscribedTopics.remove(topic);
        }
      }
      for (final topic in desired) {
        if (!_subscribedTopics.contains(topic)) {
          if (topic.startsWith('students_conquest_')) {
            await PrefsStorage.setString('lastConquestTopic', topic);
          }
          await FirebaseMessaging.instance
              .subscribeToTopic(topic)
              .timeout(const Duration(seconds: 6));
          _subscribedTopics.add(topic);
        }
      }
    } catch (e, st) {
      AppLog.error('notification_service.sync_topics', e, st);
      if (report) rethrow;
    }
  }

  Future<void> bindUser(
    String userCode, {
    String role = 'student',
    String province = '',
    List<String> gids = const [],
  }) async {
    if (userCode.isEmpty) return;
    _province = province;
    final session = ++_session;
    _boundUserCode = userCode.toLowerCase();
    await init();
    if (session != _session) return;
    // قبل أي طلب شبكة، ودون اشتراط توفر Firebase.
    _openPending();
    if (!_firebaseReady || kIsWeb) return;

    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        if (session != _session) return;
        await UserRepository.instance.registerPushToken(
          token,
          platform: defaultTargetPlatform.name,
        );
      }
      if (_boundUserCode == userCode.toLowerCase()) {
        await syncTopics(role, gids);
      }
    } catch (e, st) {
      AppLog.error('notification_service.bind', e, st);
    }
  }

  Future<void> unbindUser() async {
    _seen.clear();
    _boundUserCode = null;
    _pendingOpenData = null;
    final session = ++_session;
    if (kIsWeb) return;

    try {
      await init();
      if (session != _session) return;
      await _localNotifications.cancelAll();
      if (session != _session) return;
      await PrefsStorage.setString(_scheduledExamsKey, '');
    } catch (e, st) {
      AppLog.error('notification_service.unbind_local', e, st);
    }
    if (!_firebaseReady) return;

    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        if (session != _session) return;
        await UserRepository.instance.unregisterPushToken(token);
      }
    } catch (e, st) {
      AppLog.error('notification_service.unbind_token', e, st);
    }

    try {
      await _topicQueue;
      if (session != _session) return;
      for (final topic in _subscribedTopics.toList()) {
        if (session != _session) return;
        await FirebaseMessaging.instance
            .unsubscribeFromTopic(topic)
            .timeout(const Duration(seconds: 6));
      }
      if (session == _session) _subscribedTopics.clear();
    } catch (e, st) {
      AppLog.error('notification_service.unbind_topics', e, st);
    }
  }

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
    required String examId,
    required int session,
  }) async {
    if (kIsWeb || session != _session) return;
    if (targetMs <= nowMs + 2000) return;
    final scheduled = tz.TZDateTime.fromMillisecondsSinceEpoch(
      tz.local,
      targetMs,
    );
    await _localNotifications.schedule(
      id: id,
      title: title,
      body: body,
      scheduled: scheduled,
      payload: jsonEncode({'type': 'exam', 'examId': examId}),
    );
    if (session != _session) await _localNotifications.cancel(id);
  }

  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (kIsWeb) return;
    await init();
    await _localNotifications.show(
      id: id,
      title: title,
      body: body,
      payload: payload,
    );
  }

  /// جدولة إشعارات النظام المنبثقة لبداية الامتحان، قبل نهايته بساعة، ونهايته، وصدور النتيجة
  static const _scheduledExamsKey = 'scheduled_exam_ids';

  Future<void> _scheduleQueue = Future.value();
  static Set<String> retainedIds(
    Set<String> previous,
    Set<String> incoming, {
    required bool full,
  }) => full ? incoming : {...previous, ...incoming};
  Future<void> syncExamNotifications({
    required List<ExamModel> exams,
    required Map<String, SubmissionModel> submissions,
    required int nowMs,
    bool full = true,
  }) {
    final generation = _session;
    _scheduleQueue = _scheduleQueue
        .then((_) async {
          if (generation == _session) {
            await _syncExamNotifications(
              exams: exams,
              submissions: submissions,
              nowMs: nowMs,
              full: full,
            );
          }
        })
        .catchError((Object e, StackTrace st) {
          AppLog.error('notification_service.exam', e, st);
        });
    return _scheduleQueue;
  }

  Future<void> _syncExamNotifications({
    required bool full,
    required List<ExamModel> exams,
    required Map<String, SubmissionModel> submissions,
    required int nowMs,
  }) async {
    if (kIsWeb) return;
    final session = _session;
    await init();
    if (session != _session) return;
    final prevRaw = PrefsStorage.getString(_scheduledExamsKey);
    final prevIds = prevRaw
        .split(',')
        .map((x) => x.trim())
        .where((x) => x.isNotEmpty)
        .toSet();
    final incoming = exams
        .where(
          (e) =>
              !e.ended &&
              e.start + e.mins * 60000 > nowMs &&
              submissions[e.id]?.done != true &&
              submissions[e.id]?.graded != true,
        )
        .map((e) => e.id)
        .where((x) => x.isNotEmpty)
        .toSet();
    final currentIds = retainedIds(prevIds, incoming, full: full);
    if (!full) {
      for (final exam in exams) {
        if (!incoming.contains(exam.id)) currentIds.remove(exam.id);
      }
    }
    for (final staleId in prevIds.difference(currentIds)) {
      if (session != _session) return;
      await _localNotifications.cancel(_idFor(staleId, 'start'));
      await _localNotifications.cancel(_idFor(staleId, '1h'));
      await _localNotifications.cancel(_idFor(staleId, 'end'));
    }
    if (session != _session) return;
    if (prevRaw != currentIds.join(',')) {
      await PrefsStorage.setString(_scheduledExamsKey, currentIds.join(','));
    }
    final graded = <ExamModel>[];

    for (final e in exams) {
      if (session != _session) return;
      final sub = submissions[e.id];
      final endMs = e.start + e.mins * 60000;
      final oneHourBeforeEndMs = endMs - 3600000;

      if (incoming.contains(e.id)) {
        // 1) بداية الامتحان
        await _scheduleAt(
          id: _idFor(e.id, 'start'),
          title: '📝 بدأ امتحان ${e.title}',
          body: 'الامتحان مفتوح الآن (${e.mins} دقيقة). ادخل لتسليم إجابتك.',
          targetMs: e.start,
          nowMs: nowMs,
          examId: e.id,
          session: session,
        );

        // 2) قبل انتهاء الامتحان بساعة (إن لم ينهِ الطالب التسليم)
        if (e.mins > 60 && !(sub?.done ?? false)) {
          await _scheduleAt(
            id: _idFor(e.id, '1h'),
            title: '⏰ بقيت ساعة واحدة — ${e.title}',
            body: 'سارع بتصوير ورفع صفحات إجابتك قبل إغلاق الامتحان.',
            targetMs: oneHourBeforeEndMs,
            nowMs: nowMs,
            examId: e.id,
            session: session,
          );
        } else {
          await _localNotifications.cancel(_idFor(e.id, '1h'));
        }

        // 3) نهاية الامتحان
        await _scheduleAt(
          id: _idFor(e.id, 'end'),
          title: '🏁 انتهى وقت امتحان ${e.title}',
          body: 'افتح التطبيق للتحقق من حالة التسليم وإتاحة الإجابة النموذجية.',
          targetMs: endMs,
          nowMs: nowMs,
          examId: e.id,
          session: session,
        );
      }
      // 4) عند تصحيح الدرجة وعرض النتيجة
      if (_boundUserCode != null &&
          session == _session &&
          sub != null &&
          sub.graded) {
        final key = 'ntf_graded_${_boundUserCode}_${e.id}';
        if (PrefsStorage.getString(key) != '1') {
          graded.add(e);
        }
      }
    }
    if (graded.isEmpty || session != _session) return;
    final one = graded.length == 1;
    await showNow(
      id: _idFor(one ? graded.first.id : 'summary', 'graded'),
      title: one
          ? 'صدرت درجتك في ${graded.first.title}'
          : 'لديك ${graded.length} نتائج مصحّحة',
      body: one
          ? 'اضغط لمشاهدة ورقتك المصحّحة داخل التطبيق.'
          : 'افتح الامتحانات لمراجعة نتائجك.',
      payload: jsonEncode({
        'type': 'grade',
        if (one) 'examId': graded.first.id,
      }),
    );
    for (final e in graded) {
      if (session != _session) return;
      await PrefsStorage.setString('ntf_graded_${_boundUserCode}_${e.id}', '1');
    }
  }
}
