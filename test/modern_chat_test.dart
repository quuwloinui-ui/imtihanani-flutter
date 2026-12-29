import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:imtihanani/core/storage/prefs_storage.dart';
import 'package:imtihanani/core/theme/app_theme.dart';
import 'package:imtihanani/core/theme/theme_provider.dart';
import 'package:imtihanani/models/user_model.dart';
import 'package:imtihanani/providers/auth_provider.dart';
import 'package:imtihanani/providers/chat_provider.dart';
import 'package:imtihanani/repositories/base_repository.dart';
import 'package:imtihanani/screens/chat/chat_screen.dart';
import 'package:imtihanani/screens/chat/chat_screen_controller.dart';
import 'package:imtihanani/screens/chat/widgets/chat_widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'phase1_screens_safety_test.dart' show FakeApiGateway;

class _Api extends FakeApiGateway {
  final sent = <Map<String, dynamic>?>[];
  Completer<void>? waitForRoom;
  @override
  Future<Map<String, dynamic>> post(
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    sent.add(body);
    await postGate?.future;
    return super.post(path, body);
  }

  @override
  Future<Map<String, dynamic>> get(String path) async {
    if (path.startsWith('chat?room=d_s1')) {
      await waitForRoom?.future;
    }
    return super.get(path);
  }
}

class _Student extends AuthProvider {
  String code = 's1';
  void switchUser() {
    code = 's2';
    notifyListeners();
  }

  @override
  UserModel get user =>
      UserModel.fromJson({'code': code, 'name': 'طالب', 'role': 'student'});
}

