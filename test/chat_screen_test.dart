import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtihanani/core/network/api_gateway.dart';
import 'package:imtihanani/core/storage/prefs_storage.dart';
import 'package:imtihanani/core/theme/theme_provider.dart';
import 'package:imtihanani/providers/auth_provider.dart';
import 'package:imtihanani/providers/chat_provider.dart';
import 'package:imtihanani/providers/upload_queue_provider.dart';
import 'package:imtihanani/repositories/auth_repository.dart';
import 'package:imtihanani/repositories/base_repository.dart';
import 'package:imtihanani/screens/chat/chat_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeApiGateway implements ApiGateway {
  final List<String> calls = [];
  final Map<String, Map<String, dynamic>> getResponses = {};
  final Map<String, Map<String, dynamic>> postResponses = {};
  final Set<String> failingGets = {};

  Map<String, dynamic> _find(String path) {
    for (final entry in getResponses.entries) {
      if (path.startsWith(entry.key)) return entry.value;
    }
    return <String, dynamic>{};
  }

  @override
  Future<Map<String, dynamic>> get(String path) async {
    calls.add('GET $path');
    if (failingGets.any(path.startsWith)) throw Exception('شبكة اختبارية');
    return _find(path);
  }

  @override
  Future<Map<String, dynamic>> post(String path,
      [Map<String, dynamic>? body]) async {
    calls.add('POST $path');
    return postResponses[path] ?? <String, dynamic>{};
  }

  @override
  Future<Uint8List> getBytes(String path) async {
    calls.add('GET_BYTES $path');
    return Uint8List(0);
  }

  @override
  Future<Map<String, dynamic>> postBytes(String path, Uint8List bytes,
      {String contentType = 'image/jpeg'}) async {
    calls.add('POST_BYTES $path');
    return <String, dynamic>{};
  }
}

Future<AuthProvider> _authFor(_FakeApiGateway fake) async {
  BaseRepository.testGatewayOverride = fake;
  await PrefsStorage.init();
  fake.postResponses['login'] = {
    'user': {
      'code': 'T1',
      'id': 'T1',
      'name': 'مستخدم اختباري',
      'role': 'admin'
    }
  };
  final auth = AuthProvider(repository: AuthRepository(fake));
  await auth.login('T1', 'password', ThemeProvider());
  return auth;
}

Widget _host({required Widget child, required AuthProvider auth}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
      ChangeNotifierProvider<AuthProvider>.value(value: auth),
      ChangeNotifierProvider<ChatProvider>(create: (_) => ChatProvider()),
      ChangeNotifierProvider<UploadQueueProvider>(
        create: (_) => UploadQueueProvider(),
      ),
    ],
    child: MaterialApp(
      locale: const Locale('ar'),
      home: Scaffold(
        body: Directionality(textDirection: TextDirection.rtl, child: child),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    BaseRepository.testGatewayOverride = null;
  });

  tearDown(() => BaseRepository.testGatewayOverride = null);

  testWidgets('Chat loads a room and opens the room selector', (tester) async {
    final fake = _FakeApiGateway()
      ..getResponses['rooms'] = {
        'rooms': [
          {'id': 'general', 'name': 'غرفة تجريبية', 'w': true}
        ]
      }
      ..getResponses['chat?room=general'] = {'msgs': [], 'v': 'v1'};
    print('CHAT_STEP_1_BEFORE_AUTH');
    final auth = await _authFor(fake);
    print('CHAT_STEP_2_AFTER_AUTH');

    await tester.pumpWidget(_host(child: const ChatScreen(), auth: auth));
    print('CHAT_STEP_3_AFTER_PUMP_WIDGET');
    await tester.pump(const Duration(milliseconds: 100));
    print('CHAT_STEP_4_AFTER_PUMP_100');
    expect(find.text('غرفة تجريبية'), findsOneWidget);

    await tester.tap(find.text('غرفة تجريبية'));
    await tester.pump();
    expect(find.text('📢 التبليغات'), findsWidgets);
    expect(fake.calls, contains('GET rooms'));

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Chat displays the API error when loading rooms fails',
      (tester) async {
    final fake = _FakeApiGateway()..failingGets.add('rooms');
    print('CHAT_STEP_1_BEFORE_AUTH');
    final auth = await _authFor(fake);
    print('CHAT_STEP_2_AFTER_AUTH');

    await tester.pumpWidget(_host(child: const ChatScreen(), auth: auth));
    print('CHAT_STEP_3_AFTER_PUMP_WIDGET');
    await tester.pump(const Duration(milliseconds: 100));
    expect(fake.calls, contains('GET rooms'));
    expect(find.textContaining('شبكة اختبارية'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
