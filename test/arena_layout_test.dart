import 'package:flutter_test/flutter_test.dart';
import 'package:imtihanani/core/theme/app_theme.dart';
import 'package:imtihanani/models/quiz_model.dart';
import 'package:imtihanani/repositories/quiz_repository.dart';
import 'package:imtihanani/repositories/base_repository.dart';
import 'package:imtihanani/screens/quiz/online_quizzes_controller.dart';
import 'package:imtihanani/screens/quiz/widgets/online_quizzes_view.dart';
import 'package:material_ui/material_ui.dart';

import 'phase1_screens_safety_test.dart' show FakeApiGateway;

class _Arena extends OnlineQuizzesController {
  _Arena() : super(QuizRepository(FakeApiGateway())) {
    loading = false;
    tabIndex = 2;
  }

  @override
  final List<OnlineQuizModel> quizzes = [
    const OnlineQuizModel(
      id: 'next',
      title: 'بطولة الغد',
      start: 20000000,
      mins: 20,
    ),
    const OnlineQuizModel(
      id: 'now',
      title: 'بطولة الفيزياء',
      start: 1000000,
      mins: 15,
      questionCount: 20,
    ),
    const OnlineQuizModel(
      id: 'scored',
      title: 'بطولة الكيمياء',
      start: 1000000,
      mins: 15,
      myScore: 94,
    ),
    for (var i = 0; i < 48; i++)
      OnlineQuizModel(
        id: 'done-$i',
        title: 'بطولة قديمة $i',
        start: 900000,
        mins: 15,
        ended: true,
        myScore: 97,
      ),
  ];
}

void main() {
  for (final (width, brightness, scale) in [
    (320.0, Brightness.dark, 1.35),
    (390.0, Brightness.light, 1.0),
    (820.0, Brightness.dark, 1.0),
  ]) {
    testWidgets('RTL arena layout and tournament actions at $width', (t) async {
      final api = FakeApiGateway();
      api.getResponses['quiz/monthly-leaderboard'] = {
        'top20': [
          {'name': 'محمد', 'rank': 1, 'score': 100},
          {'name': 'أحمد', 'rank': 1, 'score': 100},
          {'name': 'ليلى', 'rank': 3, 'score': 95},
        ],
        'myRank': 3,
        'myScore': 95,
      };
      BaseRepository.testGatewayOverride = api;
      addTearDown(() => BaseRepository.testGatewayOverride = null);
      final controller = _Arena();
      final field = TextEditingController();
      final calls = <String>[];
      addTearDown(() async {
        await t.pumpWidget(const SizedBox());
        field.dispose();
        controller.dispose();
        await t.binding.setSurfaceSize(null);
      });
      await t.binding.setSurfaceSize(Size(width, 710));
      await t.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildTheme(brightness, null),
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(width, 710),
              textScaler: TextScaler.linear(scale),
            ),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: ListenableBuilder(
                  listenable: controller,
                  builder: (context, _) => OnlineQuizzesView(
                    controller: controller,
                    colors: AppTheme.colorsFor(brightness, null),
                    isManager: false,
                    myCode: 'G_123456789',
                    myProvince: 'نينوى',
                    nowMs: 1100000,
                    friendCodeController: field,
                    onRefresh: () async {},
                    onSelectTab: controller.selectTab,
                    onStartRandom: () => calls.add('random'),
                    onSelfTest: () => calls.add('training'),
                    onAddFriend: () {},
                    onChallengeFriend: (_, _) {},
                    onRespondChallenge: (_, _) {},
                    onCreateQuiz: () {},
                    onRetryMonthly: () async {},
                    onPlayQuiz: (q) async {
                      calls.add('play-${q.id}');
                    },
                    onShowLeaderboard: (q) => calls.add('rank-${q.id}'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(
        t.getCenter(find.text('عشوائي')).dx,
        greaterThan(t.getCenter(find.text('المتصدرون')).dx),
      );
      expect(
        t.getCenter(find.text('شجرة البطولة')).dx,
        greaterThan(t.getCenter(find.text('غارات الفصول')).dx),
      );
      expect(find.text('بطولة قديمة 47'), findsNothing);
      final live = find.text('دخول البطولة');
      await t.scrollUntilVisible(
        live,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      expect(live, findsOneWidget);
      await t.tap(live);
      await t.ensureVisible(find.text('بطولة الفيزياء'));
      await t.pumpAndSettle();
      await t.tap(find.text('بطولة الفيزياء'));
      expect(calls, ['play-now', 'rank-now']);
      await t.scrollUntilVisible(
        find.text('بطولة قديمة 0'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      await t.tap(find.text('بطولة قديمة 0'));
      expect(calls.last, 'rank-done-0');
      expect(t.takeException(), isNull);
      await t.tap(find.text('عشوائي'));
      await t.pumpAndSettle();
      await t.tap(find.text('ابحث عن منافس'));
      await t.ensureVisible(find.text('تدريب فردي'));
      await t.pumpAndSettle();
      await t.tap(find.text('تدريب فردي'));
      expect(calls.skip(3), ['random', 'training']);
      expect(t.takeException(), isNull);
      await t.tap(find.text('المبارزات'));
      await t.pumpAndSettle();
      expect(find.text('G_123456789'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.tap(find.text('المتصدرون'));
      await t.pumpAndSettle();
      expect(find.text('#1'), findsNWidgets(2));
      await t.tap(find.text('الصحيحة'));
      await t.pumpAndSettle();
      expect(api.calls.last, contains('metric=correct'));
      expect(t.takeException(), isNull);
    });
  }
}
