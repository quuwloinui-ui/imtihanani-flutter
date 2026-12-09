import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtihanani/core/network/api_gateway.dart';
import 'package:imtihanani/repositories/base_repository.dart';
import 'package:imtihanani/repositories/chat_repository.dart';
import 'package:imtihanani/repositories/exam_repository.dart';
import 'package:imtihanani/repositories/grading_repository.dart';
import 'package:imtihanani/repositories/group_repository.dart';
import 'package:imtihanani/repositories/quiz_repository.dart';
import 'package:imtihanani/repositories/user_repository.dart';

/// شبكة وهمية: تسجّل الطلبات وترجع ردوداً جاهزة بدون أي اتصال.
class FakeGateway implements ApiGateway {
  final List<String> calls = [];
  Map<String, dynamic> reply = <String, dynamic>{};
  Map<String, dynamic>? lastBody;
  int bytesLen = 0;

  @override
  Future<Map<String, dynamic>> get(String path) async {
    calls.add('GET $path');
    return reply;
  }

  @override
  Future<Map<String, dynamic>> post(String path,
      [Map<String, dynamic>? body]) async {
    calls.add('POST $path');
    lastBody = body;
    return reply;
  }

  @override
  Future<Map<String, dynamic>> postBytes(String path, Uint8List bytes,
      {String contentType = 'image/jpeg'}) async {
    calls.add('BYTES $path');
    bytesLen = bytes.length;
    return reply;
  }

  @override
  Future<Uint8List> getBytes(String path) async {
    calls.add('GETBYTES $path');
    return Uint8List(0);
  }
}

void main() {
  late FakeGateway g;
  setUp(() => g = FakeGateway());
  tearDown(() => BaseRepository.testGatewayOverride = null);

  test('singleton repositories use the explicitly configured test gateway',
      () async {
    BaseRepository.testGatewayOverride = g;
    await ChatRepository.instance.rooms();
    expect(g.calls, ['GET rooms']);
  });

  test('ExamRepository caches exams for 20s and refetches on force', () async {
    g.reply = {'exams': [], 'now': 123};
    final repo = ExamRepository(g);
    await repo.getExams();
    await repo.getExams();
    expect(g.calls.length, 1);
    await repo.getExams(forceRefresh: true);
    expect(g.calls.last, 'GET exams?fresh=1');
  });

  test('ExamRepository write operations invalidate the cache', () async {
    g.reply = {'exams': []};
    final repo = ExamRepository(g);
    await repo.getExams();
    await repo.end('ex1');
    expect(g.calls.last, 'POST exam/end');
    await repo.getExams();
    expect(g.calls.where((c) => c.startsWith('GET exams')).length, 2);
  });

  test('UserRepository builds role query and fresh flag', () async {
    final repo = UserRepository(g);
    await repo.byRole('student', fresh: true);
    await repo.byRole('grader');
    expect(
        g.calls, ['GET users?role=student&fresh=1', 'GET users?role=grader']);
  });

  test('GradingRepository encodes query parameters', () async {
    final repo = GradingRepository(g);
    await repo.studentSubmission('a b', 'x&y');
    expect(g.calls.single, 'GET sub?exam=a%20b&code=x%26y');
  });

  test('GradingRepository sends page bytes to the right endpoint', () async {
    final repo = GradingRepository(g);
    await repo.replacePage('e1', 2, 'k9', Uint8List(5));
    expect(g.calls.single, 'BYTES replace?e=e1&i=2&k=k9');
    expect(g.bytesLen, 5);
  });

  test('GroupRepository picks class or subject endpoint', () async {
    final repo = GroupRepository(g);
    await repo.saveMeta(true, {'name': 'x'});
    await repo.deleteMeta(false, {'id': '1'});
    expect(g.calls, ['POST class', 'POST subject/del']);
  });

  test('QuizRepository and ChatRepository paths', () async {
    await QuizRepository(g).checkBankAnswer({'id': 'q', 'giveUp': true});
    await ChatRepository(g).roomMessages('r 1', '&v=2');
    expect(g.calls, ['POST bank/check', 'GET chat?room=r%201&v=2']);
  });
}
