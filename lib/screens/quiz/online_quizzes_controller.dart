import 'package:flutter/foundation.dart';

import '../../core/utils/app_log.dart';
import '../../models/quiz_model.dart';
import '../../repositories/quiz_repository.dart';

class OnlineQuizzesController extends ChangeNotifier {
  final QuizRepository _repo;
  OnlineQuizzesController([QuizRepository? repo])
    : _repo = repo ?? QuizRepository.instance {
    _quizzes = _cachedQuizzes;
    _challenges = _cachedChallenges;
    loading = _quizzes.isEmpty;
  }

  static List<OnlineQuizModel> _cachedQuizzes = [];

  static int _session = 0;
  final int _createdIn = _session;

  static void clearStaticCaches() {
    _session++;
    _cachedQuizzes = [];
    _cachedChallenges = [];
  }

  Future<void> deleteQuiz(String quizId) async {
    await _repo.deleteQuiz(quizId);
    if (!_active) return;
    _quizRevision++;
    _quizzes = _quizzes.where((q) => q.id != quizId).toList();
    if (_createdIn == _session) _cachedQuizzes = _quizzes;
    _notify();
  }

  static List<ChallengeModel> _cachedChallenges = [];

  List<OnlineQuizModel> _quizzes = [];
  List<ChallengeModel> _challenges = [];
  List<Map<String, dynamic>> _friends = [];
  List<Map<String, dynamic>> _incomingFriendRequests = [];
  List<Map<String, dynamic>> _outgoingFriendRequests = [];
  int _friendLimit = 30;
  Iterable<Map<String, dynamic>> get visibleFriends =>
      _friends.take(_friendLimit);
  bool get hasMoreFriends => _friends.length > _friendLimit;
  void showMoreFriends() {
    if (!_active || !hasMoreFriends) return;
    _friendLimit += 30;
    _notify();
  }

  int friendsSubTab = 0; // 0: طلبات اللعب والأصدقاء, 1: طلبات الصداقة
  Map<String, dynamic>? _monthlyLeaderboard;
  bool loading = false;
  bool loadingMonthlyLeaderboard = false;
  String? monthlyLeaderboardError;
  int tabIndex = 0;
  bool _disposed = false;

  List<OnlineQuizModel> get quizzes => _quizzes;
  List<ChallengeModel> get challenges => _challenges;
  List<Map<String, dynamic>> get friends => _friends;
  List<Map<String, dynamic>> get incomingFriendRequests =>
      _incomingFriendRequests;
  List<Map<String, dynamic>> get outgoingFriendRequests =>
      _outgoingFriendRequests;
  Map<String, dynamic>? get monthlyLeaderboard => _monthlyLeaderboard;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  bool get _active => !_disposed && _createdIn == _session;
  bool loadFailed = false;
  int _quizRevision = 0;
  final _running = <String, Future<void>>{};
  final _failed = <String>{};

  // A slow social feed must never delay a tournament or disable play.
  Future<void> _fetch(
    String key,
    Future<Map<String, dynamic>> Function() request,
    void Function(Map<String, dynamic>) apply,
  ) {
    return _running.putIfAbsent(key, () async {
      try {
        final data = await Future.sync(request);
        if (!_active) return;
        apply(data);
        _failed.remove(key);
      } catch (e, st) {
        if (!_active) return;
        _failed.add(key);
        AppLog.error('quiz_$key', e, st);
      } finally {
        _running.removeWhere((k, _) => k == key);
        if (_active) {
          loadFailed = _failed.isNotEmpty;
          if (key == 'quizzes') loading = false;
          _notify();
        }
      }
    });
  }

  static List<Map<String, dynamic>> _rows(dynamic value) =>
      (value as List? ?? [])
          .whereType<Map>()
          .map(Map<String, dynamic>.from)
          .toList();

  bool _openingRound = false;
  // The network request may be shared, but navigation must also happen once.
  Future<void> openRoundOnce(Future<void> Function() action) async {
    if (!_active || _openingRound) return;
    _openingRound = true;
    try {
      await action();
    } finally {
      _openingRound = false;
    }
  }

  final _details = <String, Future<OnlineQuizModel?>>{};

  Future<OnlineQuizModel?> quizForPlay(String id) {
    if (!_active) return Future.value();
    final cached = _quizzes.where((q) => q.id == id).firstOrNull;
    if (cached != null && cached.questions.isNotEmpty) {
      return Future.value(cached);
    }
    return _details.putIfAbsent(id, () async {
      final revision = _quizRevision;
      try {
        final data = await Future.sync(() => _repo.quizDetail(id));
        if (!_active || revision != _quizRevision) return null;
        final row = _rows(data['quizzes'])
            .where((r) => r['id'] == id)
            .firstOrNull;
        return row == null ? null : OnlineQuizModel.fromJson(row);
      } catch (e, st) {
        AppLog.error('quiz.detail', e, st);
        return null;
      } finally {
        _details.removeWhere((key, _) => key == id);
      }
    });
  }

