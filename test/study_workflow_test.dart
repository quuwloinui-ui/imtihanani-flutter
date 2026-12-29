import 'dart:async';

import 'package:imtihanani/screens/student/student_home_hub.dart';
import 'package:imtihanani/widgets/fullscreen_viewer.dart';
import 'package:imtihanani/screens/student/smart_coach.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:imtihanani/core/constants/app_constants.dart';
import 'package:imtihanani/core/data/ministerial_questions_2027.dart';
import 'package:imtihanani/core/storage/mistake_notebook_service.dart';
import 'package:imtihanani/core/storage/prefs_storage.dart';
import 'package:imtihanani/core/theme/theme_provider.dart';
import 'package:imtihanani/models/exam_model.dart';
import 'package:imtihanani/models/quiz_model.dart';
import 'package:imtihanani/models/submission_model.dart';
import 'package:imtihanani/providers/auth_provider.dart';
import 'package:imtihanani/providers/student_exams_provider.dart';
import 'package:imtihanani/providers/upload_queue_provider.dart';
import 'package:imtihanani/repositories/base_repository.dart';
import 'package:imtihanani/repositories/exam_repository.dart';
import 'package:imtihanani/repositories/grading_repository.dart';
import 'package:imtihanani/repositories/quiz_repository.dart';
import 'package:imtihanani/screens/grading/grading_paper_controller.dart';
import 'package:imtihanani/screens/ministerial/ministerial_screen.dart';
import 'package:imtihanani/screens/quiz/quiz_play_controller.dart';
import 'package:imtihanani/screens/quiz/self_test_controller.dart';
import 'package:imtihanani/screens/student/daily_review.dart';
import 'package:imtihanani/screens/student/student_exam_detail_controller.dart';
import 'package:imtihanani/services/notification_service.dart';

import 'phase1_screens_safety_test.dart' show FakeApiGateway;

class _Clock extends AuthProvider {
  int now = 100000;
  @override
  int nowMs() => now;
}

class _DelayedBank extends QuizRepository {
  final gate = Completer<Map<String, dynamic>>();
  @override
  Future<Map<String, dynamic>> bank() => gate.future;
}

