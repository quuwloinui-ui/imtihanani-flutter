import 'package:flutter_test/flutter_test.dart';
import 'package:imtihanani/core/theme/app_theme.dart';
import 'package:imtihanani/core/theme/theme_provider.dart';
import 'package:imtihanani/models/user_model.dart';
import 'package:imtihanani/providers/auth_provider.dart';
import 'package:imtihanani/repositories/base_repository.dart';
import 'package:imtihanani/screens/schedule/study_schedule_screen.dart';
import 'package:imtihanani/screens/schedule/weekly_plan.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'phase1_screens_safety_test.dart' show FakeApiGateway;

const _physics = 'الفيزياء';
const _math = 'الرياضيات';
const first = Lesson(
  day: 0,
  start: 960,
  minutes: 50,
  pause: 10,
  subject: _physics,
  topic: 'المتسعات',
);

class _User extends AuthProvider {
  String code = 's1';
  void change() {
    code = 's2';
    notifyListeners();
  }

  @override
  UserModel get user =>
      UserModel.fromJson({'role': 'student', 'code': code, 'name': 'طالب'});
}

class _Api extends FakeApiGateway {
  @override
  Future<Map<String, dynamic>> post(
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    calls.add(path);
    return {
      'source': 'ai',
      'advice': 'تدرب على الوزاريات',
      'days': [
        for (final slot in body!['slots'] as List)
          {
            'day': slot['day'],
            'blocks': [
              {...slot as Map, 'topic': 'مهمة من المساعد'},
            ],
          },
      ],
    };
  }
}

