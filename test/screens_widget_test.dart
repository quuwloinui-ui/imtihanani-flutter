import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtihanani/core/network/api_gateway.dart';
import 'package:imtihanani/core/theme/theme_provider.dart';
import 'package:imtihanani/providers/auth_provider.dart';
import 'package:imtihanani/providers/upload_queue_provider.dart';
import 'package:imtihanani/repositories/auth_repository.dart';
import 'package:imtihanani/repositories/grading_repository.dart';
import 'package:imtihanani/models/exam_model.dart';
import 'package:imtihanani/screens/login_screen.dart';
import 'package:imtihanani/screens/student/student_exam_detail_screen.dart';
import 'package:imtihanani/screens/chat/widgets/chat_colors.dart';
import 'package:imtihanani/screens/chat/widgets/chat_widgets.dart';
import 'package:provider/provider.dart';

class FakeApiGateway implements ApiGateway {
  final List<String> calls = [];

  @override
  Future<Map<String, dynamic>> get(String path) async {
    calls.add('GET $path');
    if (path.startsWith('sub?exam=')) return {'sub': <String, dynamic>{}};
    return <String, dynamic>{};
  }

  @override
  Future<Map<String, dynamic>> post(String path,
      [Map<String, dynamic>? body]) async {
    calls.add('POST $path');
    return <String, dynamic>{};
  }

  @override
  Future<Map<String, dynamic>> postBytes(
    String path,
    Uint8List bytes, {
    String contentType = 'image/jpeg',
  }) async {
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
      home: Directionality(textDirection: TextDirection.rtl, child: child),
    ),
  );
}

ExamModel _examFor(ExamStatus status) {
  final now = DateTime.now().millisecondsSinceEpoch;
  switch (status) {
    case ExamStatus.up:
      return ExamModel(
          id: 'up', title: 'امتحان قادم', start: now + 3600000, mins: 60);
    case ExamStatus.open:
      return ExamModel(
          id: 'open', title: 'امتحان مفتوح', start: now - 600000, mins: 60);
    case ExamStatus.end:
      return ExamModel(
          id: 'end', title: 'امتحان منتهي', start: now - 7200000, mins: 60);
  }
}

void main() {
  testWidgets('login يعرض الحقول ويعرض رسالة عند تركها فارغة', (tester) async {
    final fake = FakeApiGateway();
    final auth = AuthProvider(repository: AuthRepository(fake));
    await tester.pumpWidget(_host(child: const LoginScreen(), auth: auth));

    expect(find.text('تسجيل / دخول الطلاب'), findsOneWidget);
    await tester.ensureVisible(find.text('دخول الكادر التعليمي والإدارة'));
    await tester.tap(find.text('دخول الكادر التعليمي والإدارة'));
    await tester.pump();
    await tester.ensureVisible(find.text('دخول الكادر'));
    expect(find.text('كود الكادر'), findsOneWidget);
    expect(find.text('كلمة المرور أو الاسم'), findsOneWidget);

    await tester.tap(find.text('دخول الكادر'));
    await tester.pump();

    expect(find.text('أدخل كود الكادر وكلمة المرور أو الاسم'), findsOneWidget);
    expect(fake.calls, isEmpty);
  });

  for (final status in ExamStatus.values) {
    testWidgets('student exam detail يعرض حالة ${status.name}', (tester) async {
      final fake = FakeApiGateway();
      final auth = AuthProvider(repository: AuthRepository(fake));
      final exam = _examFor(status);
      await tester.pumpWidget(_host(
        child: StudentExamDetailScreen(
          exam: exam,
          repository: GradingRepository(fake),
        ),
        auth: auth,
      ));
      await tester.pump(const Duration(milliseconds: 100));

      final expected = switch (status) {
        ExamStatus.up => 'قادم',
        ExamStatus.open => 'مفتوح الآن',
        ExamStatus.end => 'منتهي',
      };
      expect(find.text(expected), findsOneWidget);
      expect(fake.calls.where((call) => call.startsWith('GET sub?exam=')),
          hasLength(1));
    });
  }

  testWidgets('chat room header يعرض الغرفة والعداد ويستجيب للنقر',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    var tapped = false;
    const colors = AppThemeColorsAdapter(
      primary: Colors.blue,
      surface: Colors.white,
      border: Colors.grey,
      onPrimary: Colors.white,
      muted: Colors.grey,
      text: Colors.black,
      background: Colors.white,
      warning: Colors.orange,
      error: Colors.red,
    );

    await tester.pumpWidget(ChangeNotifierProvider<ThemeProvider>(
      create: (_) => ThemeProvider(),
      child: MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: ChatRoomHeader(
              roomName: 'غرفة الاختبار',
              unreadCount: 2,
              colors: colors,
              onTap: () => tapped = true,
            ),
          ),
        ),
      ),
    ));

    expect(find.text('غرفة الاختبار'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    await tester.tap(find.text('غرفة الاختبار'));
    expect(tapped, isTrue);
  });
}
