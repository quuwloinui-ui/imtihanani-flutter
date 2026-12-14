import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../core/data/local_bank_exporter.dart';
import '../../core/storage/mistake_notebook_service.dart';
import '../../core/storage/study_streak_service.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/utils/app_log.dart';
import '../../models/quiz_model.dart';
import '../../repositories/quiz_repository.dart';

class SelfTestController extends ChangeNotifier {
  SelfTestController({
    required this.onError,
    required this.onVoiceAppend,
    QuizRepository? repository,
  }) : _repository = repository ?? QuizRepository.instance;

  final void Function(String message) onError;
  final void Function(String words) onVoiceAppend;
  final QuizRepository _repository;

  static const int questionSeconds = 1800;
  int selectedMinutes = 30;

  bool loading = true;
  List<BankQuestionModel> all = [];
  String? selectedSubject;
  String selectedChapter = AppStrings.all;
  int qIndex = 0;
  int? selectedMcq;
  final SpeechToText _speech = SpeechToText();
  bool speechReady = false;
  bool listening = false;
  bool checking = false;
  ({bool correct, int score, String feedback})? result;
  int totalPoints = 0;
  int qRemainingSec = 1800;
  Timer? _qTimer;
  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> init() async {
    await Future.wait([_initSpeech(), loadBank()]);
  }

  Future<void> _initSpeech() async {
    try {
      final ok = await _speech.initialize();
      if (!_disposed) {
        speechReady = ok;
        _notify();
      }
    } catch (e, st) {
      AppLog.error('self_test_controller', e, st);
    }
  }

