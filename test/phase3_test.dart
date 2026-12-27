import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:imtihanani/screens/study_room/solo_clock.dart';
import 'package:imtihanani/screens/study_room/study_room_screen.dart';
import 'package:imtihanani/screens/student/smart_coach.dart';
import 'package:imtihanani/screens/ministerial/practice_paper.dart';
import 'package:imtihanani/services/curriculum_search.dart';
import 'package:imtihanani/core/data/ministerial_questions_2027.dart';
import 'package:imtihanani/core/theme/theme_provider.dart';
import 'package:imtihanani/providers/auth_provider.dart';
import 'package:imtihanani/models/exam_model.dart';
import 'package:imtihanani/models/user_model.dart';
import 'package:imtihanani/models/submission_model.dart';
import 'package:imtihanani/repositories/base_repository.dart';
import 'repositories_test.dart' show FakeGateway;

class _Student extends AuthProvider {
  @override
  UserModel get user =>
      const UserModel(code: 's1', id: 's1', name: 'علي', role: 'student');
}

const item = MinisterialQaItem(
    subject: 'الفيزياء',
    chapter: 'التيار الكهربائي',
    round: 'الأول',
    year: '2024',
    question: 'عرّف قانون أوم',
    answer: 'نص الحل');
void main() {
  test('clock recovers elapsed time after app restart and preserves pauses',
      () {
    final clock = SoloClock('a')..toggle(1000);
    final recovered = SoloClock.restore('a', clock.encode());
    expect(recovered.remaining(61000), 1440);
    recovered.toggle(61000);
    expect(recovered.remaining(160000), 1440);
    recovered.toggle(160000);
    expect(recovered.remaining(1600000), 0);
    expect(SoloClock.forStudent('a'), isNot(same(SoloClock.forStudent('b'))));
  });
  test('Iraqi greetings do not intercept a question after the greeting',
      () async {
    expect(CurriculumSearch.smallTalk('السلام عليكم ورحمة الله'),
        contains('وعليكم السلام'));
    expect(CurriculumSearch.smallTalk('هلا شلونك؟'), contains('بخير'));
    expect(CurriculumSearch.smallTalk('شكراً'), contains('تدل'));
    expect(CurriculumSearch.smallTalk('السلام عليكم شنو قانون اوم؟'), isNull);
    expect(await CurriculumSearch.find('السلام عليكم شنو قانون اوم؟', [item]),
        [item]);
    expect(await CurriculumSearch.find('شنو الاحتكاك؟', [item]), isEmpty);
  });
  test('Iraqi curriculum search resolves a real offline bank query', () async {
    final bank = await ensureMinisterialQuestionsLoaded();
    final results =
        await CurriculumSearch.find('شنو تأثير الأيون المشترك؟', bank);
    expect(results, isNotEmpty);
    expect(results.first.subject, 'الكيمياء');
    expect(results.first.answer, isNotEmpty);
  });
  test(
      'coach normalizes scores, tracks chronological trend and excludes missing subjects',
      () {
    final exams = [
      for (final i in [2, 1, 3])
        ExamModel(
            id: '$i',
            title: 'فيزياء',
            start: i,
            mins: 60,
            qs: const [ExamQuestion(n: '1', max: 50)])
    ];
    final plan = StudyPlan(
        exams,
        {
          '1': const SubmissionModel(exam: '1', total: 30, graded: true),
          '2': const SubmissionModel(
              exam: '2', total: 40, graded: true, scores: [40])
        },
        90);
    expect(plan.review['الفيزياء'], contains('10.0'));
    expect(plan.average, 70);
    expect(plan.subjects.single.trend, 20);
    expect(plan.needed, closeTo(93.333, 0.01));
    expect(StudyPlan([], {}, 95).average, isNull);
  });
  testWidgets('solo clock survives dark theme and room remount',
      (tester) async {
    final gateway = FakeGateway();
    BaseRepository.testGatewayOverride = gateway;
    final clock = SoloClock.forStudent('s1')
      ..reset(1500)
      ..toggle(DateTime.now().millisecondsSinceEpoch - 123000);
    final initial = clock.startedAt;
    addTearDown(() {
      clock.reset(1500);
      BaseRepository.testGatewayOverride = null;
    });
    Widget app(ThemeMode mode, bool room) => MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>(create: (_) => _Student()),
              ChangeNotifierProvider(create: (_) => ThemeProvider())
            ],
            child: MaterialApp(
                themeMode: mode,
                darkTheme: ThemeData.dark(),
                home: Scaffold(
                    body: room ? const StudyRoomScreen() : const SizedBox())));
    await tester.pumpWidget(app(ThemeMode.light, true));
    await tester.pump();
    expect(find.text('إيقاف مؤقت'), findsOneWidget);
    await tester.pumpWidget(app(ThemeMode.dark, true));
    await tester.pumpWidget(app(ThemeMode.dark, false));
    await tester.pumpWidget(app(ThemeMode.dark, true));
    await tester.pump();
    expect(clock.startedAt, initial);
    expect(clock.remaining(DateTime.now().millisecondsSinceEpoch),
        lessThanOrEqualTo(1377));
    expect(find.text('إيقاف مؤقت'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
      'paper displays subject, six sections, instructions and time without answers',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: PracticePaper(
                    subject: 'فيزياء',
                    branch: 'العلمي',
                    kind: 'وزاري شامل',
                    time: 'ثلاث ساعات',
                    count: 5,
                    marks: 20,
                    items: List.filled(6, item))))));
    expect(find.textContaining('ثلاث ساعات'), findsOneWidget);
    expect(find.textContaining('100'), findsOneWidget);
    expect(find.text('س6 /'), findsOneWidget);
    expect(find.textContaining('أجب عن 5'), findsOneWidget);
    expect(find.text(item.answer), findsNothing);
  });
  testWidgets(
      'an active participant can cancel exit or confirm a single forfeit',
      (tester) async {
    final gateway = FakeGateway();
    final room = {
      'id': 'r',
      'status': 'active',
      'mode': 'group',
      'members': [
        {'code': 's1', 'status': 'active'}
      ]
    };
    gateway.reply = {
      'rooms': [room],
      'room': {
        ...room,
        'status': 'finished',
        'members': [
          {'code': 's1', 'status': 'left', 'forfeited': true}
        ]
      }
    };
    BaseRepository.testGatewayOverride = gateway;
    addTearDown(() => BaseRepository.testGatewayOverride = null);
    final key = GlobalKey<StudyRoomState>();
    await tester.pumpWidget(MultiProvider(providers: [
      ChangeNotifierProvider<AuthProvider>(create: (_) => _Student()),
      ChangeNotifierProvider(create: (_) => ThemeProvider())
    ], child: MaterialApp(home: Scaffold(body: StudyRoomScreen(key: key)))));
    await tester.pump();
    await tester.pump();
    final no = key.currentState!.requestExit();
    await tester.pumpAndSettle();
    expect(find.text('هل تريد الخروج؟ سوف تخسر'), findsOneWidget);
    await tester.tap(find.text('البقاء'));
    await tester.pumpAndSettle();
    expect(await no, false);
    expect(gateway.calls, isNot(contains('POST study-room/leave')));
    final yes = key.currentState!.requestExit();
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأكيد الخروج'));
    await tester.pumpAndSettle();
    expect(await yes, true);
    expect(gateway.calls.where((c) => c == 'POST study-room/leave').length, 1);
    await tester.pumpWidget(const SizedBox());
  });
}
