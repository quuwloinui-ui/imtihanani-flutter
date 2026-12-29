import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:imtihanani/screens/vault/vault_round.dart';
import 'package:imtihanani/screens/vault/vault_screen.dart';
import 'package:imtihanani/screens/vault/vault_art.dart';
import 'package:imtihanani/core/theme/app_theme.dart';

void main() {
  final day = DateTime.utc(2026, 12, 27);
  String correct(VaultRound r) =>
      r.current.options.indexOf(r.current.riddle.answer).toString();
  void finish(VaultRound r) {
    while (!r.summary) {
      expect(r.play(r.revealed ? 'n' : correct(r)), isTrue);
    }
  }

  test('Baghdad changes date at 21:00 UTC including New Year', () {
    expect(
      baghdadDay(DateTime.utc(2026, 12, 31, 20, 59, 59)),
      DateTime.utc(2026, 12, 31),
    );
    expect(baghdadDay(DateTime.utc(2026, 12, 31, 21)), DateTime.utc(2027));
  });
  test('Every rolling 40-day cycle has 120 distinct puzzles; choices agree on replay', () {
    final seen = <String, int>{};
    for (int n = 0; n < 400; n++) {
      final d = day.add(Duration(days: n));
      final locks = locksFor(d);
      expect(locks.length, 3);
      expect(locks.map((e) => e.subject).toSet(), hasLength(3));
      expect(
        locksFor(d).map((e) => e.options),
        equals(locks.map((e) => e.options)),
      );
      for (final lock in locks) {
        final q = lock.riddle;
        expect(q.clues.toSet(), hasLength(3));
        expect(lock.options.toSet(), hasLength(4));
        expect(lock.options, contains(q.answer));
        if (seen.containsKey(q.answer)) expect(n - seen[q.answer]!, 40);
        seen[q.answer] = n;
      }
    }
    expect(seen, hasLength(120));
  });
  test('Hints and distinct wrong answers cost one key; double-taps cannot score twice', () {
    final r = VaultRound(day);
    final right = correct(r);
    final wrong = right == '0' ? '1' : '0';
    expect(r.play('h'), isTrue);
    expect(r.play(wrong), isTrue);
    expect(r.play(wrong), isFalse);
    expect(r.play('h'), isFalse);
    expect(r.play(right), isTrue);
    expect(r.play(right), isFalse);
    expect(r.total, 1);
    expect(r.play('n'), isTrue);
    expect(r.play('n'), isFalse);
    expect(r.keys, 3);
    expect(r.wrong, isEmpty);
    finish(r);
    expect(r.total, 7);
    expect(r.play('n'), isFalse);
    expect(VaultRound(day, r.history).scores, [1, 3, 3]);
  });
  test('Even a fully failed round ends, restores and yields zero', () {
    final r = VaultRound(day);
    for (int j = 0; j < 3; j++) {
      final right = correct(r);
      for (final a in ['0', '1', '2', '3']) {
        if (a != right) expect(r.play(a), isTrue);
      }
      expect(r.play(right), isFalse);
      expect(r.play('n'), isTrue);
    }
    expect(r.summary, isTrue);
    expect(r.total, 0);
    expect(VaultRound(day, r.history).summary, isTrue);
    expect(VaultRound(day, '9999').history, isEmpty);
  });
  test(
    'No solution or personal information in a link; day and target only',
    () {
      final r = VaultRound(day);
      finish(r);
      final url = Uri.parse(r.shareText.split('\n').last);
      expect(url.queryParameters, {'vault': 'v1-20261227-9'});
      for (final lock in r.locks) {
        expect(r.shareText, isNot(contains(lock.riddle.answer)));
      }
      final invite = VaultInvite.parse(url, day.add(const Duration(days: 6)))!;
      expect(invite.day, day);
      expect(invite.score, 9);
      expect(VaultRound(invite.day).total, 0);
      final later = day.add(const Duration(days: 7));
      expect(VaultInvite.parse(url, later)!.day, later);
      expect(VaultInvite.parse(url, later)!.score, isNull);
      for (final value in [
        'v1-20260230-9',
        'v1-20261226-99',
        'arbitrary',
        '',
      ]) {
        expect(VaultInvite.parse(Uri.parse('/?vault=$value'), day), isNull);
      }
    },
  );
  test(
    'Local progress is isolated by profile and date, even when weekday repeats',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = VaultStore(prefs, 'student.a');
      final r = VaultRound(day)..play('h');
      await store.save(r);
      expect(store.read(day).keys, 2);
      expect(VaultStore(prefs, 'visitor').read(day).keys, 3);
      expect(VaultStore(prefs, 'student.b').read(day).keys, 3);
      finish(r);
      await store.save(r);
      expect(store.week(day), 1);
      final next = day.add(const Duration(days: 7));
      expect(store.read(next).history, isEmpty);
      expect(store.week(next), 0);
    },
  );
  for (final brightness in Brightness.values) {
    testWidgets(
      'Visitor completes a challenge offline on a small screen in ${brightness.name}',
      (t) async {
        SharedPreferences.setMockInitialValues({});
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(320, 700);
        addTearDown(t.view.reset);
        bool exited = false;
        await t.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildTheme(brightness, null),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: VaultScreen(
                day: day,
                profile: 'visitor',
                invite: VaultInvite(day, 8),
                onExit: () => exited = true,
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        Future<void> tap(String label) async {
          final x = find.text(label);
          await t.scrollUntilVisible(x, 150);
          await t.pumpAndSettle();
          await t.tap(x);
          await t.pumpAndSettle();
        }

        final locks = locksFor(day);
        for (var i = 0; i < 3; i++) {
          expect(find.text(locks[i].riddle.clues.last), findsNothing);
          await tap(locks[i].riddle.answer);
          expect(find.text(locks[i].riddle.clues.last), findsOneWidget);
          await tap(i == 2 ? 'اعرض نتيجتي' : 'القفل التالي');
        }
        expect(find.textContaining('تفوّقت على صديقك'), findsOneWidget);
        expect(find.byType(VaultPoster), findsOneWidget);
        await tap('دخول منصة امتحاناتي');
        expect(exited, isTrue);
      },
    );
  }
}
