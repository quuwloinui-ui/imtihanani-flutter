import 'base_repository.dart';

class QuizRepository extends BaseRepository {
  QuizRepository([super.gateway]);
  static final QuizRepository instance = QuizRepository();

  Future<Map<String, dynamic>> quizzes() => api.get('quizzes');
  Future<Map<String, dynamic>> getQuiz(String id) => api.get('quiz/get?id=${BaseRepository.q(id)}');
  Future<Map<String, dynamic>> challenges() => api.get('challenges');
  Future<Map<String, dynamic>> bank() => api.get('bank');
  Future<Map<String, dynamic>> qaBank({
    String? subject,
    int page = 1,
    int limit = 40,
    String? search,
  }) {
    final params = <String>['page=$page', 'limit=$limit'];
    if (subject != null && subject.isNotEmpty) {
      params.add('subject=${BaseRepository.q(subject)}');
    }
    if (search != null && search.trim().isNotEmpty) {
      params.add('q=${BaseRepository.q(search.trim())}');
    }
    return api.get('bank/qa?${params.join('&')}');
  }

  Future<Map<String, dynamic>> createQuiz(Map<String, dynamic> body) =>
      api.post('quiz', body);
  Future<Map<String, dynamic>> generateFromBooklet(Map<String, dynamic> body) =>
      api.post('quiz/generate-from-booklet', body);
  Future<Map<String, dynamic>> submitQuiz(Map<String, dynamic> body) =>
      api.post('quiz/submit', body);
  Future<Map<String, dynamic>> randomChallenge(Map<String, dynamic> body) =>
      api.post('challenge/random', body);
  Future<Map<String, dynamic>> challengeStatus(String id) =>
      api.get('challenge/status?id=${BaseRepository.q(id)}');
  Future<Map<String, dynamic>> cancelChallenge(String id) =>
      api.post('challenge/cancel', {'id': id});
  Future<Map<String, dynamic>> respondChallenge(
          String challengeId, bool accept) =>
      api.post(
          'challenge/respond', {'challengeId': challengeId, 'accept': accept});
  Future<Map<String, dynamic>> enterChallenge(String challengeId) =>
      api.post('challenge/enter', {'challengeId': challengeId});
  Future<Map<String, dynamic>> createChallenge(Map<String, dynamic> body) =>
      api.post('challenge/create', body);
  Future<Map<String, dynamic>> submitChallenge(Map<String, dynamic> body) =>
      api.post('challenge/submit', body);
  Future<Map<String, dynamic>> checkBankAnswer(Map<String, dynamic> body) =>
      api.post('bank/check', body);

  Future<Map<String, dynamic>> friends() => api.get('friends');
  Future<Map<String, dynamic>> addFriend(String code) =>
      api.post('friends/add', {'code': code});
  Future<Map<String, dynamic>> respondFriend(String fromCode, bool accept) =>
      api.post('friends/respond', {'fromCode': fromCode, 'accept': accept});
  Future<Map<String, dynamic>> removeFriend(String code) =>
      api.post('friends/remove', {'code': code});

  Future<Map<String, dynamic>> findFriend(String id) =>
      api.get('challenge/find?id=${BaseRepository.q(id)}');
  Future<Map<String, dynamic>> leaderboard(String quizId) =>
      api.get('quiz/leaderboard?id=${BaseRepository.q(quizId)}');
  Future<Map<String, dynamic>> monthlyLeaderboard({String? month}) =>
      api.get(month != null && month.isNotEmpty
          ? 'quiz/monthly-leaderboard?month=${BaseRepository.q(month)}'
          : 'quiz/monthly-leaderboard');
}
