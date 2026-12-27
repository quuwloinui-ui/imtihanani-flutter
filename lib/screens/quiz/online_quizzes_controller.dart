import 'package:flutter/foundation.dart';

import 'dart:convert';

import '../../core/data/local_bank_exporter.dart';
import '../../core/storage/prefs_storage.dart';
import '../../core/utils/app_log.dart';
import '../../models/quiz_model.dart';
import '../../repositories/quiz_repository.dart';

class OnlineQuizzesController extends ChangeNotifier {
  OnlineQuizzesController() {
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

  static const String _deletedQuizIdsKey = 'deleted_online_quiz_ids_v1';

  Set<String> _deletedQuizIds() {
    final raw = PrefsStorage.getString(_deletedQuizIdsKey);
    if (raw.isEmpty) return {};
    try {
      final list = jsonDecode(raw);
      if (list is List) return list.map((e) => e.toString()).toSet();
    } catch (e, st) {
      AppLog.error('online_quizzes_controller', e, st);
    }
    return {};
  }

  Future<void> deleteQuiz(String quizId) async {
    try {
      await QuizRepository.instance.deleteQuiz(quizId);
    } catch (error, stack) {
      AppLog.error('online_quizzes_controller', error, stack);
    }
    final deleted = _deletedQuizIds()..add(quizId);
    await PrefsStorage.setString(
      _deletedQuizIdsKey,
      jsonEncode(deleted.toList()),
    );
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

  Future<void> load() async {
    if (_quizzes.isEmpty) {
      loading = true;
      _notify();
    }
    try {
      final results = await Future.wait([
        QuizRepository.instance.quizzes(),
        QuizRepository.instance.challenges().catchError(
          (_) => <String, dynamic>{},
        ),
        QuizRepository.instance.friends().catchError(
          (_) => <String, dynamic>{},
        ),
        QuizRepository.instance.friendRequests().catchError(
          (_) => <String, dynamic>{},
        ),
      ]);
      if (_disposed) return;
      final quizzes =
          ((results[0]['quizzes'] as List?) ?? [])
              .whereType<Map>()
              .map(
                (e) => OnlineQuizModel.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList()
            ..sort((a, b) => b.start.compareTo(a.start));
      final challenges = ((results[1]['challenges'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => ChallengeModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      final friends = ((results[2]['friends'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final incomingFr = ((results[3]['incoming'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final outgoingFr = ((results[3]['outgoing'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final localQuizzes = LocalBankExporter.localOnlineQuizzes();
      final existingIds = quizzes.map((q) => q.id).toSet();
      final deleted = _deletedQuizIds();
      final mergedQuizzes = [
        ...quizzes,
        ...localQuizzes.where((q) => !existingIds.contains(q.id)),
      ].where((q) => !deleted.contains(q.id)).toList();
      if (_createdIn != _session || _disposed) return;
      _cachedQuizzes = mergedQuizzes;
      _cachedChallenges = challenges;
      _quizzes = mergedQuizzes;
      _challenges = challenges;
      _friends = friends;
      _incomingFriendRequests = incomingFr;
      _outgoingFriendRequests = outgoingFr;
      loading = false;
      _notify();
    } catch (error, stack) {
      AppLog.error('online_quizzes_controller', error, stack);
      if (_quizzes.isEmpty) {
        final deleted = _deletedQuizIds();
        _quizzes = LocalBankExporter.localOnlineQuizzes()
            .where((q) => !deleted.contains(q.id))
            .toList();
        if (_createdIn == _session) _cachedQuizzes = _quizzes;
      }
      loading = false;
      _notify();
    }
  }

  Future<void> loadMonthlyLeaderboard() async {
    loadingMonthlyLeaderboard = true;
    _notify();
    try {
      monthlyLeaderboardError = null;
      _monthlyLeaderboard = await QuizRepository.instance.monthlyLeaderboard();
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
    return QuizRepository.instance.randomChallenge(body);
  }

  void selectFriendsSubTab(int index) {
    friendsSubTab = index;
    _notify();
  }

  Future<Map<String, dynamic>> sendFriendRequest(String code) async {
    final res = await QuizRepository.instance.requestFriend(code);
    await load();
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
      await QuizRepository.instance.respondFriendRequest(fromCode, accept);
      await load();
    } catch (e) {
      _incomingFriendRequests = prevReqs;
      _notify();
      rethrow;
    }
  }

  Future<void> addFriend(String code) async {
    final response = await QuizRepository.instance.addFriend(code);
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
    return QuizRepository.instance.createChallenge(body);
  }

  Future<void> respondChallenge(String id, bool accept) async {
    final prev = List<ChallengeModel>.from(_challenges);
    if (!accept) {
      _challenges = _challenges.where((c) => c.id != id).toList();
      _notify();
    }
    try {
      await QuizRepository.instance.respondChallenge(id, accept);
    } catch (e) {
      _challenges = prev;
      _notify();
      rethrow;
    }
  }

  Future<List<QuizLeaderboardEntry>> leaderboard(String quizId) async {
    final response = await QuizRepository.instance.leaderboard(quizId);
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
