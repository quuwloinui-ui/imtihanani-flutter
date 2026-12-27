import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtihanani/repositories/base_repository.dart';
import 'package:imtihanani/screens/quiz/tribes/tribe_screen.dart';
import 'package:imtihanani/screens/quiz/tribes/tribe_art.dart';
import 'phase1_screens_safety_test.dart' show FakeApiGateway;

void main() {
  const team = {
    'id': 'abcdefgh',
    'name': 'صقور بغداد',
    'count': 13,
    'avatar': 2,
    'notice': 1
  };
  final dashboard = <String, dynamic>{
    'tribe': team,
    'avatar': 4,
    'role': 'leader',
    'code': 'chief',
    'war': {
      'mine': {'seconds': 3600, 'points': 3},
      'week': '2026-03-14',
      'rival': {
        'name': 'أسود العراق',
        'id': 'bbbbbbbb',
        'avatar': 1,
        'seconds': 7200,
        'points': 2
      },
      'cup': {'state': 'live', 'subject': 'الفيزياء', 'host': 'bbbbbbbb'}
    }
  };
  late FakeApiGateway api;
  setUp(() {
    api = FakeApiGateway();
    BaseRepository.testGatewayOverride = api;
  });
  tearDown(() {
    BaseRepository.testGatewayOverride = null;
  });
  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl, child: TribeScreen())));
    await tester.pumpAndSettle();
  }

  testWidgets('Find by code, request a seat and refresh approval',
      (tester) async {
    api.getResponses['tribe/search'] = {
      'items': [team]
    };
    await open(tester);
    await tester.enterText(find.byType(TextField), 'abcdefgh');
    await tester.tap(find.byTooltip('بحث'));
    await tester.pumpAndSettle();
    expect(api.calls, contains('GET tribe/search?q=abcdefgh'));
    await tester.tap(find.text('انضمام'));
    await tester.pumpAndSettle();
    api.getResponses['tribe/home'] = {'pending': team};
    await tester.tap(find.text('تأكيد'));
    await tester.pumpAndSettle();
    expect(api.calls, contains('POST tribe/join'));
    expect(find.text('إلغاء الطلب'), findsOneWidget);
    api.getResponses['tribe/home'] = {...dashboard, 'role': 'member'};
    await tester.tap(find.byTooltip('تحديث'));
    await tester.pumpAndSettle();
    expect(find.text('قبيلتي'), findsOneWidget);
    expect(find.byTooltip('إدارة القبيلة'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
      'Crests, official notices and member portraits use a closed catalog',
      (tester) async {
    api.getResponses['tribe/home'] = dashboard;
    await open(tester);
    await tester.tap(find.byTooltip('إدارة القبيلة'));
    await tester.pumpAndSettle();
    expect(
        find.descendant(
            of: find.byType(AlertDialog), matching: find.byType(TribeArt)),
        findsNWidgets(8));
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(api.calls, contains('POST tribe/settings'));
    await tester.scrollUntilVisible(find.text('صورتي في القبيلة'), 250,
        scrollable: find
            .descendant(
                of: find.byType(ListView), matching: find.byType(Scrollable))
            .first);
    await tester.tap(find.text('صورتي في القبيلة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(api.calls, contains('POST tribe/avatar'));
    expect(tester.takeException(), isNull);
  });
  testWidgets('Rival tournament uses choice buttons only and submits once',
      (tester) async {
    api.getResponses['tribe/home'] = dashboard;
    api.getResponses['tribe/questions'] = {
      'week': '2026-03-14',
      'questions': [
        {
          't': 'سؤال',
          'opts': ['صح', 'خطأ']
        }
      ]
    };
    api.postResponses['tribe/submit'] = {'score': 1, 'total': 1};
    await open(tester);
    await tester.ensureVisible(find.text('شارك في البطولة'));
    await tester.tap(find.text('شارك في البطولة'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.text('صح'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تسليم الإجابات'));
    await tester.pumpAndSettle();
    expect(api.calls.where((s) => s == 'POST tribe/submit'), hasLength(1));
    expect(tester.takeException(), isNull);
  });
}
