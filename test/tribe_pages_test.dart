import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:imtihanani/core/theme/theme_provider.dart';
import 'package:imtihanani/models/exam_model.dart';
import 'package:imtihanani/models/submission_model.dart';
import 'package:imtihanani/models/user_model.dart';
import 'package:imtihanani/providers/auth_provider.dart';
import 'package:imtihanani/repositories/base_repository.dart';
import 'package:imtihanani/screens/quiz/tribes/tribe_screen.dart';
import 'package:imtihanani/screens/student/widgets/exam_detail_sections.dart';

import 'phase1_screens_safety_test.dart' show FakeApiGateway;

class _Admin extends AuthProvider {
  @override
  UserModel get user => UserModel.fromJson({'role': 'admin', 'code': 'admin'});
}

class _Api extends FakeApiGateway {
  Map<String, dynamic>? last;
  @override
  Future<Map<String, dynamic>> post(String path, [Map<String, dynamic>? body]) {
    last = body;
    return super.post(path, body);
  }

  @override
  Future<Uint8List> getBytes(String path) async => throw Exception('offline');
}

void main() {
  late _Api api;
  setUp(() {
    api = _Api();
    BaseRepository.testGatewayOverride = api;
  });
  tearDown(() {
    BaseRepository.testGatewayOverride = null;
  });
  testWidgets('Student can type their own tribe name', (t) async {
    await t.pumpWidget(const MaterialApp(home: TribeScreen()));
    await t.pumpAndSettle();
    await t.tap(find.text('تأسيس قبيلة'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField), 'فرسان دجلة');
    await t.tap(find.text('تأسيس'));
    await t.pumpAndSettle();
    expect(api.last?['title'], 'فرسان دجلة');
  });
  testWidgets('Admin must confirm disbanding the selected tribe', (t) async {
    api.getResponses['tribe/search'] = {
      'items': [
        {'id': 'abcdefgh', 'name': 'فرسان دجلة', 'avatar': 2},
      ],
    };
    await t.pumpWidget(
      ChangeNotifierProvider<AuthProvider>(
        create: (_) => _Admin(),
        child: const MaterialApp(home: Scaffold(body: TribeAdminEntry())),
      ),
    );
    await t.tap(find.text('إدارة القبائل'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('حذف القبيلة'));
    await t.pumpAndSettle();
    await t.tap(find.text('إلغاء'));
    await t.pumpAndSettle();
    expect(api.last, isNull);
    await t.tap(find.byTooltip('حذف القبيلة'));
    await t.pumpAndSettle();
    await t.tap(find.text('حذف القبيلة'));
    await t.pumpAndSettle();
    expect(api.last, {'id': 'abcdefgh'});
    expect(find.text('فرسان دجلة'), findsNothing);
  });
  testWidgets(
    'Seven received images have independent remove controls before submission',
    (t) async {
      SubmissionPage? selected;
      Widget section(bool done) => MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: SingleChildScrollView(
              child: ExamPagesSection(
                colors: ThemeProvider().colors(context),
                exam: const ExamModel(id: 'e', title: 'a', start: 1, mins: 30),
                sub: SubmissionModel.fromJson({
                  'n': 7,
                  'done': done,
                  'pages': [
                    for (int i = 0; i < 7; i++) {'i': i, 'key': 'picture$i'},
                  ],
                }),
                status: ExamStatus.open,
                userCode: 'student1',
                finishing: false,
                onOpenGraded: (_) {},
                onReplacePage: (_) {},
                onRemovePage: (p) => selected = p,
                onFinish: () {},
              ),
            ),
          ),
        ),
      );
      await t.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => ThemeProvider(),
          child: section(false),
        ),
      );
      await t.pump();
      expect(find.byIcon(Icons.close), findsNWidgets(7));
      await t.tap(find.byTooltip('حذف الصورة رقم 4'));
      expect(selected?.uploadKey, 'picture3');
      await t.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => ThemeProvider(),
          child: section(true),
        ),
      );
      await t.pump();
      expect(find.byIcon(Icons.close), findsNothing);
      expect(find.text('استبدال'), findsNothing);
    },
  );
}