Widget _host(Brightness brightness) => MultiProvider(
  providers: [
    ChangeNotifierProvider(create: (_) => ThemeProvider()),
    ChangeNotifierProvider<AuthProvider>(create: (_) => _Student()),
    ChangeNotifierProvider(create: (_) => ChatProvider()),
  ],
  child: MaterialApp(
    theme: AppTheme.buildTheme(brightness, null),
    home: const Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(body: ChatScreen()),
    ),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Api api;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PrefsStorage.init();
    api = _Api()
      ..getResponses['rooms'] = {
        'rooms': [
          {'id': 'd_s1', 'name': 'المصحح', 'w': true, 'k': 'd'},
          {'id': 'g_a', 'name': 'مجموعة الفيزياء', 'w': true, 'k': 'g'},
        ],
      }
      ..getResponses['chat?room=d_s1'] = {
        'msgs': [
          {
            'id': 'm1',
            'c': 'grader',
            'n': 'علي',
            'r': 'grader',
            't': 'إجَابة الطالب',
            'ed': 0,
            'at': 1000,
          },
        ],
        'w': true,
      }
      ..getResponses['chat?room=g_a'] = {'msgs': [], 'w': true};
    BaseRepository.testGatewayOverride = api;
  });
  tearDown(() => BaseRepository.testGatewayOverride = null);
  for (final brightness in Brightness.values) {
    testWidgets(
      'Arabic search, photo filter and draft in ${brightness.name} mode',
      (t) async {
        await t.binding.setSurfaceSize(const Size(320, 640));
        addTearDown(() => t.binding.setSurfaceSize(null));
        await t.pumpWidget(_host(brightness));
        await t.pumpAndSettle();
        await t.enterText(find.byType(TextField), 'مسودة');
        await t.tap(find.byTooltip('بحث في الرسائل'));
        await t.pumpAndSettle();
        await t.enterText(find.byType(TextField), 'اجابة');
        await t.pumpAndSettle();
        expect(find.text('إجَابة الطالب'), findsOneWidget);
        await t.tap(find.byTooltip('الصور فقط'));
        await t.pumpAndSettle();
        expect(find.text('لا توجد نتائج'), findsOneWidget);
        await t.tap(find.byTooltip('إغلاق البحث'));
        await t.pumpAndSettle();
        expect(find.text('مسودة'), findsOneWidget);
        await t.tap(find.text('تبديل المحادثة'));
        await t.pumpAndSettle();
        await t.tap(find.text('مجموعة الفيزياء'));
        await t.pumpAndSettle();
        expect(find.byType(TextField), findsNothing);
        expect(find.text('مسودة'), findsNothing);
        await t.tap(find.text('تبديل المحادثة'));
        await t.pumpAndSettle();
        await t.tap(find.text('المصحح'));
        await t.pumpAndSettle();
        expect(find.text('مسودة'), findsOneWidget);
        expect(api.sent, isEmpty);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets('Original emoji reactions toggle without sending a message', (
    t,
  ) async {
    await t.pumpWidget(_host(Brightness.dark));
    await t.pumpAndSettle();
    final message = find.text('إجَابة الطالب');
    await t.tap(message);
    await t.pumpAndSettle();
    for (final icon in ['👍', '❤️', '😂', '😡', '😮', '😢']) {
      expect(find.text(icon), findsOneWidget);
    }
    final row =
        (api.getResponses['chat?room=d_s1']!['msgs'] as List).single as Map;
    row['my'] = 'hr';
    row['rx'] = {'hr': 1};
    await t.tap(find.text('❤️'));
    await t.pumpAndSettle();
    expect(api.sent.single, {'id': 'm1', 'k': 'hr'});
    expect(find.text('❤️ 1'), findsOneWidget);
    await t.tap(message);
    await t.pumpAndSettle();
    await t.tap(find.text('❤️'));
    await t.pumpAndSettle();
    expect(api.sent.last, {'id': 'm1', 'k': ''});
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('Reply is editable and the composer has no quick phrases', (
    t,
  ) async {
    await t.pumpWidget(_host(Brightness.dark));
    await t.pumpAndSettle();
    await t.tap(find.text('إجَابة الطالب'));
    await t.pumpAndSettle();
    await t.tap(find.text('رد على الرسالة'));
    await t.pumpAndSettle();
    expect(find.byTooltip('إلغاء الرد'), findsOneWidget);
    expect(find.byTooltip('عبارات جاهزة'), findsNothing);
    expect(api.sent, isEmpty);
    await t.enterText(find.byType(TextField), 'بخصوص السؤال الأول');
    await t.pump();
    await t.tap(find.byTooltip('إرسال'));
    await t.pumpAndSettle();
    expect(api.sent.single, {
      'room': 'd_s1',
      'replyTo': 'm1',
      't': 'بخصوص السؤال الأول',
    });
    expect(find.byTooltip('إلغاء الرد'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets(
    'Late responses and extra student write permissions are ignored',
    (t) async {
      final badges = ChatProvider();
      final controller = ChatScreenController(
        userCode: 's1',
        role: 'student',
        chatProvider: badges,
        onError: fail,
        onScrollToBottom: () {},
      );
      addTearDown(badges.dispose);
      addTearDown(controller.dispose);
      await controller.loadRooms();
      expect(controller.messages.single.wasEdited, isFalse);
      api.waitForRoom = Completer<void>();
      final stale = controller.loadMessages();
      await controller.selectRoom(controller.rooms.last);
      api.waitForRoom!.complete();
      expect(await stale, isFalse);
      expect(controller.messages, isEmpty);
      expect(controller.canWrite, isFalse);
      expect(await controller.sendText('blocked'), isFalse);
      expect(api.sent, isEmpty);
    },
  );
  testWidgets(
    'Only one pending send, missing references blocked and failed edits kept',
    (t) async {
      final errors = <String>[];
      final badges = ChatProvider();
      final controller = ChatScreenController(
        userCode: 's1',
        role: 'student',
        chatProvider: badges,
        onError: errors.add,
        onScrollToBottom: () {},
      );
      addTearDown(badges.dispose);
      addTearDown(controller.dispose);
      await controller.loadRooms();
      expect(await controller.sendText('hello', replyTo: 'missing'), isFalse);
      expect(api.sent, isEmpty);
      api.postGate = Completer<void>();
      final send = controller.sendText('hello', replyTo: 'm1');
      expect(await controller.sendText('hello'), isFalse);
      await controller.selectRoom(controller.rooms.last);
      expect(controller.roomId, 'd_s1');
      api.postGate!.complete();
      expect(await send, isTrue);
      expect(api.sent, hasLength(1));
      api.failingPosts.add('chat/edit');
      controller.editMessage(controller.messages.single, (_) {});
      expect(controller.editingId, isEmpty);
      api.getResponses['chat?room=d_s1'] = {
        'msgs': [
          {'id': 'm1', 'c': 's1', 't': 'mine'},
        ],
      };
      await controller.refreshMessages();
      controller.editMessage(controller.messages.single, (_) {});
      expect(await controller.sendText('edited'), isFalse);
      expect(controller.editingId, 'm1');
      expect(errors, hasLength(2));
    },
  );
  testWidgets('Photo preview can be cancelled without sending', (t) async {
    final field = TextEditingController();
    final focus = FocusNode();
    addTearDown(field.dispose);
    addTearDown(focus.dispose);
    var removed = false;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChatComposer(
            controller: field,
            focus: focus,
            isNews: false,
            writable: true,
            busy: false,
            editing: false,
            hasReply: false,
            reply: null,
            color: Colors.grey,
            onCancelReply: () {},
            onCancelEdit: () {},
            onSendImage: () {},
            onSend: () => fail('Unexpected send'),
            onRemovePhoto: () => removed = true,
            preview: base64Decode(
              'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
            ),
          ),
        ),
      ),
    );
    await t.tap(find.byTooltip('إلغاء الصورة'));
    expect(removed, isTrue);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets(
    'Unread badge survives a failed load, then clears only for the loaded room',
    (t) async {
      final badges = ChatProvider();
      final controller = ChatScreenController(
        userCode: 'grader1',
        role: 'grader',
        chatProvider: badges,
        onError: fail,
        onScrollToBottom: () {},
      );
      addTearDown(badges.dispose);
      addTearDown(controller.dispose);
      api.getResponses['chat/unread'] = {
        'u': {
          'd_s1': {'n': 3, 'at': 1000},
          'd_s2': {'n': 4, 'at': 980},
        },
      };
      await badges.refreshBadges('grader');
      expect(badges.totalUnread, 7);
      api.failingGets.add('chat?room=d_s1');
      await controller.loadRooms();
      expect(controller.messageLoadFailed, isTrue);
      expect(badges.totalUnread, 7);
      api.failingGets.clear();
      await controller.refreshMessages();
      await t.pump();
      expect(controller.messageLoadFailed, isFalse);
      expect(badges.unreadSnapshot()['d_s1'], isNull);
      expect(badges.totalUnread, 4);
    },
  );

  testWidgets('RTL swipe quotes the message without dismissing or sending it', (
    t,
  ) async {
    await t.pumpWidget(_host(Brightness.light));
    await t.pumpAndSettle();
    await t.drag(find.text('إجَابة الطالب'), const Offset(-160, 0));
    await t.pumpAndSettle();
    expect(find.byTooltip('إلغاء الرد'), findsOneWidget);
    await t.tap(find.byTooltip('إلغاء الرد'));
    await t.pumpAndSettle();
    expect(find.text('إجَابة الطالب'), findsOneWidget);
    expect(api.sent, isEmpty);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Switching accounts drops private drafts and old messages', (
    t,
  ) async {
    final auth = _Student();
    addTearDown(auth.dispose);
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider(create: (_) => ChatProvider()),
        ],
        child: const MaterialApp(home: Scaffold(body: ChatScreen())),
      ),
    );
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'سؤال خاص');
    api.getResponses['rooms'] = {
      'rooms': [
        {'id': 'd_s2', 'name': 'المصحح', 'w': true},
      ],
    };
    api.getResponses['chat?room=d_s2'] = {'msgs': [], 'w': true};
    auth.switchUser();
    await t.pumpAndSettle();
    expect(find.text('سؤال خاص'), findsNothing);
    expect(find.text('إجَابة الطالب'), findsNothing);
    expect(api.calls, contains('GET chat?room=d_s2'));
    await t.pumpWidget(const SizedBox());
  });
  testWidgets(
    'Jump to latest sits above the message viewport and returns to the last message at 320 px',
    (t) async {
      await t.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => t.binding.setSurfaceSize(null));
      api.getResponses['chat?room=d_s1'] = {
        'msgs': [
          for (int i = 1; i <= 30; i++)
            {
              'id': 'm$i',
              'c': 'grader',
              'n': 'علي',
              't': 'رسالة رقم $i',
              'at': 1000 * i,
            },
        ],
      };
      await t.pumpWidget(_host(Brightness.light));
      await t.pumpAndSettle();
      final list = find.byType(ListView);
      final jump = find.byTooltip('الأحدث');
      expect(jump, findsNothing);
      await t.drag(list, const Offset(0, 365));
      await t.pumpAndSettle();
      expect(jump, findsOneWidget);
      expect(
        t.getBottomLeft(jump).dy,
        lessThanOrEqualTo(t.getTopLeft(list).dy),
      );
      await t.tap(jump);
      await t.pumpAndSettle();
      expect(jump, findsNothing);
      expect(find.text('رسالة رقم 30').hitTestable(), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
  );
}
