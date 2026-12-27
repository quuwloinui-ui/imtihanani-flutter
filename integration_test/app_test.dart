import 'dart:typed_data';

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
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _IntegrationFakeGateway implements ApiGateway {
  @override
  Future<Map<String, dynamic>> get(String path) async {
    if (path.startsWith('me')) {
      return {'loggedIn': false};
    }
    if (path.startsWith('exams')) {
      final now = DateTime.now().millisecondsSinceEpoch;
      return {
        'exams': [
          {
            'id': 'ex1',
            'title': 'امتحان تكامل تجريبي',
            'start': now - 60000,
            'mins': 60,
            'qs': [
              {'n': 'س1', 'max': 10},
            ],
          }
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
  Future<Map<String, dynamic>> post(String path,
      [Map<String, dynamic>? body]) async {
    if (path == 'login') {
      return {
        'user': {
          'code': 'STU100',
          'id': 'STU100',
          'name': 'طالب التكامل',
          'role': 'student',
        }
      };
    }
    return <String, dynamic>{};
  }

  @override
  Future<Map<String, dynamic>> postBytes(String path, Uint8List bytes,
      {String contentType = 'image/jpeg'}) async {
    return <String, dynamic>{};
  }

  @override
  Future<Uint8List> getBytes(String path) async => Uint8List(0);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PrefsStorage.init();
    BaseRepository.testGatewayOverride = _IntegrationFakeGateway();
  });

  tearDown(() {
    BaseRepository.testGatewayOverride = null;
  });

  testWidgets('تدفق تسجيل الدخول وعرض الامتحانات', (tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => AuthProvider()),
          ChangeNotifierProvider(create: (_) => ChatProvider()),
          ChangeNotifierProvider(create: (_) => UploadQueueProvider()),
        ],
        child: const ImtihananiApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('تسجيل / دخول الطلاب'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'STU100');
    await tester.tap(find.text('دخول'));
    await tester.pumpAndSettle();

    expect(find.textContaining('امتحان تكامل تجريبي'), findsWidgets);
  });
}
