import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/data/local_bank_exporter.dart';
import '../../core/storage/achievements_service.dart';
import '../../core/storage/study_streak_service.dart';
import '../../core/storage/mistake_notebook_service.dart';
import '../../core/utils/app_log.dart';
import '../../models/quiz_model.dart';
import '../../providers/auth_provider.dart';
import '../../repositories/quiz_repository.dart';

class QuizPlayController extends ChangeNotifier {
  QuizPlayController({
    required this.quiz,
    required this.authProvider,
    required this.viewLeaderboardOnly,
    required this.challengeId,
    required this.onError,
    required this.onCelebrate,
    QuizRepository? repository,
  }) : _repository = repository ?? QuizRepository.instance;

  final OnlineQuizModel quiz;
  final AuthProvider authProvider;
  final bool viewLeaderboardOnly;
  final String? challengeId;
  final void Function(String message) onError;
  final VoidCallback onCelebrate;
  final QuizRepository _repository;

  /// يحمل `int` للاختياري/صح وخطأ، و`String` لملء الفراغ/المقالي.
  late List<dynamic> answers;
  int qIndex = 0;
  int elapsedSec = 0;
  int remainingSec = 0;
  Timer? _timer;
  bool submitting = false;
  bool finished = false;
  int finalScore = 0;
  List<QuizReviewItem> review = const [];
  List<QuizLeaderboardEntry> leaderboard = [];
  ChallengeModel? challengeResult;
  bool loadingBoard = false;
  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void init() {
    answers = List<dynamic>.filled(quiz.questions.length, null);
    remainingSec = challengeId != null ? 10 * 60 : quiz.mins * 60;
    if (challengeId == null) {
      final nowMs = authProvider.nowMs();
      final windowSec =
          ((quiz.start + quiz.mins * 60000 - nowMs) / 1000).floor();
      if (windowSec < remainingSec) {
        remainingSec = windowSec < 1 ? 1 : windowSec;
      }
    }

    if (challengeId == null && (viewLeaderboardOnly || quiz.myScore != null)) {
      finished = true;
      finalScore = quiz.myScore ?? 0;
      loadLeaderboard();
    } else if (quiz.questions.isNotEmpty) {
      _startTimer();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_disposed || finished) return;
      elapsedSec++;
      if (remainingSec > 1) {
        remainingSec--;
        _notify();
      } else {
        remainingSec = 0;
        _notify();
        submitQuiz();
      }
    });
  }

  void selectAnswer(int optionIdx) {
    if (finished) return;
    answers[qIndex] = optionIdx;
    _notify();
  }

  void setTextAnswer(String text) {
    if (finished) return;
    answers[qIndex] = text;
    _notify();
  }

  int get answeredCount => answers
      .where((a) => a != null && a.toString().trim().isNotEmpty)
      .length;

  void prevQuestion() {
    if (qIndex > 0) {
      qIndex--;
      _notify();
    }
  }

  void nextQuestion() {
    if (qIndex < quiz.questions.length - 1) {
      qIndex++;
      _notify();
    }
  }

  Future<void> loadLeaderboard() async {
    loadingBoard = true;
    _notify();
    try {
      final res = await _repository.leaderboard(quiz.id);
      if (_disposed) return;
      final rows = ((res['rows'] as List?) ?? [])
          .whereType<Map>()
          .map((e) =>
              QuizLeaderboardEntry.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      leaderboard = rows;
      loadingBoard = false;
      _notify();
      if (rows.any((r) => r.me && r.rank <= 3)) {
        onCelebrate();
      }
    } catch (e) {
      if (_disposed) return;
      loadingBoard = false;
      _notify();
      onError(e.toString());
    }
  }

  Future<void> submitQuiz() async {
    if (submitting || finished) return;
    _timer?.cancel();
    submitting = true;
    _notify();

    try {
      if (challengeId != null) {
        final res = await _repository.submitChallenge({
          'challengeId': challengeId,
          'answers': answers,
          'timeSec': elapsedSec,
        });
        if (_disposed) return;
        final ch = res['challenge'] is Map
            ? ChallengeModel.fromJson(
                Map<String, dynamic>.from(res['challenge']))
            : null;
        final myCode = authProvider.user?.code ?? '';
        finalScore = (res['score'] as num?)?.toInt() ?? 0;
        review = QuizReviewItem.listFrom(res['review']);
        challengeResult = ch;
        finished = true;
        submitting = false;
        _notify();
        if (ch != null && ch.winnerCode == myCode) {
          onCelebrate();
        }
      } else if (LocalBankExporter.isLocalQuizId(quiz.id)) {
        final localRes = LocalBankExporter.gradeLocalOnlineQuiz(quiz, answers);
        finalScore = localRes.score;
        review = localRes.review;
        for (var i = 0; i < quiz.questions.length && i < review.length; i++) {
          final q = quiz.questions[i];
          if (review[i].ok) {
            await MistakeNotebookService.recordCorrect(q.text);
          } else {
            await MistakeNotebookService.recordMistake(
              subject: quiz.subject,
              chapter: quiz.title,
              question: q.text,
              modelAnswer: review[i].modelAnswer,
              userAnswer: (answers[i] ?? '').toString(),
            );
          }
        }
        await StudyStreakService.recordActivity(questions: answeredCount);
        await AchievementsService.incrementMetric('quizzes_done');
        if (quiz.maxPoints > 0 && finalScore >= quiz.maxPoints) {
          await AchievementsService.incrementMetric('perfect_quizzes');
        }
        finished = true;
        submitting = false;
        _notify();
        if (quiz.maxPoints > 0 && finalScore / quiz.maxPoints >= 0.7) {
          onCelebrate();
        }
      } else {
        final res = await _repository.submitQuiz({
          'id': quiz.id,
          'answers': answers,
          'timeSec': elapsedSec,
        });
        if (_disposed) return;
        finalScore = (res['score'] as num?)?.toInt() ?? 0;
        review = QuizReviewItem.listFrom(res['review']);
        finished = true;
        submitting = false;
        _notify();
        if (quiz.maxPoints > 0 && finalScore / quiz.maxPoints >= 0.7) {
          onCelebrate();
        }
        await loadLeaderboard();
      }
    } catch (e, st) {
      AppLog.error('quiz.submit', e, st);
      if (!_disposed) {
        if (remainingSec > 0) _startTimer();
        submitting = false;
        _notify();
        onError(e.toString());
      }
    }
  }

  Future<void> forfeitAndExit() async {
    if (finished || challengeId == null) return;
    _timer?.cancel();
    submitting = true;
    _notify();
    try {
      final res = await _repository.forfeitChallenge(challengeId!);
      if (_disposed) return;
      if (res['challenge'] is Map) {
        challengeResult = ChallengeModel.fromJson(
            Map<String, dynamic>.from(res['challenge']));
      }
      finished = true;
      submitting = false;
      _notify();
    } catch (e, st) {
      AppLog.error('quiz.forfeit', e, st);
      if (_disposed) return;
      finished = true;
      submitting = false;
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
