import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtihanani/core/network/api_gateway.dart';
import 'package:imtihanani/core/storage/prefs_storage.dart';
import 'package:imtihanani/core/theme/theme_provider.dart';
import 'package:imtihanani/models/quiz_model.dart';
import 'package:imtihanani/providers/auth_provider.dart';
import 'package:imtihanani/providers/chat_provider.dart';
import 'package:imtihanani/providers/upload_queue_provider.dart';
import 'package:imtihanani/repositories/auth_repository.dart';
import 'package:imtihanani/repositories/base_repository.dart';
import 'package:imtihanani/repositories/group_repository.dart';
import 'package:imtihanani/repositories/quiz_repository.dart';
import 'package:imtihanani/repositories/user_repository.dart';
import 'package:imtihanani/screens/admin/students_controller.dart';
import 'package:imtihanani/screens/qa/booklet_qa_screen.dart';
import 'package:imtihanani/screens/quiz/quiz_play_controller.dart';
import 'package:imtihanani/screens/quiz/quiz_play_screen.dart';
import 'package:imtihanani/screens/quiz/self_test_screen.dart';
import 'package:imtihanani/screens/subscription/subscription_lock_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestGateway implements ApiGateway {
  final List<String> calls = [];
  final Map<String, Map<String, dynamic>> getResponses = {};
  final Map<String, Map<String, dynamic>> postResponses = {};

  Map<String, dynamic> _match(
      Map<String, Map<String, dynamic>> map, String path) {
    for (final entry in map.entries) {
      if (path.startsWith(entry.key)) return entry.value;
    }
    return <String, dynamic>{};
  }

  @override
  Future<Map<String, dynamic>> get(String path) async {
    calls.add('GET $path');
    return _match(getResponses, path);
  }

  @override
  Future<Map<String, dynamic>> post(String path,
      [Map<String, dynamic>? body]) async {
    calls.add('POST $path');
    return _match(postResponses, path);
  }

  @override
  Future<Map<String, dynamic>> postBytes(String path, Uint8List bytes,
      {String contentType = 'image/jpeg'}) async {
    calls.add('POST_BYTES $path');
    return <String, dynamic>{};
  }

  @override
  Future<Uint8List> getBytes(String path) async {
    calls.add('GET_BYTES $path');
    return Uint8List(0);
  }
}

Widget _wrap({required Widget child, required AuthProvider auth}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
      ChangeNotifierProvider<AuthProvider>.value(value: auth),
      ChangeNotifierProvider<ChatProvider>(create: (_) => ChatProvider()),
      ChangeNotifierProvider<UploadQueueProvider>(
          create: (_) => UploadQueueProvider()),
    ],
    child: MaterialApp(
      locale: const Locale('ar'),
      home: Scaffold(
        body: Directionality(textDirection: TextDirection.rtl, child: child),
      ),
    ),
  );
}

Future<AuthProvider> _signedInAuth(_TestGateway gw,
    {String role = 'student'}) async {
  BaseRepository.testGatewayOverride = gw;
  await PrefsStorage.init();
  gw.postResponses['login'] = {
    'user': {
      'code': 'STU1',
      'id': 'STU1',
      'name': 'طالب تجريبي',
      'role': role,
    }
  };
  final auth = AuthProvider(repository: AuthRepository(gw));
  await auth.login('STU1', 'pass', ThemeProvider());
  return auth;
}

