import 'package:flutter_test/flutter_test.dart';
import 'package:imtihanani/core/utils/remote_error_reporter.dart';

void main() {
  setUp(RemoteErrorReporter.resetForTest);

  test('يرسل تقريراً واحداً ويتجاهل التكرار المتطابق', () async {
    final sent = <Map<String, dynamic>>[];
    final t0 = DateTime(2026, 1, 1);
    await RemoteErrorReporter.report('flutter', Exception('boom'), null,
        sender: (b) async => sent.add(b), now: t0);
    await RemoteErrorReporter.report('flutter', Exception('boom'), null,
        sender: (b) async => sent.add(b),
        now: t0.add(const Duration(minutes: 5)));
    expect(sent.length, 1);
    expect(sent.first['where'], 'flutter');
    expect(sent.first['error'], contains('boom'));
  });

  test('حد المعدل: لا تقرير ثانٍ خلال 30 ثانية ثم يُسمح بعدها', () async {
    final sent = <Map<String, dynamic>>[];
    final t0 = DateTime(2026, 1, 1);
    await RemoteErrorReporter.report('a', Exception('one'), null,
        sender: (b) async => sent.add(b), now: t0);
    await RemoteErrorReporter.report('a', Exception('two'), null,
        sender: (b) async => sent.add(b),
        now: t0.add(const Duration(seconds: 5)));
    expect(sent.length, 1);
    await RemoteErrorReporter.report('a', Exception('two'), null,
        sender: (b) async => sent.add(b),
        now: t0.add(const Duration(seconds: 40)));
    expect(sent.length, 2);
  });

  test('حد أقصى 10 تقارير في الجلسة', () async {
    final sent = <Map<String, dynamic>>[];
    var t = DateTime(2026, 1, 1);
    for (var i = 0; i < 20; i++) {
      t = t.add(const Duration(minutes: 1));
      await RemoteErrorReporter.report('x', Exception('e$i'), null,
          sender: (b) async => sent.add(b), now: t);
    }
    expect(sent.length, 10);
  });

  test('فشل الإرسال لا يرمي استثناءً', () async {
    await RemoteErrorReporter.report('x', Exception('e'), null,
        sender: (b) async => throw Exception('offline'),
        now: DateTime(2026, 1, 1));
  });
}
