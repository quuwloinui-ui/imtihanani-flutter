import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/constants/app_constants.dart';
import '../../models/quiz_model.dart';
import '../../repositories/quiz_repository.dart';
import '../../services/srs_service.dart';

class BookletQaController extends ChangeNotifier {
  BookletQaController({
    required this.onMessage,
    QuizRepository? repository,
  }) : _repository = repository ?? QuizRepository.instance;

  final void Function(String message, {bool isError}) onMessage;
  final QuizRepository _repository;
  final SrsService _srs = SrsService();

  String selectedSubject = 'الكل';
  String selectedChapter = 'الكل';
  String search = '';
  bool loading = true;
  bool loadingMore = false;
  bool checking = false;
  bool soloMode = true;
  bool srsDueOnly = false;
  bool selfQuizMode = true;

  List<BankQuestionModel> questions = [];
  List<String> serverChapters = [];
  Map<String, int> countsBySubject = {};
  int maxPerSubject = 5000;
  int totalFiltered = 0;
  bool hasMore = false;
  int currentIndex = 0;

  final Map<String, bool> revealed = {};
  final Map<String, int> pickedOpt = {};
  final Map<String, Map<String, dynamic>> gradedResults = {};

  int sessionAnswered = 0;
  int sessionCorrect = 0;
  int streak = 0;
  int bestStreak = 0;

  String uploadSubject = AppConstants.iraqi6thSubjects.first;
  int extractCount = 20;
  String? pdfName;
  String? pdfBase64;
  bool extracting = false;
  bool mutating = false;
  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  int get totalBankCount {
    if (countsBySubject.isNotEmpty) {
      return countsBySubject.values.fold(0, (a, b) => a + b);
    }
    return totalFiltered > 0 ? totalFiltered : questions.length;
  }

  int countForSubject(String subject) {
    if (subject == 'الكل') return totalBankCount;
    if (countsBySubject.containsKey(subject)) {
      return countsBySubject[subject] ?? 0;
    }
    return questions.where((q) => q.subject == subject).length;
  }

  int remainingForSubject(String subject) =>
      (maxPerSubject - countForSubject(subject)).clamp(0, maxPerSubject);

  List<String> get availableChapters {
    if (serverChapters.isNotEmpty) return ['الكل', ...serverChapters];
    final set = <String>{};
    for (final q in questions) {
      final ch = q.chapter.trim();
      if (ch.isNotEmpty) set.add(ch);
    }
    return ['الكل', ...set];
  }

  List<BankQuestionModel> get filteredQuestions => questions;

  BankQuestionModel? get currentQuestion =>
      (currentIndex >= 0 && currentIndex < questions.length)
          ? questions[currentIndex]
          : null;

  bool isQuestionAnswered(String id) =>
      gradedResults.containsKey(id) || revealed[id] == true;

  int get srsDueCount => _srs.dueCount(questions);
  int wrongCountFor(String id) => _srs.wrongCountFor(id);

  void setSrsDueOnly(bool value) {
    srsDueOnly = value;
    currentIndex = 0;
    questions = _srs.prioritize(questions, dueOnly: srsDueOnly);
    _notify();
  }

  bool get isCurrentAnswered {
    final q = currentQuestion;
    if (q == null) return false;
    return isQuestionAnswered(q.id);
  }

  void setSoloMode(bool value) {
    soloMode = value;
    load();
  }

  void setSearch(String value) {
    search = value.trim();
    load();
  }

  void setSelfQuizMode(bool value) {
    selfQuizMode = value;
    _notify();
  }

  void setSubject(String subject) {
    selectedSubject = subject;
    selectedChapter = 'الكل';
    load();
  }

  void setChapter(String chapter) {
    selectedChapter = chapter;
    load();
  }

  void setUploadSubject(String subject) {
    uploadSubject = subject;
    _notify();
  }

  void setExtractCount(int count) {
    extractCount = count;
    _notify();
  }

  void reveal(String questionId) {
    revealed[questionId] = true;
    _notify();
  }

  void pickOption(String questionId, int optionIndex) {
    pickedOpt[questionId] = optionIndex;
    revealed[questionId] = true;
    _notify();
  }

  Future<void> submitSoloMcq(BankQuestionModel q, int optionIndex) async {
    if (checking || isQuestionAnswered(q.id)) return;
    pickedOpt[q.id] = optionIndex;
    checking = true;
    _notify();
    try {
      final res = await _repository.checkBankAnswer({
        'id': q.id,
        'choice': optionIndex,
      });
      if (_disposed) return;
      _applyGradeResult(q.id, res);
    } catch (e) {
      if (_disposed) return;
      final ok = q.correctIndex >= 0 && optionIndex == q.correctIndex;
      _applyGradeResult(q.id, {
        'correct': ok,
        'score': ok ? q.points : 0,
        'feedback': q.modelAnswer.isNotEmpty
            ? q.modelAnswer
            : (q.correctIndex >= 0 && q.correctIndex < q.options.length
                ? 'الإجابة الصحيحة: ${q.options[q.correctIndex]}'
                : 'تم تسجيل إجابتك'),
        'correctIndex': q.correctIndex,
      });
    } finally {
      if (!_disposed) {
        checking = false;
        _notify();
      }
    }
  }

