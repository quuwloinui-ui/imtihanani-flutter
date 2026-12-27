import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtihanani/core/theme/app_theme.dart';
import 'package:imtihanani/core/utils/formatters.dart';
import 'package:imtihanani/models/chat_model.dart';
import 'package:imtihanani/models/exam_model.dart';
import 'package:imtihanani/models/quiz_model.dart';
import 'package:imtihanani/models/stats_model.dart';
import 'package:imtihanani/models/submission_model.dart';
import 'package:imtihanani/models/user_model.dart';

void main() {
  group('model parsing', () {
    test('exam model parses questions, status, score and copy', () {
      final exam = ExamModel.fromJson({
        'id': 'e1',
        'title': 'Test',
        'start': 1000,
        'mins': 10,
        'pub': true,
        'qs': [
          {'n': 'Q1', 'max': 5},
          {'n': 'Q2', 'max': 7.5},
        ],
        'qimgs': [1, 'two'],
        'aimgs': ['a'],
        'gids': [3],
      });
      expect(exam.maxScore, 12.5);
      expect(exam.statusAt(999), ExamStatus.up);
      expect(exam.statusAt(1000), ExamStatus.open);
      expect(exam.statusAt(601001), ExamStatus.end);
      expect(exam.copyWith(ended: true).ended, isTrue);
      expect(exam.qs.first.toJson(), {'n': 'Q1', 'max': 5.0});
    });

    test('submission model parses annotations and defaults', () {
      final submission = SubmissionModel.fromJson({
        'exam': 'e1',
        'n': 2,
        'done': true,
        'graded': true,
        'total': 8,
        'scores': [4, null],
        'comment': 'ok',
        'pages': [
          {'i': 1, 'v': 2}
        ],
        'ann': [
          '[{"c":"#112233","w":2,"p":[1,2,3,4]}]',
          'not-json',
        ],
      });
      expect(submission.exam, 'e1');
      expect(submission.pages.single.v, 2);
      expect(submission.annotations, hasLength(2));
      expect(submission.annotations.first.single.toJson(), {
        'c': '#112233',
        'w': 2.0,
        'p': [1, 2, 3, 4],
      });
      expect(DrawStroke.fromJson({}).points, isEmpty);
      expect(ObjectionModel.fromJson({'q': 3}).q, 3);
      expect(
          StudentSubRow.fromJson({'code': 's', 'name': 'N'}).graded, isFalse);
    });

    test('user model parsing and copy preserve identity fields', () {
      final user = UserModel.fromJson({
        'id': 'u1',
        'name': 'طالب',
        'role': 'student',
        'gids': [1, 'g2'],
        'subActive': false,
        'groups': ['A'],
      });
      expect(user.code, 'u1');
      expect(user.isSubscriptionActive, isFalse);
      final changed = user.copyWith(name: 'جديد', subActive: true);
      expect(changed.name, 'جديد');
      expect(changed.id, 'u1');
      expect(changed.isSubscriptionActive, isTrue);
      expect(
          UserModel.fromJson({'role': 'teacher'}).isSubscriptionActive, isTrue);
    });

    test('stats models parse nested and optional collections', () {
      final stats = ExamStats.fromJson({
        'exam': {
          'title': 'E',
          'start': 4,
          'max': 20,
          'qs': [
            {'n': 'Q', 'max': 5}
          ],
        },
        'total': 4,
        'submitted': 3,
        'none': 1,
        'graded': 2,
        'pending': 1,
        'avg': 10,
        'hi': 20,
        'lo': 0,
        'dist': [1, 2],
        'qs': [
          {'n': 'Q', 'max': 5, 'avg': 3}
        ],
        'groups': [
          {'name': 'G', 'n': 2, 'avg': 4}
        ],
        'rows': [
          {
            'name': 'N',
            'group': 'G',
            'graded': true,
            'n': 1,
            'total': 5,
            'scores': [5]
          }
        ],
      });
      expect(stats.examQs.single.n, 'Q');
      expect(stats.rows.single.graded, isTrue);
      expect(
          RankResult.fromJson({
            'max': 10,
            'rows': [
              {'rank': 1, 'name': 'N', 'total': 9, 'me': true}
            ]
          }).rows.single.me,
          isTrue);
      final monthly = MonthlyRankResult.fromJson({
        'exams': [
          {'title': 'E', 'max': 10}
        ],
        'rows': [
          {
            'rank': 1,
            'name': 'N',
            'sc': [8, null],
            'total': 8,
            'max': 10,
            'pct': 80
          }
        ],
      });
      expect(monthly.rows.single.pct, 80);
    });

    test('quiz models parse, serialize and calculate', () {
      final question = QuizQuestionModel.fromJson({
        'text': 'Q',
        'opts': ['a', 'b'],
        'ans': 1,
        'pts': 5,
        'exp': 'why'
      });
      expect(question.toJson()['ans'], 1);
      expect(
          OnlineQuizModel.fromJson({
            'id': 'q',
            'title': 'T',
            'start': 100,
            'mins': 1,
            'qs': [question.toJson()]
          }).maxPoints,
          5);
      expect(
          QuizReviewItem.listFrom([
            {'ans': 1, 'ok': true}
          ]).single.ok,
          isTrue);
      expect(QuizReviewItem.listFrom(null), isEmpty);
      expect(
          QuizLeaderboardEntry.fromJson(
              {'rank': 1, 'name': 'N', 'score': 4, 'timeSec': 2}).score,
          4);
      expect(FriendLookupModel.fromJson({'code': 'ab', 'name': 'N'}).id, 'AB');
      final challenge = ChallengeModel.fromJson({
        'id': 'c',
        'quizId': 'q',
        'quizTitle': 'T',
        'fromCode': 'a',
        'fromName': 'A',
        'toCode': 'b',
        'toName': 'B'
      });
      expect(challenge.toName, 'B');
      final bank = BankQuestionModel.fromJson(
          {'id': 'b', 'subject': 'S', 'text': 'T', 'modelAnswer': 'M'});
      expect(bank.toQuizQuestion().modelAnswer, 'M');
    });

    test('chat models parse basic payloads', () {
      final message =
          ChatMessage.fromJson({'id': 'm', 't': 'hello', 'c': 'u', 'at': 1});
      expect(message.id, 'm');
      final room = ChatRoom.fromJson({'id': 'r', 'name': 'Room', 'w': false});
      expect(room.writable, isFalse);
      expect(UnreadRoomInfo.fromJson({'n': 2, 'at': 1}).n, 2);
    });
  });

  group('formatters and theme helpers', () {
    test('formatters handle clocks, numbers and verdicts', () {
      expect(Formatters.formatClock(-1), '00:00');
      expect(Formatters.formatClock(3661000), '1:01:01');
      expect(Formatters.formatNum(null), '—');
      expect(Formatters.formatNum(4.04), '4');
      expect(Formatters.formatNum(4.25), '4.3');
      expect(Formatters.verdict(95), contains('ممتاز'));
      expect(Formatters.verdict(85), contains('جيد جداً'));
      expect(Formatters.verdict(70), contains('جيد'));
      expect(Formatters.verdict(55), 'مقبول');
      expect(Formatters.verdict(20), contains('مراجعة'));
      expect(Formatters.formatDay(DateTime(2025, 2, 3).millisecondsSinceEpoch),
          '3');
      expect(Formatters.expiryText(null), '');
      expect(Formatters.expiryText(1), 'انتهى الكود');
      expect(Formatters.formatDateTime(0), isNotEmpty);
      expect(Formatters.formatMonthShort(0), isNotEmpty);
      expect(Formatters.formatWeekdayTime(0), isNotEmpty);
    });

    test('theme helpers handle valid colors and brightness variants', () {
      expect(AppTheme.isValidHex('#AABBCC'), isTrue);
      expect(AppTheme.isValidHex('bad'), isFalse);
      expect(AppTheme.colorToHex(const Color(0xFF123456)), '#123456');
      expect(AppTheme.hexToColor('#123456'), const Color(0xFF123456));
      expect(AppTheme.mixColor(Colors.black, Colors.white, .5),
          const Color(0xFF808080));
      expect(AppTheme.relativeLuminance(Colors.white), closeTo(1, .001));
      expect(AppTheme.colorsFor(Brightness.light, '#FFFFFF').primary,
          isNot(AppTheme.defaultPrimary));
      expect(AppTheme.colorsFor(Brightness.dark, '#000000').bg,
          const Color(0xFF0B1220));
    });
  });
}
