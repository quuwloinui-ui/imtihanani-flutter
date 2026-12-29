import 'package:flutter_test/flutter_test.dart';
import 'package:imtihanani/core/storage/prefs_storage.dart';
import 'package:imtihanani/core/theme/app_theme.dart';
import 'package:imtihanani/core/theme/theme_provider.dart';
import 'package:imtihanani/models/user_model.dart';
import 'package:imtihanani/providers/auth_provider.dart';
import 'package:imtihanani/providers/chat_provider.dart';
import 'package:imtihanani/repositories/base_repository.dart';
import 'package:imtihanani/screens/chat/chat_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'phase1_screens_safety_test.dart' show FakeApiGateway;

class _ChatApi extends FakeApiGateway {
  final receipts = <Map<String, dynamic>>[];

  @override
  Future<Map<String, dynamic>> post(
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    if (path == 'chat/read') receipts.add(body!);
    return super.post(path, body);
  }

  Set<String> get seen => {
    for (final b in receipts)
      for (final item in b['items'] as List) item['id'] as String,
  };
}

class _User extends AuthProvider {
  @override
  UserModel get user =>
      UserModel.fromJson({'code': 's1', 'role': 'student', 'name': 'طالب'});
}

Widget _host([Brightness mode = Brightness.light]) => MultiProvider(
  providers: [
    ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
    ChangeNotifierProvider<AuthProvider>(create: (_) => _User()),
    ChangeNotifierProvider<ChatProvider>(create: (_) => ChatProvider()),
  ],
  child: MaterialApp(
    theme: AppTheme.buildTheme(mode, null),
    home: const Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(body: ChatScreen()),
    ),
  ),
);

Map<String, dynamic> incoming(String id, {int ed = 0}) => {
  'id': id,
  'c': 'grader',
  'r': 'grader',
  't': 'إجابة المصحح $id',
  'at': 1000,
  'ed': ed,
  'canAck': true,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _ChatApi api;
  void feed(List<Map<String, dynamic>> rows, {String version = 'v1'}) {
    api.getResponses['chat?room=d_s1'] = {
      'msgs': rows,
      'v': version,
      'w': true,
    };
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PrefsStorage.init();
    api = _ChatApi()
      ..getResponses['rooms'] = {
        'rooms': [
          {'id': 'd_s1', 'name': 'المصحح', 'w': true},
        ],
      }
      ..postResponses['chat/read'] = {'ok': true};
    BaseRepository.testGatewayOverride = api;
    feed([incoming('one')]);
  });
  tearDown(() => BaseRepository.testGatewayOverride = null);

  for (final mode in Brightness.values) {
    testWidgets(
      'Only confirmed outgoing messages gain a second check on refresh in ${mode.name}',
      (t) async {
        final mine = {'id': 'mine', 'c': 's1', 't': 'سؤال الطالب', 'at': 1008};
        feed([mine]);
        await t.pumpWidget(_host(mode));
        await t.pumpAndSettle();
        expect(find.byIcon(Icons.check_rounded), findsOneWidget);
        expect(find.byIcon(Icons.done_all_rounded), findsNothing);
        feed([
          {...mine, 'read': true},
        ], version: 'v2');
        await t.pump(const Duration(seconds: 6));
        await t.pumpAndSettle();
        expect(find.byIcon(Icons.done_all_rounded), findsOneWidget);
        expect(find.byIcon(Icons.check_rounded), findsNothing);
        expect(api.receipts, isEmpty);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets(
    'Visible messages are batched once with their edit revision. Preview cache stays unread',
    (t) async {
      feed([for (int i = 0; i < 40; i++) incoming('r$i', ed: i + 100)]);
      await t.pumpWidget(_host());
      await t.pumpAndSettle();
      expect(api.receipts, isEmpty);
      await t.pump(const Duration(milliseconds: 600));
      expect(api.receipts, hasLength(1));
      expect(api.receipts.single['room'], 'd_s1');
      expect(api.seen, contains('r39'));
      expect(api.seen, isNot(contains('r0')));
      expect(
        api.receipts.single['items'],
        contains(equals({'id': 'r39', 'ed': 139})),
      );
      await t.pump(const Duration(seconds: 1));
      expect(api.receipts, hasLength(1));
      final scroll = t.widget<ListView>(find.byType(ListView)).controller!;
      for (var i = 0; i < 3; i++) {
        scroll.jumpTo(scroll.position.maxScrollExtent);
        await t.pumpAndSettle();
      }
      await t.pump(const Duration(milliseconds: 650));
      expect(api.seen, contains('r0'));
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Polling during an open conversation acknowledges just the new and changed bubbles',
    (t) async {
      await t.pumpWidget(_host());
      await t.pumpAndSettle();
      await t.pump(const Duration(milliseconds: 600));
      expect(api.seen, {'one'});
      feed([incoming('one'), incoming('two')], version: 'v2');
      await t.pump(const Duration(seconds: 5));
      await t.pumpAndSettle();
      await t.pump(const Duration(milliseconds: 600));
      expect(api.receipts.last['items'], [
        {'id': 'two', 'ed': 0},
      ]);
      feed([incoming('one', ed: 23), incoming('two')], version: 'v3');
      await t.pump(const Duration(seconds: 5));
      await t.pumpAndSettle();
      await t.pump(const Duration(milliseconds: 600));
      expect(api.receipts.last['items'], [
        {'id': 'one', 'ed': 23},
      ]);
      expect(api.receipts, hasLength(3));
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Covered and background rooms cannot produce a read receipt', (
    t,
  ) async {
    await t.pumpWidget(_host());
    await t.pumpAndSettle();
    final context = t.element(find.byType(ChatScreen));
    final nav = Navigator.of(context);
    showDialog<void>(
      context: context,
      builder: (_) => const AlertDialog(content: Text('انتظر')),
    );
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 1));
    expect(api.receipts, isEmpty);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    nav.pop();
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 1));
    expect(api.receipts, isEmpty);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    await t.pump(const Duration(milliseconds: 700));
    expect(api.seen, {'one'});
    await t.pumpWidget(const SizedBox());
  });

  testWidgets(
    'Leaving immediately cancels receipts, legacy responses need no extra requests',
    (t) async {
      await t.pumpWidget(_host());
      await t.pumpAndSettle();
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
      expect(api.receipts, isEmpty);
      feed([incoming('legacy')..remove('canAck')]);
      await t.pumpWidget(_host());
      await t.pumpAndSettle();
      await t.pump(const Duration(seconds: 1));
      expect(api.receipts, isEmpty);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Failed receipts retry silently and do not turn the incoming bubble into an outgoing one',
    (t) async {
      api.failingPosts.add('chat/read');
      await t.pumpWidget(_host());
      await t.pumpAndSettle();
      await t.pump(const Duration(milliseconds: 600));
      expect(api.receipts, hasLength(1));
      api.failingPosts.clear();
      await t.pump(const Duration(seconds: 3));
      await t.pump(const Duration(milliseconds: 600));
      expect(api.receipts, hasLength(2));
      expect(find.byIcon(Icons.done_all_rounded), findsNothing);
      expect(find.byIcon(Icons.check_rounded), findsNothing);
      expect(find.text('إجابة المصحح one'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
  );
}
