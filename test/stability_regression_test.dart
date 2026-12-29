import 'dart:async';
import 'dart:convert';

import 'package:image/image.dart' as img;
import 'package:imtihanani/core/utils/image_helper.dart';
import 'package:imtihanani/screens/account/profile_setup_sheet.dart';
import 'package:imtihanani/screens/quiz/boss_raid_screen.dart';
import 'package:imtihanani/screens/quiz/battle_royale_screen.dart';
import 'package:imtihanani/screens/quiz/blitz_100s_screen.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:imtihanani/core/constants/app_constants.dart';
import 'package:imtihanani/core/data/ministerial_questions_2027.dart';
import 'package:imtihanani/core/network/api_client.dart';
import 'package:imtihanani/core/storage/prefs_storage.dart';
import 'package:imtihanani/core/theme/theme_provider.dart';
import 'package:imtihanani/core/utils/telegram_launcher.dart';
import 'package:imtihanani/providers/auth_provider.dart';
import 'package:imtihanani/repositories/auth_repository.dart';
import 'package:imtihanani/repositories/base_repository.dart';
import 'package:imtihanani/repositories/quiz_repository.dart';
import 'package:imtihanani/screens/account/widgets/notification_options.dart';
import 'package:imtihanani/screens/ministerial/ministerial_screen.dart';
import 'package:imtihanani/screens/quiz/iraq_map_data.dart';
import 'package:imtihanani/screens/quiz/conquest_map_screen.dart';
import 'package:imtihanani/screens/quiz/online_quizzes_controller.dart';
import 'package:imtihanani/screens/quiz/online_quizzes_screen.dart';
import 'package:imtihanani/screens/quiz/tribes/tribe_screen.dart';
import 'package:imtihanani/screens/subscription/subscription_lock_screen.dart';
import 'package:imtihanani/screens/vault/vault_screen.dart';
import 'package:imtihanani/models/user_model.dart';

import 'phase1_screens_safety_test.dart' show FakeApiGateway;

class _SlowApi extends FakeApiGateway {
  late final social = Completer<Map<String, dynamic>>();
  late final create = Completer<Map<String, dynamic>>();
  bool missing = false;
  int creationCount = 0;
  Map<String, dynamic>? profile;
  @override
  Future<Map<String, dynamic>> get(String path) async {
    if (path == 'friends') {
      calls.add('GET friends');
      return social.future;
    }
    if (missing && path == 'tribe/home') throw ApiException('غير موجود', 404);
    return super.get(path);
  }

  @override
  Future<Map<String, dynamic>> post(
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    if (path == 'profile/update') {
      profile = body;
      return {
        'user': {'code': 's1', 'role': 'student', ...?body},
      };
    }
    if (path != 'tribe/create') return super.post(path, body);
    creationCount++;
    expect(body?['title'], 'صقور الرافدين');
    return create.future;
  }
}

class _Student extends AuthProvider {
  @override
  UserModel get user => UserModel.fromJson({
    'name': 'طالب',
    'code': 's1',
    'role': 'student',
    'prov': 'نينوى',
  });
}