  Future<void> submitSoloWritten(BankQuestionModel q, String answer) async {
    final trimmed = answer.trim();
    if (trimmed.isEmpty) {
      onMessage('اكتب إجابتك أولاً', isError: true);
      return;
    }
    if (checking || isQuestionAnswered(q.id)) return;
    checking = true;
    _notify();
    try {
      final res = await _repository.checkBankAnswer({
        'id': q.id,
        'answer': trimmed,
      });
      if (_disposed) return;
      _applyGradeResult(q.id, res);
    } catch (e) {
      if (!_disposed) onMessage(e.toString(), isError: true);
    } finally {
      if (!_disposed) {
        checking = false;
        _notify();
      }
    }
  }

  Future<void> giveUpSolo(BankQuestionModel q) async {
    if (checking || isQuestionAnswered(q.id)) return;
    checking = true;
    _notify();
    try {
      final res = await _repository.checkBankAnswer({
        'id': q.id,
        'giveUp': true,
      });
      if (_disposed) return;
      _applyGradeResult(q.id, res);
    } catch (e) {
      if (_disposed) return;
      _applyGradeResult(q.id, {
        'correct': false,
        'score': 0,
        'feedback': q.modelAnswer.isNotEmpty ? q.modelAnswer : 'راجع الملزمة',
        'correctIndex': q.correctIndex,
      });
    } finally {
      if (!_disposed) {
        checking = false;
        _notify();
      }
    }
  }

  void _applyGradeResult(String qId, Map<String, dynamic> res) {
    final isOk = res['correct'] == true;
    _srs.recordAttempt(qId, isOk);
    if (!isOk && soloMode) {
      final idx = questions.indexWhere((x) => x.id == qId);
      if (idx >= 0) {
        final copy = questions[idx];
        final insertAt = (idx + 3 < questions.length) ? idx + 3 : questions.length;
        if (!questions.sublist(idx + 1).any((x) => x.id == qId)) {
          questions.insert(insertAt, copy);
        }
      }
    }
    gradedResults[qId] = Map<String, dynamic>.from(res);
    revealed[qId] = true;
    sessionAnswered++;
    if (res['correct'] == true) {
      sessionCorrect++;
      streak++;
      if (streak > bestStreak) bestStreak = streak;
    } else {
      streak = 0;
    }
    final prof = res['profileSummary'];
    if (prof is Map) {
      streak = (prof['streak'] as num?)?.toInt() ?? streak;
      bestStreak = (prof['bestStreak'] as num?)?.toInt() ?? bestStreak;
    }
  }

  Future<void> nextSoloQuestion() async {
    if (!isCurrentAnswered) return;
    if (currentIndex + 1 < questions.length) {
      currentIndex++;
      final nextQ = questions[currentIndex];
      if (questions.indexWhere((x) => x.id == nextQ.id) < currentIndex) {
        gradedResults.remove(nextQ.id);
        revealed.remove(nextQ.id);
        pickedOpt.remove(nextQ.id);
      }
      _notify();
      if (currentIndex >= questions.length - 3 && hasMore && !loadingMore) {
        await loadMore();
      }
    } else if (hasMore && !loadingMore) {
      await loadMore();
      if (currentIndex + 1 < questions.length) {
        currentIndex++;
        _notify();
      }
    }
  }

  void prevSoloQuestion() {
    if (currentIndex > 0) {
      currentIndex--;
      _notify();
    }
  }

  void setPickedPdf(String name, Uint8List bytes) {
    if (bytes.length > 6 * 1024 * 1024) {
      onMessage('حجم الملزمة كبير (الحد الأقصى 6 ميغابايت)', isError: true);
      return;
    }
    pdfName = name;
    pdfBase64 = base64Encode(bytes);
    _notify();
  }

