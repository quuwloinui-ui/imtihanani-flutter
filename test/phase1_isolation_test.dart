import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:imtihanani/repositories/base_repository.dart';
import 'package:imtihanani/widgets/status_tag.dart';

import 'repositories_test.dart' show FakeGateway;

class _PendingGateway extends FakeGateway {
  final pending = Completer<Uint8List>();
  @override
  Future<Uint8List> getBytes(String path) => pending.future;
}

void main() {
  tearDown(() {
    AuthImageCache.clear();
    BaseRepository.testGatewayOverride = null;
  });

  test('exam and paper image requests always recheck permissions', () async {
    final api = FakeGateway();
    BaseRepository.testGatewayOverride = api;
    for (final path in ['img?e=e1&c=s1&i=0', 'pic?id=a1', 'cpic?id=m1']) {
      await AuthImageCache.load(path);
      await AuthImageCache.load(path);
      expect(AuthImageCache.get(path), isNull);
      expect(api.calls.where((x) => x == 'GETBYTES $path'), hasLength(2));
    }
  });

  test('late image from a signed-out session is discarded', () async {
    final api = _PendingGateway();
    BaseRepository.testGatewayOverride = api;
    const path = 'img?e=e1&c=s1&i=0';
    final old = AuthImageCache.load(path);
    AuthImageCache.clear();
    api.pending.complete(Uint8List.fromList([1]));
    await expectLater(old, throwsStateError);
    expect(AuthImageCache.get(path), isNull);
  });
}