Widget _app(Widget child, {bool night = false}) => MultiProvider(
  providers: [
    ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
    ChangeNotifierProvider<AuthProvider>(create: (_) => _Student()),
  ],
  child: MaterialApp(
    theme: night ? ThemeData.dark() : ThemeData.light(),
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(body: child),
    ),
  ),
);
Future<void> _phone(WidgetTester t, Widget child, {bool night = false}) async {
  await t.binding.setSurfaceSize(const Size(360, 720));
  addTearDown(() => t.binding.setSurfaceSize(null));
  await t.pumpWidget(_app(child, night: night));
  await t.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _SlowApi api;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PrefsStorage.init();
    api = _SlowApi();
    BaseRepository.testGatewayOverride = api;
    OnlineQuizzesController.clearStaticCaches();
    QuizRepository.instance.clearPreload();
  });
  tearDown(() {
    if (!api.social.isCompleted) api.social.complete({});
    BaseRepository.testGatewayOverride = null;
    resetMinisterialQuestionsForTest();
  });

  test('Every Iraqi governorate label selects its own geographic polygon', () {
    for (final w in [240.0, 360.0, 760.0]) {
      final map = IraqMapGeometry(Size(w, w / iraqMapAspect));
      expect(map.paths.keys, unorderedEquals(AppConstants.iraqiGovernorates));
      expect(map.provinceAt(Offset.zero), isNull);
      for (final label in map.labels.entries) {
        expect(map.provinceAt(label.value), label.key);
      }
      expect(map.labels['دهوك']!.dy, lessThan(map.labels['نينوى']!.dy));
      expect(map.labels['البصرة']!.dx, greaterThan(map.labels['الأنبار']!.dx));
    }
  });
  test('Telegram and WhatsApp deep links work with and without a renewal reference', () {
    for (final draft in [
      null,
      'مرحباً، تجديد https://example.invalid/?renew=a&b=1',
    ]) {
      final tg = contactUri(text: draft),
          wa = contactUri(whatsapp: true, text: draft);
      expect(tg.scheme, 'tg');
      expect(tg.host, 'resolve');
      expect(tg.queryParameters['domain'], 'Mostfai0');
      expect(wa.scheme, 'whatsapp');
      expect(wa.host, 'send');
      expect(wa.queryParameters['phone'], '9647723484074');
      expect(wa.queryParameters['text'], draft);
      expect(tg.queryParameters['text'], draft);
    }
  });
  test('Repeated arena refreshes share requests, slow friends do not block or synthesize tournaments', () async {
    api.getResponses['quizzes'] = {
      'quizzes': [
        {'id': 'r', 'title': 'منافسة', 'qs': []},
      ],
    };
    final c = OnlineQuizzesController(QuizRepository(api));
    final loads = List.generate(12, (_) => c.load());
    await Future<void>.delayed(Duration.zero);
    expect(c.loading, false);
    expect(c.quizzes.single.id, 'r');
    expect(api.calls.where((x) => x == 'GET quizzes').length, 1);
    expect(api.calls.where((x) => x == 'GET friends').length, 1);
    expect(isMinisterialQuestionsLoaded, false);
    api.social.complete({
      'friends': [
        {'name': 'أحمد'},
      ],
    });
    await Future.wait(loads);
    expect(c.friends.single['name'], 'أحمد');
    api.failingPosts.add('quiz');
    await expectLater(c.deleteQuiz('r'), throwsException);
    expect(c.quizzes.single.id, 'r');
    c.dispose();
  });
  testWidgets(
    'Arena switches tabs and opens tribes while friends request is pending',
    (t) async {
      await _phone(t, const OnlineQuizzesScreen());
      for (var i = 0; i < 3; i++) {
        await t.tap(find.text('البطولات'));
        await t.pump();
        expect(find.text('حرب القبائل'), findsOneWidget);
        await t.tap(find.text('عشوائي'));
        await t.pump();
      }
      expect(api.calls.where((s) => s == 'GET royale/active').length, 1);
      expect(api.calls.where((s) => s == 'GET raid/active').length, 1);
      await t.tap(find.text('البطولات'));
      await t.pump();
      await t.tap(find.text('حرب القبائل'));
      await t.pumpAndSettle();
      expect(find.text('تأسيس قبيلة'), findsOneWidget);
      expect(t.takeException(), isNull);
      api.social.complete({});
      await t.pump();
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'A 404 still renders search, ranking and a working create dialog',
    (t) async {
      api.missing = true;
      await _phone(t, const TribeScreen(), night: true);
      await t.pumpAndSettle();
      expect(find.textContaining('تحديث الخادم'), findsOneWidget);
      await t.tap(find.text('أفضل 20'));
      await t.pumpAndSettle();
      expect(api.calls, contains('GET tribe/ranking'));
      await t.tap(find.text('اكتشف'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'الموصل');
      await t.tap(find.byTooltip('بحث'));
      await t.pumpAndSettle();
      expect(
        api.calls,
        contains('GET tribe/search?q=${Uri.encodeQueryComponent('الموصل')}'),
      );
      await t.tap(find.text('تأسيس قبيلة'));
      await t.pumpAndSettle();
      await t.tap(find.text('تأسيس'));
      await t.pump();
      expect(api.creationCount, 1);
      api.create.complete({
        'role': 'leader',
        'avatar': 0,
        'tribe': {
          'id': 'xyz',
          'name': 'صقور الرافدين',
          'count': 1,
          'avatar': 0,
        },
      });
      await t.pumpAndSettle();
      expect(find.text('قبيلتي'), findsOneWidget);
      expect(find.text('صقور الرافدين'), findsOneWidget);
      expect(find.byTooltip('إدارة القبيلة'), findsOneWidget);
      expect(find.text('الطلبات').hitTestable(), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('Map and countdown render on narrow displays', (t) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    api.getResponses['conquest/map'] = {
      'conquest': {
        'window': {'open': false, 'now': now, 'next': now + 900000},
        'territories': [
          for (final name in AppConstants.iraqiGovernorates)
            {'prov': name, 'controllerProv': name, 'status': 'normal'},
        ],
      },
    };
    await _phone(t, const ConquestMapScreen(), night: true);
    await t.pump(const Duration(seconds: 2));
    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(api.calls.where((s) => s == 'GET conquest/map').length, 1);
    final viewer = find.byType(InteractiveViewer);
    await t.ensureVisible(viewer);
    await t.pumpAndSettle();
    final map = IraqMapGeometry(t.getSize(viewer));
    await t.tapAt(t.getTopLeft(viewer) + map.labels['بغداد']!);
    await t.pumpAndSettle();
    expect(find.textContaining('الغارة مغلقة الآن'), findsOneWidget);
    expect(find.textContaining('محافظتك تسيطر'), findsNothing);
    await t.tap(find.text('إغلاق'));
    await t.pumpAndSettle();
    await t.tapAt(t.getTopLeft(viewer) + map.labels['نينوى']!);
    await t.pumpAndSettle();
    expect(find.textContaining('محافظتك تسيطر'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
  test('Profile JPEG fits the server data URI limit', () {
    final source = img.Image(width: 1100, height: 700);
    final data = ImageHelper.compressAvatarBase64(img.encodePng(source));
    expect('data:image/jpeg;base64,$data'.length, lessThan(350000));
    expect(img.decodeJpg(base64Decode(data))!.width, 512);
  });
  testWidgets('A profile can be saved on a phone using Arabic numerals', (
    t,
  ) async {
    await _phone(
      t,
      Builder(
        builder: (ctx) => TextButton(
          onPressed: () => ProfileSetupSheet.show(ctx),
          child: const Text('تعديل'),
        ),
      ),
    );
    await t.tap(find.text('تعديل'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).at(1), '٠٧٧٠ ١٢٣ ٤٥٦٧');
    await t.enterText(find.byType(TextField).at(2), '٠٧٧١ ١٢٣ ٤٥٦٧');
    final save = find.text('حفظ البروفايل والمتابعة');
    await t.ensureVisible(save);
    await t.pumpAndSettle();
    await t.tap(save);
    await t.pumpAndSettle();
    expect(api.profile?['sph'], '07701234567');
    expect(api.profile?['pph'], '07711234567');
    expect(find.byType(ProfileSetupSheet), findsNothing);
  });

  testWidgets('Raid never presents a previously solved question', (t) async {
    api.getResponses['raid/active'] = {
      'raid': {
        'id': 'a',
        'status': 'active',
        'bossHp': 3000,
        'questions': [
          {
            'id': '1',
            't': 'سابق',
            'solved': true,
            'opts': ['أ', 'ب'],
          },
          {'id': '2', 't': 'التالي', 'type': 'fill', 'opts': []},
        ],
      },
    };
    await _phone(t, const BossRaidScreen());
    await t.pumpAndSettle();
    expect(find.text('سابق'), findsNothing);
    expect(find.text('التالي'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
  });
  testWidgets(
    'Empty battle offers a working refresh action instead of a dead join',
    (t) async {
      await _phone(t, const BattleRoyaleScreen());
      await t.pumpAndSettle();
      expect(find.text('لا توجد معركة متاحة الآن'), findsOneWidget);
      await t.tap(find.text('تحديث'));
      await t.pump();
      expect(api.calls.where((v) => v == 'GET royale/active').length, 2);
    },
  );
  testWidgets('Blitz starts and fill-in questions have an answer control', (
    t,
  ) async {
    api.postResponses['blitz/start'] = {
      'sessionId': 'demo',
      'question': {'id': '1', 't': 'أكمل', 'type': 'fill', 'opts': []},
    };
    await _phone(t, const Blitz100sScreen());
    await t.pumpAndSettle();
    await t.tap(find.textContaining('ابدأ الـ 100'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('أكمل'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('Notification controls are separately usable', (t) async {
    await _phone(t, NotificationOptions(user: _Student().user));
    await t.tap(find.text('الإشعارات'));
    await t.pumpAndSettle();
    await t.tap(find.text('حرب المحافظات'));
    await t.pump();
    await t.tap(find.text('البطولات'));
    await t.pumpAndSettle();
    expect(PrefsStorage.getString('mute_s1_conquest'), '1');
    expect(PrefsStorage.getString('mute_s1_tournament'), '1');
    expect(PrefsStorage.getString('mute_s1_royale'), '');
  });
  testWidgets(
    'Subscription offers two contact actions even if status is unavailable',
    (t) async {
      api.failingGets.add('subscription/status');
      await _phone(
        t,
        SubscriptionLockScreen(repository: AuthRepository(api)),
        night: true,
      );
      await t.pumpAndSettle();
      expect(find.text('مراسلة @Mostfai0 على تيليجرام'), findsOneWidget);
      expect(find.text('مراسلة الإدارة على واتساب'), findsOneWidget);
    },
  );
  testWidgets('The keys entry opens today’s puzzle without the server', (
    t,
  ) async {
    await _phone(
      t,
      VaultEntry(
        account: 's1',
        now: () => DateTime.now().millisecondsSinceEpoch,
      ),
    );
    await t.tap(find.text('خزنة السادس'));
    await t.pumpAndSettle();
    expect(find.byType(VaultScreen), findsOneWidget);
    expect(api.calls, isEmpty);
  });
  for (final night in [false, true]) {
    testWidgets('Reading view and solution, dark=$night', (t) async {
      final subject = AppConstants.iraqi6thSubjects.first;
      setMinisterialQuestionsForTest([
        for (final i in [1, 2])
          MinisterialQaItem(
            subject: subject,
            chapter: 'الفصل الأول',
            year: '2014, 2016',
            round: 'الأول',
            question: 'سؤال تجريبي $i',
            answer: 'الجواب $i',
          ),
      ]);
      await _phone(t, const MinisterialScreen(), night: night);
      await t.pumpAndSettle();
      expect(find.text('سؤال تجريبي 1'), findsOneWidget);
      await t.ensureVisible(find.text('أظهر الحل'));
      await t.tap(find.text('أظهر الحل'));
      await t.pumpAndSettle();
      expect(find.text('الجواب 1'), findsOneWidget);
      await t.ensureVisible(find.text('السؤال التالي'));
      await t.tap(find.text('السؤال التالي'));
      await t.pumpAndSettle();
      expect(find.text('سؤال تجريبي 2'), findsOneWidget);
      expect(find.text('الجواب 1'), findsNothing);
      await t.pump();
    });
  }
}