  Future<void> load() async {
    loading = true;
    currentIndex = 0;
    _notify();
    try {
      final res = await _repository.qaBank(
        subject: selectedSubject == 'الكل' ? null : selectedSubject,
        chapter: selectedChapter == 'الكل' ? null : selectedChapter,
        query: search.isEmpty ? null : search,
        offset: 0,
        limit: soloMode ? 15 : 40,
        paged: true,
      );
      if (_disposed) return;
      await _srs.ensureLoaded();
      final loadedList = ((res['questions'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => BankQuestionModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      questions = _srs.prioritize(loadedList, dueOnly: srsDueOnly);
      _applyMeta(res);
      loading = false;
      _notify();
    } catch (e) {
      if (_disposed) return;
      loading = false;
      _notify();
      onMessage(e.toString(), isError: true);
    }
  }

  Future<void> loadMore() async {
    if (!hasMore || loadingMore) return;
    loadingMore = true;
    _notify();
    try {
      final res = await _repository.qaBank(
        subject: selectedSubject == 'الكل' ? null : selectedSubject,
        chapter: selectedChapter == 'الكل' ? null : selectedChapter,
        query: search.isEmpty ? null : search,
        offset: questions.length,
        limit: soloMode ? 15 : 40,
        paged: true,
      );
      if (_disposed) return;
      final more = ((res['questions'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => BankQuestionModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      final existingIds = questions.map((q) => q.id).toSet();
      questions.addAll(more.where((q) => !existingIds.contains(q.id)));
      _applyMeta(res);
      loadingMore = false;
      _notify();
    } catch (e) {
      if (_disposed) return;
      loadingMore = false;
      _notify();
    }
  }

  void _applyMeta(Map<String, dynamic> res) {
    final rawCounts = res['countsBySubject'];
    if (rawCounts is Map) {
      countsBySubject = rawCounts.map(
        (k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0),
      );
    }
    if (res['chapters'] is List) {
      serverChapters =
          (res['chapters'] as List).map((e) => e.toString()).toList();
    }
    if (res['maxPerSubject'] is num) {
      maxPerSubject = (res['maxPerSubject'] as num).toInt();
    }
    totalFiltered = (res['totalFiltered'] as num?)?.toInt() ?? questions.length;
    hasMore = res['hasMore'] == true;
  }

  Future<bool> extractBooklet({
    required String chapter,
    required String text,
  }) async {
    if (pdfBase64 == null && text.trim().isEmpty) {
      onMessage('ارفع ملف الملزمة (PDF) أو الصق نصها أولاً', isError: true);
      return false;
    }
    if (remainingForSubject(uploadSubject) <= 0) {
      onMessage('وصلت مادة $uploadSubject للحد الأقصى ($maxPerSubject سؤال)',
          isError: true);
      return false;
    }
    extracting = true;
    _notify();
    try {
      final res = await _repository.generateFromBooklet({
        'subject': uploadSubject,
        'chapter': chapter.trim().isEmpty ? 'عام' : chapter.trim(),
        'count': extractCount,
        'saveToBank': true,
        if (pdfBase64 != null) 'pdfBase64': pdfBase64,
        if (text.trim().isNotEmpty) 'text': text.trim(),
      });
      if (_disposed) return false;
      final qs = (res['questions'] as List?) ?? [];
      final saved = (res['savedCount'] as num?)?.toInt() ?? qs.length;
      pdfBase64 = null;
      pdfName = null;
      onMessage(
          'تم استخراج وحفظ $saved سؤال وجواب من الملزمة في بنك $uploadSubject! 🎉');
      await load();
      return true;
    } catch (e) {
      if (!_disposed) onMessage(e.toString(), isError: true);
      return false;
    } finally {
      if (!_disposed) {
        extracting = false;
        _notify();
      }
    }
  }

  Future<bool> addQuestion(Map<String, dynamic> payload) async {
    mutating = true;
    _notify();
    try {
      await _repository.addBankQuestion(payload);
      if (_disposed) return false;
      onMessage('تمت إضافة السؤال إلى البنك بنجاح ✓');
      await load();
      return true;
    } catch (e) {
      if (!_disposed) onMessage(e.toString(), isError: true);
      return false;
    } finally {
      if (!_disposed) {
        mutating = false;
        _notify();
      }
    }
  }

  Future<bool> updateQuestion(Map<String, dynamic> payload) async {
    mutating = true;
    _notify();
    try {
      await _repository.updateBankQuestion(payload);
      if (_disposed) return false;
      onMessage('تم تعديل السؤال بنجاح ✓');
      await load();
      return true;
    } catch (e) {
      if (!_disposed) onMessage(e.toString(), isError: true);
      return false;
    } finally {
      if (!_disposed) {
        mutating = false;
        _notify();
      }
    }
  }

  Future<bool> deleteQuestion(String id) async {
    mutating = true;
    _notify();
    try {
      await _repository.deleteBankQuestion(id);
      if (_disposed) return false;
      onMessage('تم حذف السؤال من البنك ✓');
      await load();
      return true;
    } catch (e) {
      if (!_disposed) onMessage(e.toString(), isError: true);
      return false;
    } finally {
      if (!_disposed) {
        mutating = false;
        _notify();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
