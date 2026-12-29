import 'dart:typed_data';
import 'dart:async';

import 'package:flutter/services.dart' show MethodChannel;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtihanani/core/network/api_gateway.dart';
import 'package:imtihanani/core/storage/prefs_storage.dart';
import 'package:imtihanani/core/theme/theme_provider.dart';
import 'package:imtihanani/main.dart';
import 'package:imtihanani/providers/auth_provider.dart';
import 'package:imtihanani/providers/chat_provider.dart';
import 'package:imtihanani/providers/upload_queue_provider.dart';
import 'package:imtihanani/repositories/base_repository.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:imtihanani/providers/student_exams_provider.dart';
import 'package:imtihanani/providers/dream_radar_provider.dart';
import 'package:imtihanani/repositories/auth_repository.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Simulate identity verification only. No Google account or production API.
class _Session extends AuthRepository {
  @override
  Future<void> initSession() async {}
}

class _StudentAuth extends AuthProvider {
  _StudentAuth() : super(repository: _Session());

  @override
  Future<void> loginWithGoogle(ThemeProvider themeProvider, {String? prov}) =>
      login('STU100', 'طالب التكامل', themeProvider);
}

class _IntegrationFakeGateway implements ApiGateway {
  bool signedIn = false;

  Map<String, dynamic> get session => {
    if (signedIn)
      'user': {
        'code': 'STU100',
        'id': 'STU100',
        'name': 'طالب التكامل',
        'role': 'student',
        'profileCompleted': true,
        'subActive': true,
        'subEnd': DateTime.now().millisecondsSinceEpoch + 86400000,
        'prov': 'نينوى',
      },
  };
  @override
  Future<Map<String, dynamic>> get(String path) async {
    if (path == 'boot') return session;
    if (path == 'my') return {'subs': []};
    if (path.startsWith('exams')) {
      final now = DateTime.now().millisecondsSinceEpoch;
      return {
        'exams': [
          {
            'id': 'ex1',
            'title': 'امتحان تكامل تجريبي',
            'pub': true,
            'start': now - 60000,
            'mins': 60,
            'qs': [
              {'n': 'س1', 'max': 10},
            ],
          },
        ],
        'subs': <String, dynamic>{},
      };
    }
    if (path.startsWith('sub?exam=')) {
      return {'sub': <String, dynamic>{}};
    }
    return <String, dynamic>{};
  }

  @override
  Future<Map<String, dynamic>> post(
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    if (path == 'login' && body?['c'] == 'STU100') {
      signedIn = true;
      return session;
    }
    return <String, dynamic>{};
  }

  @override
  Future<Map<String, dynamic>> postBytes(
    String path,
    Uint8List bytes, {
    String contentType = 'image/jpeg',
  }) async {
    return <String, dynamic>{};
  }

  @override
  Future<Uint8List> getBytes(String path) async => Uint8List(0);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await initializeDateFormatting('ar');
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    await PrefsStorage.init();
    BaseRepository.testGatewayOverride = _IntegrationFakeGateway();
  });

  tearDown(() {
    BaseRepository.testGatewayOverride = null;
  });

  testWidgets('تدفق تسجيل الدخول وعرض الامتحانات', (tester) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const notify = MethodChannel('dexterous.com/flutter/local_notifications');
    const network = MethodChannel('dev.fluttercommunity.plus/connectivity');
    const events = MethodChannel(
      'dev.fluttercommunity.plus/connectivity_status',
    );
    // Hold a native permission response through the entire student journey.
    final permission = Completer<bool>();
    messenger.setMockMethodCallHandler(notify, (call) async {
      if (call.method == 'initialize') return permission.future;
      return null;
    });
    messenger.setMockMethodCallHandler(network, (_) async => ['wifi']);
    messenger.setMockMethodCallHandler(events, (_) async => null);
    addTearDown(() {
      for (final ch in [notify, network, events]) {
        messenger.setMockMethodCallHandler(ch, null);
      }
    });
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider<AuthProvider>(create: (_) => _StudentAuth()),
          ChangeNotifierProvider(create: (_) => StudentExamsProvider()),
          ChangeNotifierProvider(create: (_) => DreamRadarProvider()),
          ChangeNotifierProvider(create: (_) => ChatProvider()),
          ChangeNotifierProvider(create: (_) => UploadQueueProvider()),
        ],
        child: const ImtihananiApp(),
      ),
    );
    // The login illustration loops, so never wait for a permanently idle frame.
    Future<void> until(Finder target) async {
      for (int i = 0; i < 80 && target.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(target, findsWidgets);
      await tester.pump(const Duration(milliseconds: 450));
    }

    Future<void> tap(Finder target) async {
      await Scrollable.ensureVisible(tester.element(target), alignment: .45);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(target);
      await tester.pump();
    }

    await until(find.text('تسجيل / دخول الطلاب'));
    expect(find.text('تسجيل / دخول الطلاب'), findsOneWidget);
    await tap(find.byType(Checkbox).first);
    await tap(find.text('الدخول / التسجيل بحساب Google'));
    await until(find.text('الامتحانات'));
    await tap(find.text('الامتحانات').last);
    await until(find.textContaining('امتحان تكامل تجريبي'));
    expect(find.textContaining('امتحان تكامل تجريبي'), findsWidgets);
    await tap(find.text('الرئيسية').last);
    await tester.pump(const Duration(milliseconds: 450));
    final arena = find.text('المسابقات');
    for (int i = 0; i < 8 && arena.evaluate().isEmpty; i++) {
      await tester.drag(find.byType(ListView).first, const Offset(0, -320));
      await tester.pump(const Duration(milliseconds: 250));
    }
    await tap(arena.first);
    await until(find.text('البطولات'));
    await tap(find.text('البطولات'));
    await until(find.text('حرب القبائل'));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  });
}
