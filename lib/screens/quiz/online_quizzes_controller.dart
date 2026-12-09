import 'package:flutter/foundation.dart';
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
  static List<ChallengeModel> _cachedChallenges = [];

  List<OnlineQuizModel> _quizzes = [];
  List<ChallengeModel> _challenges = [];
  List<Map<String, dynamic>> _friends = [];
  List<Map<String, dynamic>> _friendRequests = [];
  List<Map<String, dynamic>> _sentFriendRequests = [];
  Map<String, dynamic>? _monthlyLeaderboard;
  bool loading = false;
  bool loadingMonthlyLeaderboard = false;
  String? monthlyLeaderboardError;
  int tabIndex = 0;
  bool _disposed = false;

  List<OnlineQuizModel> get quizzes => _quizzes;
  List<ChallengeModel> get challenges => _challenges;
  List<Map<String, dynamic>> get friends => _friends;
  List<Map<String, dynamic>> get friendRequests => _friendRequests;
  List<Map<String, dynamic>> get sentFriendRequests => _sentFriendRequests;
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
        QuizRepository.instance
            .challenges()
            .catchError((_) => <String, dynamic>{}),
        QuizRepository.instance
            .friends()
            .catchError((_) => <String, dynamic>{}),
      ]);
      if (_disposed) return;
      final quizzes = ((results[0]['quizzes'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => OnlineQuizModel.fromJson(Map<String, dynamic>.from(e)))
          .toList()
        ..sort((a, b) => b.start.compareTo(a.start));
      final challenges = ((results[1]['challenges'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => ChallengeModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      final fMap = results[2];
      final friends = ((fMap['friends'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final requests = ((fMap['requests'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final sent = ((fMap['sent'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      _cachedQuizzes = quizzes;
      _cachedChallenges = challenges;
      _quizzes = quizzes;
      _challenges = challenges;
      _friends = friends;
      _friendRequests = requests;
      _sentFriendRequests = sent;
      loading = false;
      _notify();
    } catch (error, stack) {
      AppLog.error('online_quizzes_controller', error, stack);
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

  void selectTab(int index) {
    tabIndex = index;
    _notify();
    if (index == 3 && _monthlyLeaderboard == null) loadMonthlyLeaderboard();
  }

  Future<Map<String, dynamic>> randomChallenge(String quizId, String prov) {
    return QuizRepository.instance
        .randomChallenge({'quizId': quizId, 'prov': prov});
  }

  Future<Map<String, dynamic>> addFriend(String code) async {
    final response = await QuizRepository.instance.addFriend(code);
    await load();
    return response;
  }

  Future<void> respondFriend(String fromCode, bool accept) async {
    await QuizRepository.instance.respondFriend(fromCode, accept);
    await load();
  }

  Future<Map<String, dynamic>> createChallenge(String toCode, String quizId) {
    return QuizRepository.instance
        .createChallenge({'toCode': toCode, 'quizId': quizId});
  }

  Future<void> respondChallenge(String id, bool accept) {
    return QuizRepository.instance.respondChallenge(id, accept);
  }

  Future<OnlineQuizModel?> fetchQuizById(String quizId) async {
    final cached = _quizzes.where((q) => q.id == quizId).toList();
    if (cached.isNotEmpty) return cached.first;
    final res = await QuizRepository.instance.getQuiz(quizId);
    if (res['quiz'] is Map) {
      return OnlineQuizModel.fromJson(Map<String, dynamic>.from(res['quiz']));
    }
    return null;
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