Widget _app(_User user, Brightness mode) => MultiProvider(
  providers: [
    ChangeNotifierProvider<AuthProvider>.value(value: user),
    ChangeNotifierProvider(create: (_) => ThemeProvider()),
  ],
  child: MaterialApp(
    theme: AppTheme.buildTheme(mode, null),
    builder: (_, child) =>
        Directionality(textDirection: TextDirection.rtl, child: child!),
    home: const Scaffold(body: StudyScheduleScreen()),
  ),
);
Future<void> press(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Saturday rollover keeps the plan and resets only completion', () {
    final friday = DateTime(2027, 1, 1, 23, 59);
    final done = first.toggle(friday);
    final copy = StudyWeek.decode(StudyWeek([done]).encode());
    expect(copy.lessons.single.done(friday), isTrue);
    expect(copy.lessons.single.done(DateTime(2027, 1, 2)), isFalse);
    expect(copy.minutes, 50);
    expect(copy.asText(), contains('استراحة 10 د'));
    expect(clockText(0), '12:00 ص');
    expect(clockText(720), '12:00 م');
  });
  test(
    'sorts times, rejects overlaps including breaks and midnight crossings',
    () {
      Lesson at(int n) =>
          Lesson(day: 0, start: n, minutes: 30, subject: _math, topic: 'مسائل');
      expect(() => StudyWeek([at(1019), first]), throwsFormatException);
      expect(StudyWeek([at(1020), first]).lessons.first, first);
      expect(() => StudyWeek([at(1411)]), throwsFormatException);
      expect(StudyWeek([at(1410)]).lessons.single.end, 1440);
    },
  );
  test('fills gaps without moving manual commitments or using rest days', () {
    final slots = WeekBuilder(
      days: {0, 3},
      subjects: [_physics, _math],
      start: 900,
      end: 1140,
      focus: 50,
      pause: 10,
    ).generate(StudyWeek([first]));
    expect(slots.where((l) => l.day == 0).map((l) => l.start), [
      900,
      1020,
      1080,
    ]);
    expect(slots.where((l) => l.day == 3).map((l) => l.start), [
      900,
      960,
      1020,
      1080,
    ]);
    expect(StudyWeek([...slots, first]).minutes, 400);
    expect(slots.last.pause, 0);
  });
  test(
    'priority gets more sessions but never displaces an available subject',
    () {
      for (final s in studySubjects) {
        for (final limit in [7, 10]) {
          final slots = WeekBuilder(
            days: {1},
            subjects: studySubjects,
            start: 300,
            end: 300 + limit * 60,
            focus: 50,
            pause: 10,
            priority: s,
          ).generate(StudyWeek([]));
          expect(slots.map((l) => l.subject).toSet().length, 7);
          expect(slots.first.subject, s);
          if (limit > 7) {
            expect(slots.where((l) => l.subject == s).length, greaterThan(1));
          }
        }
      }
    },
  );
  test(
    'AI may not inject extra sessions, unknown subjects or conflicting times',
    () {
      Map<String, dynamic> result(Map<String, dynamic> block) => {
        'source': 'ai',
        'days': [
          {
            'day': 'السبت',
            'blocks': [block],
          },
        ],
      };
      final valid = first.toJson();
      expect(onlineSuggestion([first], result(valid))!.minutes, 50);
      for (final change in [
        {'minutes': 999},
        {'start': 943},
        {'pause': 11},
        {'subject': _math},
        {'topic': ''},
      ]) {
        expect(
          onlineSuggestion([first], result({...valid, ...change})),
          isNull,
        );
      }
      expect(onlineSuggestion([first], {'source': 'ai', 'days': []}), isNull);
      expect(
        onlineSuggestion([first], {...result(valid), 'source': 'local'}),
        isNull,
      );
    },
  );
  for (final mode in Brightness.values) {
    testWidgets(
      'Manual repeat, completion, undo and account isolation at 320px $mode',
      (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(320, 685);
        t.binding.platformDispatcher.platformBrightnessTestValue = mode;
        addTearDown(() {
          t.view.reset();
          t.binding.platformDispatcher.clearPlatformBrightnessTestValue();
        });
        SharedPreferences.setMockInitialValues({
          'study_schedule_v1': 'not-owned',
        });
        final user = _User();
        await t.pumpWidget(_app(user, mode));
        await t.pumpAndSettle();
        await press(t, find.byKey(const Key('plan-manual')));
        await t.enterText(find.byKey(const Key('lesson-topic')), 'هدف تجريبي');
        await t.testTextInput.receiveAction(TextInputAction.done);
        await t.pumpAndSettle();
        await press(t, find.text(weekDays[(dayIndex(DateTime.now()) + 1) % 7]));
        await press(t, find.byKey(const Key('save-lesson')));
        expect(find.text('هدف تجريبي'), findsOneWidget);
        await press(t, find.byTooltip('أنجزت الحصة'));
        final prefs = await SharedPreferences.getInstance();
        final plan = StudyWeek.decode(prefs.getString('study_schedule_v2:s1')!);
        expect(plan.lessons.length, 2);
        expect(plan.lessons.where((l) => l.done(DateTime.now())), hasLength(1));
        await press(t, find.text('تراجع'));
        expect(find.byTooltip('أنجزت الحصة'), findsOneWidget);
        await press(t, find.text("هدف تجريبي"));
        await t.enterText(find.byKey(const Key("lesson-topic")), "هدف معدّل");
        await t.testTextInput.receiveAction(TextInputAction.done);
        await t.pumpAndSettle();
        await press(t, find.byKey(const Key("save-lesson")));
        expect(find.text("هدف معدّل"), findsOneWidget);
        await press(t, find.text("هدف معدّل"));
        await press(t, find.byTooltip("حذف الحصة"));
        await press(t, find.text("حذف"));
        expect(
          StudyWeek.decode(prefs.getString("study_schedule_v2:s1")!).lessons,
          hasLength(1),
        );
        user.change();
        await t.pumpAndSettle();
        expect(find.text('هدف تجريبي'), findsNothing);
        expect(find.text('خطّط لأسبوعك'), findsOneWidget);
        await t.pumpWidget(const SizedBox());
      },
    );
    testWidgets(
      'Preview, cancel, accept timetable and open stats at 320px $mode',
      (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(320, 690);
        t.binding.platformDispatcher.platformBrightnessTestValue = mode;
        addTearDown(() {
          t.view.reset();
          t.binding.platformDispatcher.clearPlatformBrightnessTestValue();
          BaseRepository.testGatewayOverride = null;
        });
        final api = _Api();
        BaseRepository.testGatewayOverride = api;
        SharedPreferences.setMockInitialValues({});
        await t.pumpWidget(_app(_User(), mode));
        await t.pumpAndSettle();
        await press(t, find.byKey(const Key('plan-smart')));
        await press(t, find.byKey(const Key('generate-local')));
        expect(api.calls, isEmpty);
        expect(find.text('توزيع محلي'), findsOneWidget);
        await press(t, find.text('تعديل الخيارات'));
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.containsKey('study_schedule_v2:s1'), isFalse);
        await press(t, find.byKey(const Key('generate-online')));
        expect(api.calls, ['ai/schedule']);
        expect(find.text('خطة الذكاء الاصطناعي'), findsOneWidget);
        await press(t, find.byKey(const Key('accept-week')));
        expect(find.text('جدول الأسبوع'), findsOneWidget);
        await press(t, find.byTooltip('الحصص التالية'));
        expect(find.text('الحصة 4'), findsOneWidget);
        await press(t, find.byTooltip('الحصص السابقة'));
        expect(find.text('الحصة 1'), findsOneWidget);
        final plan = StudyWeek.decode(prefs.getString('study_schedule_v2:s1')!);
        expect(plan.lessons, hasLength(24));
        expect(plan.minutes, 1200);
        expect(plan.lessons.last.topic, 'مهمة من المساعد');
        await t.drag(find.byType(ListView).first, const Offset(0, 450));
        await t.pumpAndSettle();
        await press(t, find.text('الإنجاز'));
        await press(t, find.text('الأيام'));
        await t.pumpWidget(const SizedBox());
      },
    );
  }
}