  Future<void> loadBank() async {
    loading = true;
    _notify();
    List<BankQuestionModel> cloud = [];
    try {
      final res = await _repository.bank();
      if (_disposed) return;
      cloud = ((res['questions'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => BankQuestionModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (e, st) { AppLog.error('self_test_controller', e, st); }
    if (_disposed) return;
    final seen = cloud.map((q) => q.text.trim()).toSet();
    final local = LocalBankExporter.allBankQuestions()
        .where((q) => !seen.contains(q.text.trim()))
        .toList();
    all = [...cloud, ...local];
    loading = false;
    _notify();
  }

  Map<String, List<BankQuestionModel>> get groupedSubjects {
    final subjects = <String, List<BankQuestionModel>>{};
    for (final q in all) {
      subjects.putIfAbsent(q.subject, () => []).add(q);
    }
    return subjects;
  }

  void selectSubject(String name) {
    selectedSubject = name;
    selectedChapter = AppStrings.all;
    qIndex = 0;
    selectedMcq = null;
    result = null;
    totalPoints = 0;
    _notify();
    startQuestionTimer();
  }

  void clearSubject() {
    _qTimer?.cancel();
    selectedSubject = null;
    _notify();
  }

  void setTimerMinutes(int mins) {
    selectedMinutes = mins.clamp(1, 30);
    startQuestionTimer();
    _notify();
  }

  void selectChapter(String chapter) {
    selectedChapter = chapter;
    qIndex = 0;
    selectedMcq = null;
    result = null;
    _notify();
    startQuestionTimer();
  }

  void selectMcq(int index) {
    if (result != null) return;
    selectedMcq = index;
    _notify();
  }

  void nextOrRestart(int totalQuestions) {
    if (qIndex < totalQuestions - 1) {
      qIndex++;
    } else {
      qIndex = 0;
    }
    selectedMcq = null;
    result = null;
    _notify();
    startQuestionTimer();
  }

  void startQuestionTimer() {
    _qTimer?.cancel();
    qRemainingSec = selectedMinutes * 60;
    _qTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_disposed || selectedSubject == null || result != null) return;
      if (qRemainingSec > 1) {
        qRemainingSec--;
        _notify();
      } else {
        _qTimer?.cancel();
        final qs = all
            .where((q) =>
                q.subject == selectedSubject &&
                (selectedChapter == AppStrings.all || q.chapter == selectedChapter))
            .toList();
        if (qIndex < qs.length) {
          revealBookletAnswer(qs[qIndex], timedOut: true);
        }
      }
    });
  }

  Future<void> revealBookletAnswer(
    BankQuestionModel q, {
    bool timedOut = false,
  }) async {
    _qTimer?.cancel();
    var bookletAns = 'غير متوفرة';
    if (LocalBankExporter.isLocalQuestionId(q.id)) {
      bookletAns = q.modelAnswer.isNotEmpty ? q.modelAnswer : bookletAns;
      if (_disposed) return;
      result = (
        correct: false,
        score: 0,
        feedback: (timedOut ? 'انتهى وقت الاختبار ($selectedMinutes دقيقة).\n\n' : '') + bookletAns,
      );
      _notify();
      return;
    }
    try {
      final res =
          await _repository.checkBankAnswer({'id': q.id, 'giveUp': true});
      bookletAns = (res['feedback'] ?? bookletAns).toString();
    } catch (e, st) {
      AppLog.error('selftest.reveal', e, st);
    }
    if (_disposed) return;
    result = (
      correct: false,
      score: 0,
      feedback:
          (timedOut ? 'انتهى وقت السؤال (5 دقائق).\n\n' : '') + bookletAns,
    );
    _notify();
  }

  Future<void> toggleVoice() async {
    if (listening) {
      await _speech.stop();
      listening = false;
      _notify();
      return;
    }
    listening = true;
    _notify();
    await _speech.listen(
      listenOptions: SpeechListenOptions(localeId: 'ar-IQ'),
      onResult: (res) {
        if (res.finalResult && res.recognizedWords.trim().isNotEmpty) {
          onVoiceAppend(res.recognizedWords.trim());
        }
      },
    );
  }

  Future<void> checkAnswer(BankQuestionModel q, String writtenAnswer) async {
    _qTimer?.cancel();
    if (q.type == 'mcq') {
      if (selectedMcq == null) {
        onError('اختر إجابة أولاً');
        return;
      }
      if (checking || result != null) return;
      if (LocalBankExporter.isLocalQuestionId(q.id) || q.correctIndex >= 0) {
        final res = LocalBankExporter.gradeLocalBankAnswer(q, choice: selectedMcq);
        final sc = (res['score'] as num?)?.toInt() ?? 0;
        totalPoints += sc;
        result = (
          correct: res['correct'] == true,
          score: sc,
          feedback: (res['feedback'] ?? '').toString(),
        );
        _notify();
        return;
      }
      checking = true;
      _notify();
      try {
        final res = await _repository
            .checkBankAnswer({'id': q.id, 'choice': selectedMcq});
        if (_disposed) return;
        final sc = (res['score'] as num?)?.toInt() ?? 0;
        totalPoints += sc;
        result = (
          correct: res['correct'] == true,
          score: sc,
          feedback: (res['feedback'] ?? '').toString(),
        );
        checking = false;
        _notify();
      } catch (e, st) {
        AppLog.error('selftest.mcq', e, st);
        if (!_disposed) {
          checking = false;
          _notify();
          onError(e.toString());
        }
      }
      return;
    }

    if (checking || result != null) return;
    final ans = writtenAnswer.trim();
    if (ans.isEmpty) {
      onError('اكتب إجابتك أو سجّلها صوتياً أولاً');
      return;
    }
    if (LocalBankExporter.isLocalQuestionId(q.id) || q.modelAnswer.trim().isNotEmpty) {
      checking = true;
      _notify();
      try {
        final res = LocalBankExporter.gradeLocalBankAnswer(q, writtenAnswer: ans);
        final sc = (res['score'] as num?)?.toInt() ?? 0;
        final ok = res['correct'] == true;
        await StudyStreakService.recordActivity(questions: 1);
        if (ok) {
          await MistakeNotebookService.recordCorrect(q.text);
        } else {
          await MistakeNotebookService.recordMistake(
            subject: q.subject,
            chapter: q.chapter,
            question: q.text,
            modelAnswer: q.modelAnswer,
            userAnswer: ans,
          );
        }
        if (_disposed) return;
        totalPoints += sc;
        result = (
          correct: ok,
          score: sc,
          feedback: (res['feedback'] ?? q.modelAnswer).toString(),
        );
      } finally {
        if (!_disposed) {
          checking = false;
          _notify();
        }
      }
      return;
    }
    checking = true;
    _notify();
    try {
      final res = await _repository.checkBankAnswer({
        'id': q.id,
        'answer': ans,
      });
      if (_disposed) return;
      final sc = (res['score'] as num?)?.toInt() ?? 0;
      final ok = res['correct'] == true || sc >= (q.points / 2);
      totalPoints += sc;
      result = (
        correct: ok,
        score: sc,
        feedback: (res['feedback'] ?? q.modelAnswer).toString(),
      );
      checking = false;
      _notify();
    } catch (e) {
      if (!_disposed) {
        checking = false;
        _notify();
        onError(e.toString());
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _qTimer?.cancel();
    _speech.stop();
    super.dispose();
  }
}
