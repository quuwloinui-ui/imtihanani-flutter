import 'base_repository.dart';
import 'dart:convert';
import '../core/storage/prefs_storage.dart';

class QuizRepository extends BaseRepository {
  QuizRepository([super.gateway]);
  static final QuizRepository instance = QuizRepository();

  Future<Map<String, dynamic>> quizzes() => api.get('quizzes');
  Future<Map<String, dynamic>> challenges() => api.get('challenges');
  Future<Map<String, dynamic>> bank() async {
    const key = 'publicBank4';
    try {
      final data = await api.get('bank').timeout(const Duration(seconds: 6));
      final safe = (data['questions'] as List? ?? [])
          .whereType<Map>()
          .where((q) =>
              q['gids'] == null ||
              (q['gids'] is List && (q['gids'] as List).isEmpty))
          .take(600)
          .map((q) => <String, dynamic>{
                for (final k in [
                  'id',
                  'subject',
                  'chapter',
                  'topic',
                  'type',
                  't',
                  'opts'
                ])
                  if (q.containsKey(k)) k: q[k]
              })
          .toList();
      await PrefsStorage.setString(
          key,
          jsonEncode({
            'questions': safe,
            'at': DateTime.now().millisecondsSinceEpoch
          })).catchError((_) {});
      return data;
    } catch (_) {
      final raw = PrefsStorage.getString(key);
      if (raw.isEmpty) rethrow;
      final cache = jsonDecode(raw) as Map<String, dynamic>;
      if (DateTime.now().millisecondsSinceEpoch - cache['at'] > 86400000) {
        rethrow;
      }
      return cache;
    }
  }

  final _warm = <String, Future<Map<String, dynamic>>>{};
  DateTime? _start;
  void clearPreload() {
    _warm.clear();
    _start = null;
  }

  void preload() {
    clearPreload();
    _start = DateTime.now();
    for (final path in ['royale/active', 'raid/active']) {
      _warm[path] = api.get(path).catchError((_) => <String, dynamic>{});
    }
  }

  Future<Map<String, dynamic>> _first(String path) async {
    final cached = _warm.remove(path);
    if (cached != null &&
        _start != null &&
        DateTime.now().difference(_start!).inSeconds < 12) {
      final data = await cached;
      if (data.isNotEmpty) return data;
    }
    return api.get(path);
  }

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
  Future<Map<String, dynamic>> friendRequests() => api.get('friends/requests');
  Future<Map<String, dynamic>> respondFriendRequest(
          String fromCode, bool accept) =>
      api.post('friends/respond', {'fromCode': fromCode, 'accept': accept});

  Future<Map<String, dynamic>> findFriend(String id) =>
      api.get('challenge/find?id=${BaseRepository.q(id)}');
  Future<Map<String, dynamic>> leaderboard(String quizId) =>
      api.get('quiz/leaderboard?id=${BaseRepository.q(quizId)}');
  Future<Map<String, dynamic>> monthlyLeaderboard({String? month}) =>
      api.get(month != null && month.isNotEmpty
          ? 'quiz/monthly-leaderboard?month=${BaseRepository.q(month)}'
          : 'quiz/monthly-leaderboard');

  Future<Map<String, dynamic>> studyRooms({String after = ''}) =>
      api.get(after.isEmpty
          ? 'study-rooms'
          : 'study-rooms?after=${BaseRepository.q(after)}');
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

  Future<Map<String, dynamic>> activeRoyale() => _first('royale/active');
  Future<Map<String, dynamic>> royaleBankQuestions({
    String subject = '',
    String chapter = '',
  }) =>
      api.get(
          'royale/bank-questions?subject=${BaseRepository.q(subject)}&chapter=${BaseRepository.q(chapter)}');
  Future<Map<String, dynamic>> createRoyaleRoom(Map<String, dynamic> body) =>
      api.post('royale/create', body);
  Future<Map<String, dynamic>> openRoyaleRoom(String roomId) =>
      api.post('royale/open', {'roomId': roomId});
  Future<Map<String, dynamic>> startRoyaleNow(String roomId) =>
      api.post('royale/start-now', {'roomId': roomId});
  Future<Map<String, dynamic>> joinRoyale(String roomId, {String? prov}) =>
      api.post('royale/join', {
        'roomId': roomId,
        if (prov != null && prov.isNotEmpty) 'prov': prov,
      });
  Future<Map<String, dynamic>> royaleStatus(String roomId) =>
      api.get('royale/status?id=${BaseRepository.q(roomId)}');
  Future<Map<String, dynamic>> answerRoyale(
          String roomId, int roundIndex, int selectedIndex) =>
      api.post('royale/answer', {
        'roomId': roomId,
        'roundIndex': roundIndex,
        'selectedIndex': selectedIndex,
      });
  Future<Map<String, dynamic>> royaleLeaderboard(String roomId) =>
      api.get('royale/leaderboard?id=${BaseRepository.q(roomId)}');

