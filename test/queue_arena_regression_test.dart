import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:imtihanani/core/theme/app_theme.dart';
import 'package:imtihanani/providers/auth_provider.dart';
import 'package:imtihanani/models/quiz_model.dart';
import 'package:imtihanani/screens/quiz/quiz_play_controller.dart';
import 'package:imtihanani/screens/quiz/widgets/quiz_play_views.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:imtihanani/core/network/api_client.dart';
import 'package:imtihanani/core/storage/prefs_storage.dart';
import 'package:imtihanani/providers/upload_queue_provider.dart';
import 'package:imtihanani/repositories/base_repository.dart';
import 'package:imtihanani/repositories/quiz_repository.dart';
import 'package:imtihanani/screens/quiz/online_quizzes_controller.dart';

import 'phase1_screens_safety_test.dart' show FakeApiGateway;

class _Gateway extends FakeApiGateway {
  final friends = Completer<Map<String, dynamic>>();
  final keys = <String>[];
  int active = 0, peak = 0;
  bool timeoutOnce = false;

  @override
  Future<Map<String, dynamic>> get(String path) {
    if (path == 'friends') return friends.future;
    return super.get(path);
  }

  @override
  Future<Map<String, dynamic>> postBytes(
    String path,
    Uint8List bytes, {
    String contentType = 'image/jpeg',
  }) async {
    keys.add(Uri.parse(path).queryParameters['k']!);
    expect(bytes.length, inInclusiveRange(2000, 690000));
    expect(img.decodeJpg(bytes), isNotNull);
    active++;
    if (active > peak) peak = active;
    try {
      if (timeoutOnce) {
        timeoutOnce = false;
        throw ApiException('timeout', 408);
      }
      await Future<void>.delayed(const Duration(milliseconds: 40));
      return {'ok': true};
    } finally {
      active--;
    }
  }
}