const exam = ExamModel(
  id: 'e1',
  title: 'الرياضيات',
  start: 0,
  mins: 2,
  qs: [ExamQuestion(n: '1', max: 10)],
);
const receipt = {
  'exam': 'e1',
  'n': 1,
  'pages': [
    {'i': 0, 'key': 'abc', 'v': 2},
  ],
  'done': true,
  'doneAt': 95000,
  'receipt': 'abc123',
};
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeApiGateway fake;
  late _Clock auth;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await PrefsStorage.init();
  });
  setUp(() {
    fake = FakeApiGateway();
    auth = _Clock();
    BaseRepository.testGatewayOverride = fake;
    fake.getResponses['sub?'] = {'revision': 'v1', 'sub': receipt};
  });
  tearDown(() {
    BaseRepository.testGatewayOverride = null;
    MistakeNotebookService.bindAccount(null);
    auth.dispose();
  });
  GradingPaperController paper([String who = 'g1']) => GradingPaperController(
    graderCode: who,
    exam: exam,
    studentCode: 'one',
    studentName: 'الطالب',
    allRows: [],
    inkColor: Colors.red,
    onFeedback: (msg, {isError = false}) {},
    repository: GradingRepository(fake),
  );
  test(
    'Grade input accepts Arabic decimals and rejects invalid or blank entries',
    () {
      expect(GradingPaperController.parseScore('٨٫٥'), 8.5);
      expect(GradingPaperController.parseScore('۶،۵'), 6.5);
      for (final s in ['', '-1', 'NaN', '8.55', '∞', '1e3']) {
        expect(GradingPaperController.parseScore(s), isNull);
      }
    },
  );
  testWidgets(
    'Draft is scoped to grader and revision and is cleared after successful save',
    (tester) async {
      var c = paper();
      await c.loadPaper();
      expect(await c.save(next: false), isFalse);
      c.scoreControllers.single.text = '11';
      expect(await c.save(next: false), isFalse);
      expect(fake.calls.where((v) => v == 'POST grade'), isEmpty);
      c.scoreControllers.single.text = '٨٫٥';
      c.commentController.text = 'ملاحظة';
      final page = c.strokesPerPage.single;
      c.pushUndo(page, '[]');
      page.add(DrawStroke(colorHex: '#FF0000', width: 3, points: [3, 5, 7, 8]));
      c.notifyViewChanged();
      c.undo();
      expect(page, isEmpty);
      c.redo();
      expect(page.single.points.length, 4);
      await tester.pump(const Duration(milliseconds: 700));
      c.dispose();
      expect(await GradingPaperController.lastPaper('g1', exam.id), 'one');
      c = paper('g2');
      await c.loadPaper();
      expect(c.commentController.text, isEmpty);
      c.dispose();
      c = paper();
      await c.loadPaper();
      expect(c.commentController.text, 'ملاحظة');
      expect(c.strokesPerPage.single.single.points.length, 4);
      expect(c.scoreControllers.single.text, '٨٫٥');
      fake.failingPosts.add('grade');
      expect(await c.save(next: false), isFalse);
      c.dispose();
      fake.failingPosts.clear();
      c = paper();
      await c.loadPaper();
      expect(c.commentController.text, 'ملاحظة');
      fake.postResponses['grade'] = {'ok': true, 'revision': 'v2'};
      expect(await c.save(next: false), isTrue);
      c.dispose();
      c = paper();
      await c.loadPaper();
      expect(c.commentController.text, isEmpty);
      c.commentController.text = 'مسودة قديمة';
      c.dispose();
      fake.getResponses['sub?'] = {'revision': 'v3', 'sub': receipt};
      c = paper();
      await c.loadPaper();
      expect(c.commentController.text, isEmpty);
      c.dispose();
    },
  );
  test('Partial notification sync preserves unrelated exams', () {
    expect(NotificationService.retainedIds({'a', 'b'}, {'b'}, full: false), {
      'a',
      'b',
    });
    expect(NotificationService.retainedIds({'a', 'b'}, {'b'}, full: true), {
      'b',
    });
  });
  testWidgets(
    'Confirmed receipt survives refresh and suppresses final-minute warnings',
    (t) async {
      final queue = UploadQueueProvider();
      final messages = <String>[];
      final c = StudentExamDetailController(
        exam: exam,
        authProvider: auth,
        uploadQueueProvider: queue,
        onMessage: (m, {isError = false}) => messages.add(m),
        onCelebrate: () {},
        repository: GradingRepository(fake),
      );
      await c.loadInitial();
      c.onTick();
      expect(c.sub.receipt, 'abc123');
      expect(c.sub.doneAt, 95000);
      expect(c.sub.pages.single.identity, {'i': 0, 'key': 'abc', 'v': 2});
      expect(messages, isEmpty);
      await c.finishSubmission();
      expect(fake.calls, isNot(contains('POST finish')));
      c.dispose();
      queue.dispose();
      await t.pump();
    },
  );
  testWidgets('Exam refresh is shared and explicit reload still works', (
    tester,
  ) async {
    final vm = StudentExamsProvider(repo: ExamRepository(fake));
    await Future.wait([vm.ensureRecent(auth), vm.ensureRecent(auth)]);
    await vm.ensureRecent(auth);
    expect(fake.calls.where((v) => v == 'GET exams').length, 1);
    expect(fake.calls.where((v) => v == 'GET my').length, 1);
    await vm.load(auth);
    expect(fake.calls.where((v) => v == 'GET exams').length, 2);
    vm.dispose();
    await tester.pump();
  });
  testWidgets('Duel countdown uses the deadline for a player arriving late', (
    tester,
  ) async {
    final c = QuizPlayController(
      quiz: const OnlineQuizModel(
        id: 'q',
        title: 'تدريب',
        start: 0,
        mins: 3,
        questions: [QuizQuestionModel(text: 'a')],
      ),
      authProvider: auth,
      viewLeaderboardOnly: false,
      challengeId: 'match',
      roundEndsAt: 119000,
      onError: fail,
      onCelebrate: () {},
    )..init();
    expect(c.remainingSec, 19);
    auth.now += 14000;
    await tester.pump(const Duration(seconds: 1));
    expect(c.remainingSec, 5);
    c.dispose();
  });
  test(
    'Review keeps accounts and identical prompts in separate subjects apart',
    () async {
      MistakeNotebookService.bindAccount('a');
      for (final subject in ['كيمياء', 'أحياء']) {
        await MistakeNotebookService.recordMistake(
          subject: subject,
          chapter: 'أول',
          question: 'ما هو؟',
          modelAnswer: subject,
          userAnswer: '-',
        );
      }
      expect(DailyReview.focus('كيمياء').single.subject, 'كيمياء');
      MistakeNotebookService.bindAccount('b');
      expect(DailyReview.focus('كيمياء'), isEmpty);
      MistakeNotebookService.bindAccount('a');
      for (int i = 0; i < 2; i++) {
        await MistakeNotebookService.recordCorrect(
          'ما هو؟',
          subject: 'كيمياء',
          chapter: 'أول',
        );
      }
      expect(MistakeNotebookService.loadAll().single.subject, 'أحياء');
    },
  );
  testWidgets(
    'Practice is usable while offline and an invalid answer does not pause the clock',
    (tester) async {
      MistakeNotebookService.bindAccount('local');
      setMinisterialQuestionsForTest([
        const MinisterialQaItem(
          subject: 'رياضيات',
          chapter: '1',
          year: '2018',
          round: '1',
          question: 'محلي',
          answer: 'جواب',
        ),
      ]);
      final bank = _DelayedBank();
      final errors = <String>[];
      final c = SelfTestController(
        repository: bank,
        onError: errors.add,
        onVoiceAppend: (_) {},
      );
      final load = c.loadBank();
      expect(c.loading, isFalse);
      c.selectSubject('رياضيات');
      await c.checkAnswer(c.practice.single, '');
      expect(errors, isNotEmpty);
      bank.gate.complete({
        'questions': [
          {'id': 'cloud', 't': 'سحابي', 'subject': 'رياضيات'},
        ],
      });
      await load;
      expect(c.practice.single.text, 'محلي');
      await tester.pump(const Duration(seconds: 2));
      expect(c.qRemainingSec, lessThan(1800));
      c.clearSubject();
      expect(c.groupedSubjects['رياضيات']!.length, 2);
      c.dispose();
    },
  );
  test('Weakest question points to the same corrected exam', () {
    final plan = StudyPlan(
      [exam],
      {
        'e1': const SubmissionModel(
          exam: 'e1',
          graded: true,
          total: 7,
          scores: [7],
        ),
      },
      95,
    );
    expect(plan.papers['الرياضيات']?.id, 'e1');
    expect(plan.review['الرياضيات'], contains('3.0'));
  });
  testWidgets('Home prioritizes the open exam over a practice session', (
    t,
  ) async {
    fake.getResponses['exams'] = {
      'exams': [
        {'id': 'exam', 'title': 'امتحان اليوم', 'start': 50000, 'mins': 60},
      ],
    };
    final data = StudentExamsProvider(repo: ExamRepository(fake));
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<StudentExamsProvider>.value(value: data),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Directionality(
              textDirection: TextDirection.rtl,
              child: StudentHomeHub(onOpenTab: (_) {}),
            ),
          ),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 100));
    await t.pump();
    expect(find.text('امتحان اليوم'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    data.dispose();
  });
  testWidgets('Reference panel opens and closes on a narrow grading viewport', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(355, 780);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => ThemeProvider(),
        child: const MaterialApp(
          home: FullscreenViewer(
            items: [ViewerPageItem(apiPath: 'img?e=e1', strokes: [])],
            editable: true,
            modelAnswerIds: ['a1'],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.ensureVisible(find.text('النموذج'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('النموذج'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('الجواب النموذجي'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pump();
    expect(find.text('الجواب النموذجي'), findsNothing);
  });
  for (final dark in [false, true]) {
    testWidgets(
      'Ministerial question, font and independent marks survive reopening dark=$dark',
      (tester) async {
        MistakeNotebookService.bindAccount('reader-$dark');
        final subject = AppConstants.iraqi6thSubjects.first;
        setMinisterialQuestionsForTest([
          for (final i in [1, 2])
            MinisterialQaItem(
              subject: subject,
              chapter: 'فصل',
              year: '2016',
              round: 'الأول',
              question: 'سؤال $i',
              answer: 'جواب $i',
              originalIndex: i,
            ),
        ]);
        Future<void> open() async {
          await tester.pumpWidget(
            ChangeNotifierProvider(
              create: (_) => ThemeProvider(),
              child: MaterialApp(
                theme: dark ? ThemeData.dark() : ThemeData.light(),
                home: const Scaffold(
                  body: Directionality(
                    textDirection: TextDirection.rtl,
                    child: MinisterialScreen(),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        Future<void> press(Finder f) async {
          await tester.ensureVisible(f);
          await tester.tap(f);
          await tester.pumpAndSettle();
        }

        await open();
        await press(find.text('السؤال التالي'));
        for (final label in ['حفظ السؤال', 'سؤال صعب', 'تكبير الخط']) {
          await press(find.byTooltip(label));
        }
        await tester.pumpWidget(const SizedBox());
        await open();
        expect(find.text('سؤال 2'), findsOneWidget);
        expect(find.byIcon(Icons.bookmark), findsOneWidget);
        expect(find.byIcon(Icons.flag), findsOneWidget);
        expect(
          tester.widget<EditableText>(find.text('سؤال 2')).style.fontSize,
          20,
        );
        await press(find.text('المحفوظة'));
        expect(find.text('سؤال 2'), findsOneWidget);
        expect(find.text('جواب 2'), findsNothing);
      },
    );
  }
}
