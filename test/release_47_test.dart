import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:imtihanani/core/config/app_config.dart';
import 'package:imtihanani/core/storage/prefs_storage.dart';
import 'package:imtihanani/core/utils/app_log.dart';
import 'package:imtihanani/core/theme/theme_provider.dart';
import 'package:imtihanani/models/exam_model.dart';
import 'package:imtihanani/models/submission_model.dart';
import 'package:imtihanani/models/quiz_model.dart';
import 'package:imtihanani/providers/auth_provider.dart';
import 'package:imtihanani/providers/dream_radar_provider.dart';
import 'package:imtihanani/providers/upload_queue_provider.dart';
import 'package:imtihanani/repositories/auth_repository.dart';
import 'package:imtihanani/repositories/grading_repository.dart';
import 'package:imtihanani/screens/quiz/quiz_play_controller.dart';
import 'package:imtihanani/screens/grading/grading_paper_controller.dart';
import 'package:imtihanani/screens/subscription/subscription_lock_screen.dart';

import 'phase1_screens_safety_test.dart' show FakeApiGateway;

class _Clock extends AuthProvider {
  int now = 100000;
  @override
  int nowMs() => now;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await PrefsStorage.init();
  });
  test('Release version and private log', () {
    expect(AppConfig.appVersion, '22.0.0+47');
    AppLog.error('auth', Exception('secret@example.com'));
    expect(AppLog.recent.last, isNot(contains('secret@')));
  });
  test(
    'Radar clears cached marks and avoids identical notifications',
    () async {
      final radar = DreamRadarProvider();
      await radar.ensureLoaded('a');
      var n = 0;
      radar.addListener(() => n++);
      for (var i = 0; i < 2; i++) {
        radar.syncFromExams(
          const [
            ExamModel(
              id: 'e',
              title: 'فيزياء',
              start: 0,
              mins: 20,
              qs: [ExamQuestion(n: 'q', max: 10)],
            ),
          ],
          const {'e': SubmissionModel(exam: 'e', graded: true, total: 9)},
        );
      }
      expect(n, 1);
      expect(radar.realGradedSubjectCount, 1);
      await radar.ensureLoaded('b');
      expect(radar.realGradedSubjectCount, 0);
      radar.dispose();
    },
  );
  test(
    'Offline recovery never resumes another account or missing photos',
    () async {
      final raw = jsonEncode([
        {'e': 'e', 'p': '/absent', 's': 's', 'k': 'k'},
      ]);
      await PrefsStorage.setString('upq_v1', raw);
      await PrefsStorage.setString('upq_v2_alice', raw);
      final q = UploadQueueProvider()
        ..setOnline(false)
        ..bindAccount('bob');
      expect(q.itemsForExam('e'), isEmpty);
      q.bindAccount('alice');
      expect(q.hasFailedForExam('e'), isTrue);
      q.setOnline(true);
      expect(q.isBusy, isFalse);
      q.bindAccount(null);
      expect(q.itemsForExam('e'), isEmpty);
      q.dispose();
    },
  );
  test('Reconnect skips permanent errors even with an existing file', () async {
    await PrefsStorage.setString(
      'upq_v2_permanent',
      jsonEncode([
        {
          'e': 'e',
          'p': 'pubspec.yaml',
          's': 's',
          'k': 'k',
          'st': 'er',
          'retry': false,
        },
      ]),
    );
    final queue = UploadQueueProvider()
      ..setOnline(false)
      ..bindAccount('permanent');
    expect(queue.itemsForExam('e').single.filePath, isNotEmpty);
    queue.setOnline(true);
    expect(queue.itemsForExam('e').single.status, UploadStatus.error);
    queue.dispose();
  });
  testWidgets('Timer follows elapsed server time after suspension', (
    tester,
  ) async {
    final auth = _Clock();
    final controller = QuizPlayController(
      quiz: const OnlineQuizModel(
        id: 'q',
        title: 't',
        start: 100000,
        mins: 2,
        questions: [QuizQuestionModel(text: 'q')],
      ),
      authProvider: auth,
      viewLeaderboardOnly: false,
      challengeId: null,
      onError: fail,
      onCelebrate: () {},
    )..init();
    auth.now += 41000;
    await tester.pump(const Duration(seconds: 1));
    expect(controller.remainingSec, 79);
    expect(controller.elapsedSec, 41);
    controller.dispose();
    auth.dispose();
  });
  testWidgets('A failed next paper cannot inherit scores or comments', (
    tester,
  ) async {
    final fake = FakeApiGateway();
    fake.getResponses['sub?'] = {
      'sub': {
        'exam': 'e',
        'graded': true,
        'comment': 'private',
        'scores': [8],
      },
    };
    final c = GradingPaperController(
      exam: const ExamModel(
        id: 'e',
        title: 't',
        start: 0,
        mins: 20,
        qs: [ExamQuestion(n: '1', max: 10)],
      ),
      studentCode: 'a',
      studentName: 'A',
      allRows: [],
      inkColor: Colors.red,
      onFeedback: (msg, {isError = false}) {},
      repository: GradingRepository(fake),
    );
    await c.loadPaper();
    expect(c.commentController.text, 'private');
    fake.failingGets.add('sub?');
    c.code = 'b';
    await c.loadPaper();
    expect(c.commentController.text, isEmpty);
    expect(c.scoreControllers.first.text, isEmpty);
    expect(await c.save(next: false), false);
    c.dispose();
  });
  testWidgets('Expired account respects Play distribution', (tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => AuthProvider()),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SubscriptionLockScreen(
              repository: AuthRepository(FakeApiGateway()),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    if (!AppConfig.isPlayBuild) {
      expect(find.text('جدد اشتراكك'), findsOneWidget);
      return;
    }
    expect(find.text('تحديث حالة الحساب'), findsOneWidget);
    expect(find.textContaining('تيليجرام'), findsNothing);
    expect(find.text('جدد اشتراكك'), findsNothing);
  });
}