class _PausedFile extends XFile {
  final paused = Completer<void>();
  final resume = Completer<void>();
  _PausedFile(super.path);
  @override
  Future<int> length() async {
    paused.complete();
    await resume.future;
    return super.length();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Gateway api;
  late Directory temp;
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await PrefsStorage.init();
  });
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('exam-queue-');
    messenger.setMockMethodCallHandler(channel, (_) async => temp.path);
    api = _Gateway();
    BaseRepository.testGatewayOverride = api;
    OnlineQuizzesController.clearStaticCaches();
  });
  tearDown(() async {
    if (!api.friends.isCompleted) api.friends.complete({});
    BaseRepository.testGatewayOverride = null;
    messenger.setMockMethodCallHandler(channel, null);
    await temp.delete(recursive: true);
  });

  Future<XFile> photo(int i) async {
    final dir = await Directory('${temp.path}/$i').create();
    final pixels = img.Image(width: 160, height: 160);
    for (final p in pixels) {
      p.setRgb((p.x * 11 + i * 31) % 256, (p.y * 7) % 256, (p.x * p.y) % 256);
    }
    final jpg = img.encodeJpg(pixels);
    final padded = Uint8List(128000)..setAll(0, jpg);
    return XFile(
      (await File('${dir.path}/image.jpg').writeAsBytes(padded)).path,
    );
  }

  test('Six pages checkpoint before seventh, same-name same-size photos survive restart and complete once', () async {
    final files = await Future.wait(List.generate(7, photo));
    final first = UploadQueueProvider()
      ..setOnline(false)
      ..bindAccount('seven');
    final last = _PausedFile(files.last.path);
    final adding = first.enqueueFiles('e', [...files.take(6), last, files[1]]);
    await last.paused.future.timeout(const Duration(seconds: 5));
    final rows = jsonDecode(PrefsStorage.getString('upq_v2_seven')) as List;
    expect(rows, hasLength(6));
    expect(rows.every((row) => File(row['p']).existsSync()), isTrue);
    last.resume.complete();
    expect(await adding, 1);
    final expected = first.itemsForExam('e').map((p) => p.key).toSet();
    expect(expected, hasLength(7));
    expect(api.keys, isEmpty);
    first.dispose();

    final done = Completer<void>();
    int calls = 0;
    final second = UploadQueueProvider()
      ..onBatchCompleted = () {
        calls++;
        if (!done.isCompleted) done.complete();
      }
      ..bindAccount('seven');
    addTearDown(second.dispose);
    await done.future.timeout(const Duration(seconds: 15));
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(calls, 1);
    expect(api.keys, unorderedEquals(expected));
    expect(api.peak, lessThanOrEqualTo(2));
    expect(second.isBusy, isFalse);
    expect(second.hasFailedForExam('e'), isFalse);
    expect(PrefsStorage.getString('upq_v2_seven'), isEmpty);
    expect(Directory('${temp.path}/upload_queue').listSync(), isEmpty);
  });

  test('Online boot resumes only transient failures, retry reuses page key after HTTP 408', () async {
    final file = await photo(1);
    await PrefsStorage.setString(
      'upq_v2_retry',
      jsonEncode([
        for (final retry in [true, false])
          {
            'e': 'e',
            's': 'sig$retry',
            'p': file.path,
            'k': retry ? 'abcdefghjkmn' : 'pppppppppppp',
            'st': 'er',
            'retry': retry,
          },
      ]),
    );
    api.timeoutOnce = true;
    final done = Completer<void>();
    final queue = UploadQueueProvider()
      ..onBatchCompleted = done.complete
      ..bindAccount('retry');
    addTearDown(queue.dispose);
    await done.future.timeout(const Duration(seconds: 10));
    expect(api.keys, ['abcdefghjkmn', 'abcdefghjkmn']);
    expect(queue.hasFailedForExam('e'), isTrue);
    final rows = jsonDecode(PrefsStorage.getString('upq_v2_retry')) as List;
    expect(rows.single['k'], 'pppppppppppp');
  });

  test('Changing accounts during photo import cannot enqueue or transmit an old file', () async {
    final file = _PausedFile((await photo(0)).path);
    final queue = UploadQueueProvider()..bindAccount('before');
    addTearDown(queue.dispose);
    final adding = queue.enqueueFiles('e', [file]);
    await file.paused.future;
    queue.bindAccount('after');
    file.resume.complete();
    await adding;
    expect(queue.itemsForExam('e'), isEmpty);
    expect(queue.isBusy, isFalse);
    expect(api.keys, isEmpty);
  });

  test('Open a round while the friend feed stalls, preserving counts and sharing detail requests', () async {
    api.getResponses['quizzes?detail=q'] = {
      'quizzes': [
        {
          'id': 'q',
          'qs': [
            {'t': 'السؤال', 'pts': 5},
          ],
        },
      ],
    };
    api.getResponses['quizzes'] = {
      'quizzes': [
        {'id': 'q', 'qs': [], 'questionCount': 1, 'maxPoints': 5},
      ],
    };
    final c = OnlineQuizzesController(QuizRepository(api));
    addTearDown(c.dispose);
    final loading = c.load();
    await Future<void>.delayed(Duration.zero);
    expect(c.quizzes.single.questionCount, 1);
    expect(c.quizzes.single.maxPoints, 5);
    final list = await Future.wait(List.generate(8, (_) => c.quizForPlay('q')))
        .timeout(const Duration(seconds: 2));
    expect(api.calls.where((e) => e == 'GET quizzes?detail=q'), hasLength(1));
    expect(list.every((q) => q?.questions.single.text == 'السؤال'), isTrue);
    expect(list.first!.questionCount, 1);
    expect(api.friends.isCompleted, isFalse);
    api.friends.complete({
      'friends': List.generate(123, (i) => {'code': 'u$i'}),
    });
    await loading;
    expect(c.visibleFriends, hasLength(30));
    for (int i = 0; i < 4; i++) {
      c.showMoreFriends();
    }
    expect(c.visibleFriends, hasLength(123));
    expect(c.hasMoreFriends, isFalse);
  });

  test(
    'Rapid taps open a single round, and closing it permits another',
    () async {
      final c = OnlineQuizzesController(QuizRepository(api));
      addTearDown(c.dispose);
      final close = Completer<void>();
      var opens = 0;
      Future<void> enter() async {
        opens++;
        await close.future;
      }

      final attempts = List.generate(10, (_) => c.openRoundOnce(enter));
      expect(opens, 1);
      close.complete();
      await Future.wait(attempts);
      await c.openRoundOnce(enter);
      expect(opens, 2);
    },
  );

  for (final mode in Brightness.values) {
    testWidgets(
      'Review renders local icons and safely handles skipped questions in $mode',
      (t) async {
        final auth = AuthProvider();
        addTearDown(auth.dispose);
        final c =
            QuizPlayController(
                quiz: const OnlineQuizModel(
                  id: 'q',
                  title: 'مسابقة',
                  start: 1,
                  mins: 5,
                  questions: [
                    QuizQuestionModel(
                      text: 'السؤال الأول',
                      options: ['أ', 'ب'],
                    ),
                    QuizQuestionModel(
                      text: 'السؤال الثاني',
                      options: ['أ', 'ب'],
                    ),
                  ],
                ),
                authProvider: auth,
                viewLeaderboardOnly: false,
                challengeId: null,
                onError: fail,
                onCelebrate: () {},
              )
              ..answers = [-1, 0]
              ..review = const [
                QuizReviewItem(correctIndex: 1),
                QuizReviewItem(correctIndex: 0, ok: true),
              ];
        addTearDown(c.dispose);
        t.view.physicalSize = const Size(340, 800);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        await t.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildTheme(mode, null),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: QuizResultView(
                  colors: AppTheme.colorsFor(mode, null),
                  controller: c,
                  myCode: 's',
                ),
              ),
            ),
          ),
        );
        expect(find.byIcon(Icons.emoji_events_outlined), findsOneWidget);
        expect(find.byIcon(Icons.fact_check_outlined), findsOneWidget);
        expect(find.byIcon(Icons.cancel_outlined), findsOneWidget);
        expect(find.byIcon(Icons.check_circle_outline_rounded), findsOneWidget);
        expect(find.text('الصحيحة: ب'), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );
  }
}
