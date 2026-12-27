import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtihanani/core/network/api_gateway.dart';
import 'package:imtihanani/core/storage/prefs_storage.dart';
import 'package:imtihanani/core/theme/theme_provider.dart';
import 'package:imtihanani/models/exam_model.dart';
import 'package:imtihanani/providers/auth_provider.dart';
import 'package:imtihanani/providers/upload_queue_provider.dart';
import 'package:imtihanani/repositories/auth_repository.dart';
import 'package:imtihanani/repositories/base_repository.dart';
import 'package:imtihanani/repositories/grading_repository.dart';
import 'package:imtihanani/screens/account/account_screen.dart';
import 'package:imtihanani/screens/grading/grading_paper_screen.dart';
import 'package:imtihanani/screens/quiz/online_quizzes_screen.dart';
import 'package:imtihanani/screens/student/student_exam_detail_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeApiGateway implements ApiGateway {
  final List<String> calls = [];
  final Map<String, Map<String, dynamic>> getResponses = {};
  final Map<String, Map<String, dynamic>> postResponses = {};
  final Set<String> failingGets = {};
  final Set<String> failingPosts = {};
  Completer<void>? postGate;

  Map<String, dynamic> _find(
      Map<String, Map<String, dynamic>> source, String path) {
    for (final entry in source.entries) {
      if (path.startsWith(entry.key)) return entry.value;
    }
    return <String, dynamic>{};
  }

  @override
  Future<Map<String, dynamic>> get(String path) async {
    calls.add('GET $path');
    if (failingGets.any(path.startsWith)) throw Exception('شبكة اختبارية');
    return _find(getResponses, path);
  }

  @override
  Future<Map<String, dynamic>> post(String path,
      [Map<String, dynamic>? body]) async {
    calls.add('POST $path');
    if (path == 'finish') await postGate?.future;
    if (failingPosts.any(path.startsWith)) throw Exception('شبكة اختبارية');
    return _find(postResponses, path);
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

Widget _host({required Widget child, required AuthProvider auth}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
      ChangeNotifierProvider<AuthProvider>.value(value: auth),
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

Future<AuthProvider> _authFor(FakeApiGateway fake,
    {String role = 'admin'}) async {
  BaseRepository.testGatewayOverride = fake;
  await PrefsStorage.init();
  fake.postResponses['login'] = {
    'user': {'code': 'T1', 'id': 'T1', 'name': 'مستخدم اختباري', 'role': role}
  };
  final auth = AuthProvider(repository: AuthRepository(fake));
  await auth.login('T1', 'password', ThemeProvider());
  return auth;
}

ExamModel _exam({required String id, required bool ended}) {
  final now = DateTime.now().millisecondsSinceEpoch;
  return ExamModel(
    id: id,
    title: 'امتحان تجريبي',
    start: ended ? now - 7200000 : now - 60000,
    mins: 60,
    qs: const [],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    BaseRepository.testGatewayOverride = null;
  });
  tearDown(() => BaseRepository.testGatewayOverride = null);

  testWidgets('grading paper loads submission and renders student identity',
      (tester) async {
    final fake = FakeApiGateway();
    final auth = (await tester.runAsync(() => _authFor(fake)))!;
    await tester.pumpWidget(_host(
      child: GradingPaperScreen(
        exam: _exam(id: 'grading', ended: false),
        studentCode: 'S1',
        studentName: 'طالب تجريبي',
        allRows: const [],
      ),
      auth: auth,
    ));
    await tester.pump(const Duration(milliseconds: 100));
    expect(fake.calls.any((c) => c == 'GET sub?exam=grading&code=S1'), isTrue);
    expect(find.text('طالب تجريبي'), findsWidgets);
  });

  testWidgets('grading paper reports API errors', (tester) async {
    final fake = FakeApiGateway()..failingGets.add('sub?exam=grading');
    final auth = (await tester.runAsync(() => _authFor(fake)))!;
    await tester.pumpWidget(_host(
      child: GradingPaperScreen(
        exam: _exam(id: 'grading', ended: false),
        studentCode: 'S1',
        studentName: 'طالب تجريبي',
        allRows: const [],
      ),
      auth: auth,
    ));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('شبكة اختبارية'), findsOneWidget);
  });

  testWidgets('account screen shows identity and reports request failure',
      (tester) async {
    final fake = FakeApiGateway()..failingGets.add('subscription/requests');
    final auth = (await tester.runAsync(() => _authFor(fake)))!;
    await tester.pumpWidget(_host(child: const AccountScreen(), auth: auth));
    expect(find.text('مستخدم اختباري'), findsOneWidget);
    await tester.tap(find.text('طلبات تفعيل الاشتراك'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(fake.calls, contains('GET subscription/requests'));
    expect(find.textContaining('شبكة اختبارية'), findsOneWidget);
  });

  testWidgets('online quizzes tabs render and monthly tab handles API error',
      (tester) async {
    final fake = FakeApiGateway()..failingGets.add('quiz/monthly-leaderboard');
    final auth =
        (await tester.runAsync(() => _authFor(fake, role: 'student')))!;
    await tester
        .pumpWidget(_host(child: const OnlineQuizzesScreen(), auth: auth));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('البطولات'), findsOneWidget);
    await tester.ensureVisible(find.text('أفضل 20'));
    await tester.tap(find.text('أفضل 20'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(fake.calls, contains('GET quiz/monthly-leaderboard'));
    expect(find.textContaining('تعذّر التحديث'), findsOneWidget);
    await tester.tap(find.textContaining('تعذّر التحديث'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(
        fake.calls.where((x) => x == 'GET quiz/monthly-leaderboard').length, 2);
  });

  testWidgets('open exam sends finish request once', (tester) async {
    final fake = FakeApiGateway()
      ..getResponses['sub?exam=finish-test'] = {
        'sub': {'exam': 'finish-test', 'n': 1, 'pages': []}
      };
    final auth =
        (await tester.runAsync(() => _authFor(fake, role: 'student')))!;
    await tester.pumpWidget(_host(
      child: StudentExamDetailScreen(
        exam: _exam(id: 'finish-test', ended: false),
        repository: GradingRepository(fake),
      ),
      auth: auth,
    ));
    await tester.pump(const Duration(milliseconds: 100));
    final finish = find.text('إنهاء التسليم');
    await tester.ensureVisible(finish);
    await tester.tap(finish);
    await tester.pump(const Duration(milliseconds: 100));
    expect(fake.calls.where((c) => c == 'POST finish'), hasLength(1));
  });

  testWidgets('expired exam does not offer the finish action', (tester) async {
    final fake = FakeApiGateway();
    final auth =
        (await tester.runAsync(() => _authFor(fake, role: 'student')))!;
    await tester.pumpWidget(_host(
      child: StudentExamDetailScreen(
        exam: _exam(id: 'expired', ended: true),
        repository: GradingRepository(fake),
      ),
      auth: auth,
    ));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('منتهي'), findsOneWidget);
    expect(find.text('إنهاء التسليم'), findsNothing);
  });

  testWidgets('finish button blocks a second in-flight submission',
      (tester) async {
    final fake = FakeApiGateway()
      ..getResponses['sub?exam=double-test'] = {
        'sub': {'exam': 'double-test', 'n': 1, 'pages': []}
      };
    final auth =
        (await tester.runAsync(() => _authFor(fake, role: 'student')))!;
    fake.postGate = Completer<void>();
    await tester.pumpWidget(_host(
      child: StudentExamDetailScreen(
        exam: _exam(id: 'double-test', ended: false),
        repository: GradingRepository(fake),
      ),
      auth: auth,
    ));
    await tester.pump(const Duration(milliseconds: 100));
    final finish = find.text('إنهاء التسليم');
    await tester.ensureVisible(finish);
    await tester.tap(finish);
    await tester.pump();
    expect(find.text('جارٍ الإنهاء…'), findsOneWidget);
    expect(fake.calls.where((c) => c == 'POST finish'), hasLength(1));
    fake.postGate!.complete();
    await tester.pump(const Duration(milliseconds: 100));
  });
}