  Future<void> load() async {
    if (!_active) return;
    final revision = _quizRevision;
    if (_quizzes.isEmpty && !loading) {
      loading = true;
      _notify();
    }
    await Future.wait([
      _fetch('quizzes', _repo.quizzes, (data) {
        if (revision != _quizRevision) return;
        _cachedQuizzes = _quizzes =
            _rows(data['quizzes']).map(OnlineQuizModel.fromJson).toList()
              ..sort((a, b) => b.start.compareTo(a.start));
      }),
      _fetch('challenges', _repo.challenges, (data) {
        _cachedChallenges = _challenges = _rows(data['challenges'])
            .map(ChallengeModel.fromJson)
            .toList();
      }),
      _loadFriends(),
    ]);
  }

  Future<void> _loadFriends() async {
    await Future.wait([
      _fetch(
        'friends',
        _repo.friends,
        (data) => _friends = _rows(data['friends']),
      ),
      _fetch('requests', _repo.friendRequests, (data) {
        _incomingFriendRequests = _rows(data['incoming']);
        _outgoingFriendRequests = _rows(data['outgoing']);
      }),
    ]);
  }

  Future<void> _refreshFriends() async {
    await Future.wait([
      for (final key in ['friends', 'requests'])
        if (_running.containsKey(key)) _running[key]!,
    ]);
    if (_active) await _loadFriends();
  }

  Future<void> loadMonthlyLeaderboard() async {
    loadingMonthlyLeaderboard = true;
    _notify();
    try {
      monthlyLeaderboardError = null;
      _monthlyLeaderboard = await _repo.monthlyLeaderboard();
    } catch (error, stack) {
      monthlyLeaderboardError = error.toString();
      AppLog.error('online_quizzes_monthly', error, stack);
    } finally {
      loadingMonthlyLeaderboard = false;
      _notify();
    }
  }

  void updateRanking(Map<String, dynamic> data) {
    _monthlyLeaderboard = data;
    _notify();
  }

  void selectTab(int index) {
    if (tabIndex == index) return;
    if (index == 2) _repo.preload();
    tabIndex = index;
    _notify();
  }

  Future<Map<String, dynamic>> randomChallenge(
    String quizId,
    String prov, {
    OnlineQuizModel? customQuiz,
  }) {
    final effectiveQuizId =
        (customQuiz != null && customQuiz.questions.isNotEmpty)
        ? 'custom_${customQuiz.subject}_${customQuiz.mins}'
        : quizId;
    final body = <String, dynamic>{'quizId': effectiveQuizId, 'prov': prov};
    if (customQuiz != null && customQuiz.questions.isNotEmpty) {
      body['quizTitle'] = customQuiz.title;
      body['subject'] = customQuiz.subject;
      body['mins'] = customQuiz.mins;
      body['qs'] = customQuiz.questions.map((q) => q.toJson()).toList();
    }
    return _repo.randomChallenge(body);
  }

  void selectFriendsSubTab(int index) {
    friendsSubTab = index;
    _notify();
  }

  Future<Map<String, dynamic>> sendFriendRequest(String code) async {
    final res = await _repo.requestFriend(code);
    if (_active) await _refreshFriends();
    return res;
  }

  Future<void> respondFriendRequest(String fromCode, bool accept) async {
    final prevReqs = List<Map<String, dynamic>>.from(_incomingFriendRequests);
    _incomingFriendRequests = _incomingFriendRequests
        .where(
          (r) =>
              (r['fromCode'] ?? r['code'] ?? '').toString().toLowerCase() !=
              fromCode.toLowerCase(),
        )
        .toList();
    _notify();
    try {
      await _repo.respondFriendRequest(fromCode, accept);
      if (_active) await _refreshFriends();
    } catch (e) {
      _incomingFriendRequests = prevReqs;
      _notify();
      rethrow;
    }
  }

  Future<void> addFriend(String code) async {
    final response = await _repo.addFriend(code);
    _friends = ((response['friends'] as List?) ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    _notify();
  }

  Future<Map<String, dynamic>> createChallenge(
    String toCode,
    String quizId, {
    OnlineQuizModel? customQuiz,
  }) {
    final body = <String, dynamic>{'toCode': toCode, 'quizId': quizId};
    if (customQuiz != null && customQuiz.questions.isNotEmpty) {
      body['quizTitle'] = customQuiz.title;
      body['subject'] = customQuiz.subject;
      body['mins'] = customQuiz.mins;
      body['qs'] = customQuiz.questions.map((q) => q.toJson()).toList();
    }
    return _repo.createChallenge(body);
  }

  Future<int?> respondChallenge(String id, bool accept) async {
    final prev = List<ChallengeModel>.from(_challenges);
    if (!accept) {
      _challenges = _challenges.where((c) => c.id != id).toList();
      _notify();
    }
    try {
      final res = await _repo.respondChallenge(id, accept);
      return (res['challenge']?['roundEndsAt'] as num?)?.toInt();
    } catch (e) {
      _challenges = prev;
      _notify();
      rethrow;
    }
  }

  Future<List<QuizLeaderboardEntry>> leaderboard(String quizId) async {
    final response = await _repo.leaderboard(quizId);
    return ((response['rows'] as List?) ?? [])
        .whereType<Map>()
        .map((e) => QuizLeaderboardEntry.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
