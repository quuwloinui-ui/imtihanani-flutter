import 'base_repository.dart';

class QuizRepository extends BaseRepository {
  QuizRepository([super.gateway]);
  static final QuizRepository instance = QuizRepository();

  Future<Map<String, dynamic>> quizzes() => api.get('quizzes');
  Future<Map<String, dynamic>> challenges() => api.get('challenges');
  Future<Map<String, dynamic>> bank() => api.get('bank');
  Future<Map<String, dynamic>> qaBank({
    String? subject,
    String? chapter,
    String? query,
    int offset = 0,
    int limit = 15,
    bool paged = true,
  }) {
    final params = <String>[
      if (paged) 'paged=1',
      if (limit > 0) 'limit=$limit',
      if (offset > 0) 'offset=$offset',
      if (subject != null && subject.isNotEmpty)
        'subject=${BaseRepository.q(subject)}',
      if (chapter != null && chapter.isNotEmpty && chapter != 'الكل')
        'chapter=${BaseRepository.q(chapter)}',
      if (query != null && query.isNotEmpty) 'q=${BaseRepository.q(query)}',
    ];
    return api.get(params.isEmpty ? 'bank/qa' : 'bank/qa?${params.join('&')}');
  }

  Future<Map<String, dynamic>> createQuiz(Map<String, dynamic> body) =>
      api.post('quiz', body);
  Future<Map<String, dynamic>> deleteQuiz(String quizId) =>
      api.post('quiz/delete', {'id': quizId});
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
  Future<Map<String, dynamic>> createChallenge(Map<String, dynamic> body) =>
      api.post('challenge/create', body);
  Future<Map<String, dynamic>> submitChallenge(Map<String, dynamic> body) =>
      api.post('challenge/submit', body);
  Future<Map<String, dynamic>> forfeitChallenge(String challengeId) =>
      api.post('challenge/forfeit', {'challengeId': challengeId});
  Future<Map<String, dynamic>> checkBankAnswer(Map<String, dynamic> body) =>
      api.post('bank/check', body);
  Future<Map<String, dynamic>> addBankQuestion(Map<String, dynamic> body) =>
      api.post('bank/add', body);
  Future<Map<String, dynamic>> updateBankQuestion(Map<String, dynamic> body) =>
      api.post('bank/update', body);
  Future<Map<String, dynamic>> deleteBankQuestion(String id) =>
      api.post('bank/delete', {'id': id});

  Future<Map<String, dynamic>> friends() => api.get('friends');
  Future<Map<String, dynamic>> addFriend(String code) =>
      api.post('friends/add', {'code': code});
  Future<Map<String, dynamic>> removeFriend(String code) =>
      api.post('friends/remove', {'code': code});
  Future<Map<String, dynamic>> requestFriend(String code) =>
      api.post('friends/request', {'code': code});
  Future<Map<String, dynamic>> friendRequests() =>
      api.get('friends/requests');
  Future<Map<String, dynamic>> respondFriendRequest(String fromCode, bool accept) =>
      api.post('friends/respond', {'fromCode': fromCode, 'accept': accept});

  Future<Map<String, dynamic>> findFriend(String id) =>
      api.get('challenge/find?id=${BaseRepository.q(id)}');
  Future<Map<String, dynamic>> leaderboard(String quizId) =>
      api.get('quiz/leaderboard?id=${BaseRepository.q(quizId)}');
  Future<Map<String, dynamic>> monthlyLeaderboard({String? month}) =>
      api.get(month != null && month.isNotEmpty
          ? 'quiz/monthly-leaderboard?month=${BaseRepository.q(month)}'
          : 'quiz/monthly-leaderboard');

  Future<Map<String, dynamic>> studyRooms() => api.get('study-rooms');
  Future<Map<String, dynamic>> createStudyRoom(Map<String, dynamic> body) =>
      api.post('study-room/create', body);
  Future<Map<String, dynamic>> respondStudyRoom(String roomId, bool accept) =>
      api.post('study-room/respond', {'roomId': roomId, 'accept': accept});
  Future<Map<String, dynamic>> randomStudyRoom() =>
      api.post('study-room/random', {});
  Future<Map<String, dynamic>> studyRoomStatus(String id) =>
      api.get('study-room/status?id=${BaseRepository.q(id)}');
  Future<Map<String, dynamic>> leaveStudyRoom(String roomId) =>
      api.post('study-room/leave', {'roomId': roomId});
}