OnlineQuizModel _sampleQuiz() {
  final now = DateTime.now().millisecondsSinceEpoch;
  return OnlineQuizModel(
    id: 'q1',
    title: 'مسابقة الكيمياء',
    subject: 'الكيمياء',
    start: now - 60000,
    mins: 15,
    maxPoints: 20,
    questions: const [
      QuizQuestionModel(
        text: 'ما العدد الذري للكربون؟',
        options: ['4', '6', '8', '12'],
        points: 10,
      ),
      QuizQuestionModel(
        text: 'ما رمز الماء؟',
        options: ['H2O', 'CO2', 'O2', 'NaCl'],
        points: 10,
      ),
    ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    BaseRepository.testGatewayOverride = null;
  });

  tearDown(() => BaseRepository.testGatewayOverride = null);

  test('QuizPlayController يدير التنقل والإجابة والتسليم', () async {
    final gw = _TestGateway()
      ..postResponses['quiz/submit'] = {
        'score': 20,
        'review': [
          {'ok': true, 'correctIndex': 1, 'explanation': 'صحيح'},
          {'ok': true, 'correctIndex': 0, 'explanation': 'صحيح'},
        ],
      }
      ..getResponses['quiz/leaderboard'] = {'rows': []};

    final auth = await _signedInAuth(gw);
    final ctrl = QuizPlayController(
      quiz: _sampleQuiz(),
      authProvider: auth,
      viewLeaderboardOnly: false,
      challengeId: null,
      repository: QuizRepository(gw),
      onError: (_) {},
      onCelebrate: () {},
    )..init();

    expect(ctrl.qIndex, 0);
    ctrl.selectAnswer(1);
    expect(ctrl.answers[0], 1);
    ctrl.nextQuestion();
    expect(ctrl.qIndex, 1);
    ctrl.selectAnswer(0);
    await ctrl.submitQuiz();

    expect(ctrl.finished, isTrue);
    expect(ctrl.finalScore, 20);
    expect(gw.calls, contains('POST quiz/submit'));
    ctrl.dispose();
  });

  testWidgets('QuizPlayScreen يعرض الأسئلة وينتقل للسؤال التالي',
      (tester) async {
    final gw = _TestGateway();
    final auth = await _signedInAuth(gw);

    await tester.pumpWidget(_wrap(
      child: QuizPlayScreen(
        quiz: _sampleQuiz(),
        repository: QuizRepository(gw),
      ),
      auth: auth,
    ));
    await tester.pump();

    expect(find.text('ما العدد الذري للكربون؟'), findsOneWidget);
    await tester.tap(find.text('6'));
    await tester.pump();
    await tester.tap(find.text('التالي'));
    await tester.pump();
    expect(find.text('ما رمز الماء؟'), findsOneWidget);
  });

  testWidgets('SelfTestScreen يحمّل المواد ويعرض الأسئلة', (tester) async {
    final gw = _TestGateway()
      ..getResponses['bank'] = {
        'questions': [
          {
            'id': 'b1',
            'subject': 'الكيمياء',
            'chapter': 'الفصل الأول',
            'type': 'mcq',
            'text': 'ما هو البروتون؟',
            'options': ['جسيم موجب', 'جسيم سالب'],
            'points': 5,
          }
        ]
      }
      ..postResponses['bank/check'] = {
        'correct': true,
        'score': 5,
        'feedback': 'أحسنت',
      };

    final auth = await _signedInAuth(gw);
    await tester.pumpWidget(_wrap(
      child: SelfTestScreen(repository: QuizRepository(gw)),
      auth: auth,
    ));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('الكيمياء'), findsOneWidget);
    await tester.tap(find.text('الكيمياء'));
    await tester.pump();
    expect(find.text('ما هو البروتون؟'), findsOneWidget);
  });

  testWidgets('BookletQaScreen يحمّل الأسئلة ويعرضها', (tester) async {
    final gw = _TestGateway()
      ..getResponses['bank/qa'] = {
        'questions': [
          {
            'id': 'qa1',
            'subject': 'الفيزياء',
            'chapter': 'الفصل الثاني',
            'type': 'written',
            'text': 'عرّف الحث الكهرومغناطيسي',
            'modelAnswer': 'توليد قوة دافعة كهربائية محتثة.',
          }
        ]
      }
      ..postResponses['bank/check'] = {
        'correct': false,
        'score': 0,
        'feedback': 'توليد قوة دافعة كهربائية محتثة.',
      };

    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final auth = await _signedInAuth(gw);
    await tester.pumpWidget(_wrap(
      child: BookletQaScreen(repository: QuizRepository(gw)),
      auth: auth,
    ));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('عرّف الحث الكهرومغناطيسي'), findsOneWidget);
    await tester.ensureVisible(find.text('إظهار الجواب'));
    await tester.pump();
    await tester.tap(find.text('إظهار الجواب'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('توليد قوة دافعة كهربائية محتثة.'), findsOneWidget);
  });

  testWidgets('SubscriptionLockScreen يعرض طرق الدفع ويتحقق من الإدخال',
      (tester) async {
    final gw = _TestGateway()
      ..getResponses['subscription/status'] = {'requests': []};
    final auth = await _signedInAuth(gw);

    await tester.pumpWidget(_wrap(
      child: SubscriptionLockScreen(
        embedded: true,
        repository: AuthRepository(gw),
      ),
      auth: auth,
    ));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('لتفعيل اشتراكك راسل المعرف @Mostfai0'), findsOneWidget);
    expect(find.text('تفعيل بالرمز'), findsOneWidget);
    await tester.tap(find.text('تفعيل بالرمز'));
    await tester.pump();
    expect(gw.calls.where((c) => c.contains('redeem')), isEmpty);
    expect(find.text('مراسلة @Mostfai0 على تيليجرام'), findsOneWidget);
    expect(find.text('آسيا سيل'), findsNothing);
  });

  test('StudentsController يحمّل الطلاب ويفلتر بالبحث والمجموعة', () async {
    final gw = _TestGateway()
      ..getResponses['users?role=student'] = {
        'users': [
          {
            'code': 'S1',
            'name': 'أحمد علي',
            'role': 'student',
            'gids': ['g1']
          },
          {
            'code': 'S2',
            'name': 'زهراء حسن',
            'role': 'student',
            'gids': ['g2']
          },
        ]
      }
      ..getResponses['groups'] = {
        'groups': [
          {'id': 'g1', 'name': 'المجموعة أ'},
          {'id': 'g2', 'name': 'المجموعة ب'},
        ]
      };

    final ctrl = StudentsController(
      userRole: 'admin',
      onMessage: (_, {isError = false}) {},
      userRepository: UserRepository(gw),
      groupRepository: GroupRepository(gw),
    );
    await ctrl.load();

    expect(ctrl.students.length, 2);
    ctrl.setGroupFilter('g1');
    expect(ctrl.filteredStudents.length, 1);
    expect(ctrl.filteredStudents.first.code, 'S1');

    ctrl.setGroupFilter('');
    ctrl.setSearch('زهراء');
    expect(ctrl.filteredStudents.length, 1);
    expect(ctrl.filteredStudents.first.code, 'S2');
    ctrl.dispose();
  });
}