  Future<Map<String, dynamic>> activeTournament({String? id}) =>
      api.get(id != null && id.isNotEmpty
          ? 'tournament/active?id=${BaseRepository.q(id)}'
          : 'tournament/active');
  Future<Map<String, dynamic>> createTournament(Map<String, dynamic> body) =>
      api.post('tournament/create', body);
  Future<Map<String, dynamic>> registerTournament(Map<String, dynamic> body) =>
      api.post('tournament/register', body);
  Future<Map<String, dynamic>> govDrawTournament(String tournamentId,
          {int durationMins = 15}) =>
      api.post('tournament/gov-draw', {
        'tournamentId': tournamentId,
        'durationMins': durationMins,
      });
  Future<Map<String, dynamic>> scheduleTournamentStage(
          Map<String, dynamic> body) =>
      api.post('tournament/schedule-stage', body);
  Future<Map<String, dynamic>> startTournament(Map<String, dynamic> body) =>
      api.post('tournament/start', body);
  Future<Map<String, dynamic>> readyTournament(String tournamentId,
          {bool? ready}) =>
      api.post('tournament/ready', {
        'tournamentId': tournamentId,
        if (ready != null) 'ready': ready,
      });
  Future<Map<String, dynamic>> renameTournamentTeam(
          String tournamentId, String teamName) =>
      api.post('tournament/rename-team', {
        'tournamentId': tournamentId,
        'teamName': teamName,
      });
  Future<Map<String, dynamic>> manageTournamentMembers(
          Map<String, dynamic> body) =>
      api.post('tournament/manage-members', body);
  Future<Map<String, dynamic>> eliminateTournamentTeam(
          Map<String, dynamic> body) =>
      api.post('tournament/eliminate-team', body);
  Future<Map<String, dynamic>> wildcardTournament(String tournamentId,
          {String? teamId}) =>
      api.post('tournament/wildcard', {
        'tournamentId': tournamentId,
        if (teamId != null && teamId.isNotEmpty) 'teamId': teamId,
      });
  Future<Map<String, dynamic>> substituteTournamentMember(
          String tournamentId, String studentCode,
          {String? replaceCode}) =>
      api.post('tournament/substitute', {
        'tournamentId': tournamentId,
        'studentCode': studentCode,
        if (replaceCode != null && replaceCode.isNotEmpty)
          'replaceCode': replaceCode,
      });
  Future<
      Map<String,
          dynamic>> tournamentTrapCandidates(String tournamentId) => api.get(
      'tournament/trap-candidates?tournamentId=${BaseRepository.q(tournamentId)}');
  Future<Map<String, dynamic>> setTournamentTrap(
          String tournamentId, String questionId) =>
      api.post('tournament/set-trap', {
        'tournamentId': tournamentId,
        'questionId': questionId,
      });
  Future<Map<String, dynamic>> cheerTournamentTeam(
          String tournamentId, String teamId,
          {String? matchId}) =>
      api.post('tournament/cheer', {
        'tournamentId': tournamentId,
        'teamId': teamId,
        if (matchId != null && matchId.isNotEmpty) 'matchId': matchId,
      });
  Future<Map<String, dynamic>> submitTournamentMatch(
          String tournamentId, Map<String, dynamic> answers) =>
      api.post('tournament/submit-match', {
        'tournamentId': tournamentId,
        'answers': answers,
      });

  Future<Map<String, dynamic>> activeRaids({String? id}) =>
      _first(id != null && id.isNotEmpty
          ? 'raid/active?id=${BaseRepository.q(id)}'
          : 'raid/active');
  Future<Map<String, dynamic>> createRaid(Map<String, dynamic> body) =>
      api.post('raid/create', body);
  Future<Map<String, dynamic>> attackRaid(
          String raidId, String questionId, dynamic answer) =>
      api.post('raid/attack', {
        'raidId': raidId,
        'questionId': questionId,
        'answer': answer,
      });

  Future<dynamic> millionMeta([String? subject, String? chapter]) async =>
      (await api.get(
              'millionaire/meta?subject=${BaseRepository.q(subject ?? '')}&chapter=${BaseRepository.q(chapter ?? '')}'))[
          'items'];
  Future<Map<String, dynamic>> million(
          String action, Map<String, dynamic> body) =>
      api.post('millionaire/$action', body);
  Future<dynamic> millionLeaders() async =>
      (await api.get('millionaire/leaderboard'))['rows'];

  Future<Map<String, dynamic>> startBlitz({String subject = 'شامل وزاري'}) =>
      api.post('blitz/start', {'subject': subject});
  Future<Map<String, dynamic>> answerBlitz(
          String sessionId, String questionId, dynamic answer) =>
      api.post('blitz/answer', {
        'sessionId': sessionId,
        'questionId': questionId,
        'answer': answer,
      });
  Future<Map<String, dynamic>> blitzLeaderboard() =>
      api.get('blitz/leaderboard');

  Future<Map<String, dynamic>> conquestMap() => api.get('conquest/map');
  Future<Map<String, dynamic>> launchConquest(String targetProv, String subject,
          {String? attackerProv}) =>
      api.post('conquest/launch', {
        'targetProv': targetProv,
        'subject': subject,
        if (attackerProv != null && attackerProv.isNotEmpty)
          'attackerProv': attackerProv,
      });
  Future<Map<String, dynamic>> fightConquest(
          String invasionId, Map<String, dynamic> answers,
          {String? prov}) =>
      api.post('conquest/fight', {
        'invasionId': invasionId,
        'answers': answers,
        if (prov != null && prov.isNotEmpty) 'prov': prov,
      });
  Future<Map<String, dynamic>> resolveConquest(String invasionId) =>
      api.post('conquest/resolve', {'invasionId': invasionId});
}
