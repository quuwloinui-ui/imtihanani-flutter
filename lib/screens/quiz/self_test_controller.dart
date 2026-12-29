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
  final _groups = <String, List<BankQuestionModel>>{};
  List<String> chapters = [];
  List<BankQuestionModel> practice = [];
  List<BankQuestionModel>? _pending;
  int _sequence = 0;
  final _owner = MistakeNotebookService.account;
  void _install(List<BankQuestionModel> questions) {
    final recent = LocalBankExporter.history(_owner).toSet();
    final older = <BankQuestionModel>[], seen = <BankQuestionModel>[];
    for (final q in questions) {
      (recent.contains(q.text.trim()) ? seen : older).add(q);
    }
    all = [...older, ...seen];
    _groups.clear();
    for (final q in all) {
      _groups.putIfAbsent(q.subject, () => []).add(q);
    }
    loading = false;
    _notify();
  }

  void _remember() {
    if (qIndex < practice.length) {
      LocalBankExporter.remember(_owner, practice[qIndex].text);
    }
  }

  void _invalidate() {
    _sequence++;
    checking = false;
    if (listening) {
      listening = false;
      unawaited(_speech.stop());
    }
  }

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
    final local = LocalBankExporter.allBankQuestions();
    if (local.isNotEmpty) _install(local);
    try {
      final response = await _repository.bank();
      if (_disposed || MistakeNotebookService.account != _owner) return;
      final cloud = ((response['questions'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => BankQuestionModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      if (cloud.isNotEmpty) {
        final seen = cloud
            .map((q) => (q.subject, q.chapter, q.text.trim()))
            .toSet();
        final combined = [
          ...cloud,
          ...local.where(
            (q) => !seen.contains((q.subject, q.chapter, q.text.trim())),
          ),
        ];
        if (selectedSubject == null) {
          _install(combined);
        } else {
          _pending = combined;
        }
      }
    } catch (e, st) {
      AppLog.error('selftest.bank', e, st);
    }
    if (!_disposed && loading) _install(local);
  }

  Map<String, List<BankQuestionModel>> get groupedSubjects => _groups;
  void selectSubject(String name) {
    _invalidate();
    selectedSubject = name;
    practice = groupedSubjects[name] ?? [];
    chapters = {AppStrings.all, ...practice.map((q) => q.chapter)}.toList();
    selectedChapter = AppStrings.all;
    qIndex = 0;
    _remember();
    selectedMcq = null;
    result = null;
    totalPoints = 0;
    _notify();
    startQuestionTimer();
  }

  void clearSubject() {
    _qTimer?.cancel();
    _invalidate();
    selectedSubject = null;
    if (_pending != null) {
      _install(_pending!);
      _pending = null;
    }
    _notify();
  }

  void setTimerMinutes(int mins) {
    if (checking || result != null) return;
    selectedMinutes = mins.clamp(1, 30);
    startQuestionTimer();
    _notify();
  }

  void selectChapter(String chapter) {
    _invalidate();
    selectedChapter = chapter;
    final list = groupedSubjects[selectedSubject] ?? [];
    practice = chapter == AppStrings.all
        ? list
        : list.where((q) => q.chapter == chapter).toList();
    qIndex = 0;
    _remember();
    selectedMcq = null;
    result = null;
    _notify();
    startQuestionTimer();
  }

  void selectMcq(int index) {
    if (checking || result != null) return;
    selectedMcq = index;
    _notify();
  }

  void nextOrRestart(int totalQuestions) {
    _invalidate();
    if (qIndex < totalQuestions - 1) {
      qIndex++;
    } else {
      qIndex = 0;
    }
    _remember();
    selectedMcq = null;
    result = null;
    _notify();
    startQuestionTimer();
  }

  void startQuestionTimer() {
    _qTimer?.cancel();
    qRemainingSec = selectedMinutes * 60;
    _notify();
    _resumeTimer();
  }

  void _resumeTimer() {
    _qTimer?.cancel();
    final deadline =
        DateTime.now().millisecondsSinceEpoch + qRemainingSec * 1000;
    _qTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_disposed || selectedSubject == null || result != null) {
        timer.cancel();
        return;
      }
      final left = ((deadline - DateTime.now().millisecondsSinceEpoch) / 1000)
          .ceil();
      qRemainingSec = left.clamp(0, qRemainingSec - 1);
      if (qRemainingSec == 0) {
        timer.cancel();
        if (qIndex < practice.length) {
          unawaited(revealBookletAnswer(practice[qIndex], timedOut: true));
        }
      }
      _notify();
    });
  }

  Future<void> revealBookletAnswer(
    BankQuestionModel q, {
    bool timedOut = false,
  }) async {
    if (_disposed || checking || result != null) return;
    final seq = _sequence;
    _qTimer?.cancel();
    var bookletAns = 'غير متوفرة';
    if (LocalBankExporter.isLocalQuestionId(q.id)) {
      bookletAns = q.modelAnswer.isNotEmpty ? q.modelAnswer : bookletAns;
      if (_disposed) return;
      result = (
        correct: false,
        score: 0,
        feedback:
            (timedOut
                ? 'انتهى وقت الاختبار ($selectedMinutes دقيقة).\n\n'
                : '') +
            bookletAns,
      );
      _notify();
      return;
    }
    checking = true;
    _notify();
    try {
      final res = await _repository.checkBankAnswer({
        'id': q.id,
        'giveUp': true,
      });
      bookletAns = (res['feedback'] ?? bookletAns).toString();
    } catch (e, st) {
      AppLog.error('selftest.reveal', e, st);
    }
    if (_disposed || seq != _sequence) return;
    checking = false;
    result = (
      correct: false,
      score: 0,
      feedback:
          (timedOut ? 'انتهى وقت السؤال ($selectedMinutes دقيقة).\n\n' : '') +
          bookletAns,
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
    final seq = _sequence;
    listening = true;
    _notify();
    await _speech.listen(
      listenOptions: SpeechListenOptions(localeId: 'ar-IQ'),
      onResult: (res) {
        if (_disposed || seq != _sequence) return;
        if (res.finalResult && res.recognizedWords.trim().isNotEmpty) {
          onVoiceAppend(res.recognizedWords.trim());
        }
      },
    );
  }

  Future<void> checkAnswer(BankQuestionModel q, String writtenAnswer) async {
    if (checking || result != null || _disposed) return;
    final choice = q.type == 'mcq' || q.type == 'tf';
    final index = selectedMcq;
    final text = writtenAnswer.trim();
    if (choice && (index == null || index >= q.options.length || index < 0)) {
      onError('اختر إجابة أولاً');
      return;
    }
    if (!choice && text.isEmpty) {
      onError('اكتب إجابتك أو سجّلها صوتياً أولاً');
      return;
    }
    final seq = _sequence;
    _qTimer?.cancel();
    checking = true;
    _notify();
    try {
      final local =
          LocalBankExporter.isLocalQuestionId(q.id) ||
          (choice ? q.correctIndex >= 0 : q.modelAnswer.trim().isNotEmpty);
      final res = local
          ? LocalBankExporter.gradeLocalBankAnswer(
              q,
              choice: index,
              writtenAnswer: text,
            )
          : await _repository.checkBankAnswer({
              'id': q.id,
              if (choice) 'choice': index else 'answer': text,
            });
      if (_disposed ||
          seq != _sequence ||
          _owner != MistakeNotebookService.account) {
        return;
      }
      final score = (res['score'] as num?)?.toInt() ?? 0;
      final ok =
          res['correct'] == true ||
          (!choice && !local && score >= q.points / 2);
      totalPoints += score;
      final feedback = (res['feedback'] ?? q.modelAnswer).toString();
      result = (correct: ok, score: score, feedback: feedback);
      final correct = (res['correctIndex'] as num?)?.toInt() ?? q.correctIndex;
      final model = choice && correct >= 0 && correct < q.options.length
          ? q.options[correct]
          : (res['modelAnswer'] ?? q.modelAnswer).toString();
      if (ok) {
        await MistakeNotebookService.recordCorrect(
          q.text,
          subject: q.subject,
          chapter: q.chapter,
        );
      } else if (model.trim().isNotEmpty) {
        await MistakeNotebookService.recordMistake(
          subject: q.subject,
          chapter: q.chapter,
          question: q.text,
          modelAnswer: model,
          userAnswer: choice ? q.options[index!] : text,
        );
      }
      await StudyStreakService.recordActivity(questions: 1);
    } catch (e, st) {
      AppLog.error('selftest.check', e, st);
      if (!_disposed && seq == _sequence && result == null) {
        _resumeTimer();
        onError(e.toString());
      }
    } finally {
      if (!_disposed && seq == _sequence) {
        checking = false;
        _notify();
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
