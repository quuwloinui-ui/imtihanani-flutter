import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtihanani/core/storage/prefs_storage.dart';
import 'package:imtihanani/core/theme/theme_provider.dart';
import 'package:imtihanani/providers/auth_provider.dart';
import 'package:imtihanani/providers/chat_provider.dart';
import 'package:imtihanani/repositories/auth_repository.dart';
import 'package:imtihanani/repositories/base_repository.dart';
import 'package:imtihanani/repositories/chat_repository.dart';
import 'package:imtihanani/repositories/exam_repository.dart';
import 'package:imtihanani/screens/chat/chat_screen_controller.dart';
import 'package:imtihanani/screens/study_pulse.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'phase1_screens_safety_test.dart' show FakeApiGateway;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeApiGateway fake;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    fake = FakeApiGateway();
    BaseRepository.testGatewayOverride = fake;
    await PrefsStorage.init();
  });
  tearDown(() => BaseRepository.testGatewayOverride = null);
  test(
    'One scoped request for exams plus submissions, averages only on request',
    () async {
      fake.getResponses['exams?mine=1'] = {
        'exams': [],
        'subs': [
          {'exam': 'e'},
        ],
      };
      final repo = ExamRepository(fake);
      expect(
        (await repo.studentOverview(combined: true))['subs'],
        hasLength(1),
      );
      await repo.studentOverview(combined: true, averages: true);
      expect(fake.calls, ['GET exams?mine=1', 'GET exams?mine=1&avg=1']);
    },
  );
  test('Older or rolled back Workers still return submissions', () async {
    fake.getResponses['exams'] = {
      'exams': ['e'],
      'subs': <String, dynamic>{},
      'now': 44,
    };
    fake.getResponses['my'] = {
      'subs': ['s'],
      'now': 11,
    };
    final repo = ExamRepository(fake);
    for (final combined in [true, false]) {
      final data = await repo.studentOverview(combined: combined);
      expect(data['subs'], ['s']);
      expect(data['exams'], ['e']);
      expect(data['now'], 44);
    }
    expect(fake.calls, ['GET exams?mine=1', 'GET my', 'GET exams', 'GET my']);
  });
  test('Parallel profile refreshes share a request without accepting another identity', () async {
    fake.postResponses['login'] = {
      'user': {'id': 't1', 'code': 't1', 'name': 'A', 'role': 'student'},
    };
    final auth = AuthProvider(repository: AuthRepository(fake));
    addTearDown(auth.dispose);
    final theme = ThemeProvider();
    addTearDown(theme.dispose);
    await auth.login('t1', 'password', theme);
    fake.calls.clear();
    fake.getResponses['boot'] = {
      'user': {'code': 't2', 'name': 'B', 'role': 'student'},
    };
    await Future.wait([auth.refreshUser(), auth.refreshUser()]);
    expect(fake.calls, ['GET boot']);
    expect(auth.user?.code, 't1');
    fake.getResponses['boot'] = {
      'user': {
        'code': 't1',
        'name': 'C',
        'role': 'student',
        'examOverview': true,
      },
    };
    await auth.refreshUser();
    expect(auth.user?.examOverview, isTrue);
  });
  testWidgets(
    'Covered chats do not poll or issue redundant news queries on short menus',
    (tester) async {
      final badges = ChatProvider();
      final chat = ChatScreenController(
        role: 'student',
        userCode: 'a',
        chatProvider: badges,
        onError: fail,
        onScrollToBottom: () {},
        repository: ChatRepository(fake),
      );
      addTearDown(badges.dispose);
      fake.getResponses['news'] = {'news': [], 'v': 'one'};
      await chat.loadRooms();
      fake.calls.clear();
      chat.setVisible(false);
      await tester.pump(const Duration(seconds: 1));
      chat.setVisible(true);
      expect(fake.calls, isEmpty);
      await tester.pump(const Duration(seconds: 4));
      expect(fake.calls, ['GET news?x=1&v=one']);
      fake.calls.clear();
      chat.setVisible(false);
      await tester.pump(const Duration(minutes: 2));
      expect(fake.calls, isEmpty);
      chat.setVisible(true);
      await tester.pump();
      expect(fake.calls, ['GET news?x=1&v=one']);
      chat.dispose();
    },
  );
  testWidgets('Study tab transitions preserve heartbeat and activity edges', (
    tester,
  ) async {
    Widget tab(String page) =>
        StudyPulse(code: 's', page: page, child: const SizedBox());
    await tester.pumpWidget(tab('ex'));
    await tester.pumpWidget(tab('qa'));
    await tester.pumpWidget(tab('min'));
    expect(fake.calls, ['POST study/pulse']);
    await tester.pump(const Duration(seconds: 45));
    expect(fake.calls, hasLength(2));
    await tester.pumpWidget(tab('account'));
    expect(fake.calls, hasLength(3));
    await tester.pump(const Duration(seconds: 45));
    expect(fake.calls, hasLength(3));
    await tester.pumpWidget(const SizedBox());
  });
}
