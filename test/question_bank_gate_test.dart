import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtihanani/core/data/ministerial_questions_2027.dart';
import 'package:imtihanani/screens/question_bank_gate.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('retry reads the asset again and recovers after a failed read',
      () async {
    resetMinisterialQuestionsForTest();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var requests = 0;
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      if (++requests == 1) return null;
      return ByteData.sublistView(
          utf8.encode('[{"question":"س","answer":"ج"}]'));
    });
    addTearDown(() {
      messenger.setMockMessageHandler('flutter/assets', null);
      resetMinisterialQuestionsForTest();
    });
    expect(await ensureMinisterialQuestionsLoaded(), isEmpty);
    expect((await ensureMinisterialQuestionsLoaded()).single.answer, 'ج');
    expect(requests, 2);
  });

  testWidgets('bank load is shared, shows progress and retries a failure',
      (tester) async {
    resetMinisterialQuestionsForTest();
    final messenger = tester.binding.defaultBinaryMessenger;
    final pending = Completer<ByteData?>();
    var requests = 0;
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      final key = utf8.decode(message!.buffer
          .asUint8List(message.offsetInBytes, message.lengthInBytes));
      if (!key.endsWith('ministerial_questions_2027.json')) return null;
      requests++;
      if (requests == 1) return pending.future;
      return null;
    });
    addTearDown(() {
      messenger.setMockMessageHandler('flutter/assets', null);
      resetMinisterialQuestionsForTest();
    });
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: QuestionBankGate(Text('ready'))),
    ));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
        identical(ensureMinisterialQuestionsLoaded(),
            ensureMinisterialQuestionsLoaded()),
        isTrue);
    pending.complete(null);
    await tester.pumpAndSettle();
    expect(requests, 1);
    await tester.tap(find.text('إعادة المحاولة'));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('إعادة المحاولة'), findsOneWidget);
    expect(requests, 2);
  });
}
