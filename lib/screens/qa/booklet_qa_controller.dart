import 'package:imtihanani/core/utils/app_log.dart';

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../core/constants/app_constants.dart';
import '../../core/data/local_bank_exporter.dart';
import '../../models/quiz_model.dart';
import '../../repositories/quiz_repository.dart';
import '../../services/srs_service.dart';

class BookletQaController extends ChangeNotifier {
  BookletQaController({required this.onMessage, QuizRepository? repository})
    : _repository = repository ?? QuizRepository.instance;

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
  Uint8List? pdfBytes;
  String? uploadProgressText;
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

  void selectSubjectAndChapter(String subject, String chapter) {
    selectedSubject = subject;
    selectedChapter = chapter;
    load();
  }

  Map<String, int> chaptersWithCountsFor(String subject) {
    final map = LocalBankExporter.chapterCountsForSubject(subject);
    if (map.isNotEmpty) return map;
    final out = <String, int>{};
    for (final q in questions) {
      if (q.subject == subject && q.chapter.trim().isNotEmpty) {
        final ch = q.chapter.trim();
        out[ch] = (out[ch] ?? 0) + 1;
      }
    }
    return out;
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
    if (LocalBankExporter.isLocalQuestionId(q.id)) {
      _applyGradeResult(
        q.id,
        LocalBankExporter.gradeLocalBankAnswer(q, choice: optionIndex),
      );
      _notify();
      return;
    }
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

  Future<void> submitSoloTrueFalse(
    BankQuestionModel q, {
    required bool pickedTrue,
    required bool statementIsTrue,
    required String statementText,
  }) async {
    if (checking || isQuestionAnswered(q.id)) return;
    final ok = pickedTrue == statementIsTrue;
    final realAns = q.modelAnswer.trim().isNotEmpty
        ? q.modelAnswer.trim()
        : (q.correctIndex >= 0 && q.correctIndex < q.options.length
              ? q.options[q.correctIndex]
              : statementText);
    final feedback = ok
        ? 'إجابة صحيحة! ${statementIsTrue ? "العبارة مطابقة للمنهج" : "العبارة المعروضة كانت خاطئة"} — الجواب النموذجي: $realAns'
        : 'إجابة خاطئة. ${statementIsTrue ? "العبارة المعروضة صحيحة" : "العبارة المعروضة خاطئة"} — الجواب النموذجي: $realAns';
    _applyGradeResult(q.id, {
      'correct': ok,
      'score': ok ? q.points : 0,
      'feedback': feedback,
      'correctIndex': q.correctIndex,
    });
    _notify();
  }

  Future<void> submitSoloWritten(BankQuestionModel q, String answer) async {
    final trimmed = answer.trim();
    if (trimmed.isEmpty) {
      onMessage('اكتب إجابتك أولاً', isError: true);
      return;
    }
    if (checking || isQuestionAnswered(q.id)) return;
    if (LocalBankExporter.isLocalQuestionId(q.id) ||
        q.modelAnswer.trim().isNotEmpty) {
      _applyGradeResult(
        q.id,
        LocalBankExporter.gradeLocalBankAnswer(q, writtenAnswer: trimmed),
      );
      _notify();
      return;
    }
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
    if (LocalBankExporter.isLocalQuestionId(q.id) ||
        q.modelAnswer.trim().isNotEmpty) {
      _applyGradeResult(
        q.id,
        LocalBankExporter.gradeLocalBankAnswer(q, giveUp: true),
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
        final insertAt = (idx + 3 < questions.length)
            ? idx + 3
            : questions.length;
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

  Future<void> submitFlashcardRating(BankQuestionModel q, int rating) async {
    // rating: 4 = سهل, 3 = جيد, 2 = صعب, 1 = مرة ثانية
    if (checking || isQuestionAnswered(q.id)) return;
    final isOk = rating >= 3;
    final shownAns = q.modelAnswer.trim().isNotEmpty
        ? q.modelAnswer.trim()
        : (q.options.isNotEmpty &&
                  q.correctIndex >= 0 &&
                  q.correctIndex < q.options.length
              ? q.options[q.correctIndex]
              : 'تمت المراجعة');
    final pts = rating == 4
        ? q.points
        : (rating == 3 ? (q.points * 0.8).round() : 0);
    _applyGradeResult(q.id, {
      'correct': isOk,
      'score': pts,
      'feedback': shownAns,
      'correctIndex': q.correctIndex,
      'flashcardRating': rating,
    });
    _notify();
    if (currentIndex + 1 < questions.length || hasMore) {
      await nextSoloQuestion();
    }
  }

  void overrideSoloResult(BankQuestionModel q, {required bool markCorrect}) {
    final prev = gradedResults[q.id];
    if (prev == null) return;
    final wasOk = prev['correct'] == true;
    if (wasOk == markCorrect) return;
    _srs.recordAttempt(q.id, markCorrect);
    if (!markCorrect && soloMode) {
      final idx = questions.indexWhere((x) => x.id == q.id);
      if (idx >= 0) {
        final copy = questions[idx];
        final insertAt = (idx + 3 < questions.length)
            ? idx + 3
            : questions.length;
        if (!questions.sublist(idx + 1).any((x) => x.id == q.id)) {
          questions.insert(insertAt, copy);
        }
      }
    }
    if (markCorrect) {
      sessionCorrect++;
      streak++;
      if (streak > bestStreak) bestStreak = streak;
    } else {
      if (sessionCorrect > 0) sessionCorrect--;
      streak = 0;
    }
    gradedResults[q.id] = {
      ...prev,
      'correct': markCorrect,
      'score': markCorrect ? q.points : 0,
      'selfVerified': true,
    };
    _notify();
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
    if (bytes.length > 500 * 1024 * 1024) {
      onMessage('الحد الأقصى لحجم الملزمة 500 ميجابايت', isError: true);
      return;
    }
    pdfName = name;
    pdfBytes = bytes;
    _notify();
  }

  Future<void> load() async {
    loading = true;
    currentIndex = 0;
    _notify();
    Map<String, dynamic> res = {};
    try {
      res = await _repository.qaBank(
        subject: selectedSubject == 'الكل' ? null : selectedSubject,
        chapter: selectedChapter == 'الكل' ? null : selectedChapter,
        query: search.isEmpty ? null : search,
        offset: 0,
        limit: soloMode ? 15 : 40,
        paged: true,
      );
    } catch (_) {
      res = {};
    }
    if (_disposed) return;
    await _srs.ensureLoaded();
    final cloudList = ((res['questions'] as List?) ?? [])
        .whereType<Map>()
        .map((e) => BankQuestionModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    final existingTexts = cloudList.map((q) => q.text.trim()).toSet();
    final localList = LocalBankExporter.filterBankQuestions(
      subject: selectedSubject,
      chapter: selectedChapter,
      query: search,
    ).where((q) => !existingTexts.contains(q.text.trim())).toList();
    final combined = [...cloudList, ...localList];
    questions = _srs.prioritize(combined, dueOnly: srsDueOnly);
    _applyMeta(res);
    final localCounts = LocalBankExporter.countsBySubject();
    for (final entry in localCounts.entries) {
      countsBySubject[entry.key] =
          (countsBySubject[entry.key] ?? 0) + entry.value;
    }
    final localChapters = LocalBankExporter.chaptersForSubject(
      selectedSubject == 'الكل' ? null : selectedSubject,
    );
    final mergedChapters = <String>{...serverChapters, ...localChapters};
    serverChapters = mergedChapters.toList();
    totalFiltered = questions.length;
    loading = false;
    _notify();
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
      serverChapters = (res['chapters'] as List)
          .map((e) => e.toString())
          .toList();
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
    if (pdfBytes == null && text.trim().isEmpty) {
      onMessage('ارفع ملف الملزمة (PDF) أو الصق نصها أولاً', isError: true);
      return false;
    }
    if (remainingForSubject(uploadSubject) <= 0) {
      onMessage(
        'وصلت مادة $uploadSubject للحد الأقصى ($maxPerSubject سؤال)',
        isError: true,
      );
      return false;
    }
    extracting = true;
    uploadProgressText = null;
    _notify();
    try {
      int totalSaved = 0;

      if (pdfBytes != null) {
        const maxChunkBytes = 1800 * 1024; // ~1.8 MB per Worker request
        final totalLen = pdfBytes!.length;
        if (totalLen <= maxChunkBytes) {
          uploadProgressText =
              'جارٍ تحليل الملزمة وتقسيمها إلى فصول والأنماط الأربعة…';
          _notify();
          final res = await _repository.generateFromBooklet({
            'subject': uploadSubject,
            'chapter': chapter.trim().isEmpty ? 'تلقائي' : chapter.trim(),
            'count': extractCount,
            'saveToBank': true,
            'autoSplit': true,
            'pdfBase64': base64Encode(pdfBytes!),
            if (text.trim().isNotEmpty) 'text': text.trim(),
          });
          totalSaved +=
              (res['savedCount'] as num?)?.toInt() ??
              ((res['questions'] as List?)?.length ?? 0);
        } else {
          // للملازم الكبيرة (مثل 300-400 ميغا): نقسم الملف على دفعات موزعة بالتساوي على فصول الملزمة
          final batchCount = math.min(8, (totalLen / maxChunkBytes).ceil());
          final perBatchCount = math.max(8, (extractCount / batchCount).ceil());
          final step = totalLen > batchCount * maxChunkBytes
              ? ((totalLen - maxChunkBytes) / (batchCount - 1)).floor()
              : maxChunkBytes;

          for (int i = 0; i < batchCount; i++) {
            if (_disposed) return false;
            final start = (i * step).clamp(0, totalLen - 1);
            final end = math.min(start + maxChunkBytes, totalLen);
            final slice = pdfBytes!.sublist(start, end);
            uploadProgressText =
                'جاري معالجة الجزء ${i + 1} من $batchCount وتوزيع الفصول والأنماط الأربعة…';
            _notify();
            try {
              final res = await _repository.generateFromBooklet({
                'subject': uploadSubject,
                'chapter': chapter.trim().isEmpty ? 'تلقائي' : chapter.trim(),
                'count': perBatchCount,
                'saveToBank': true,
                'autoSplit': true,
                'pdfBase64': base64Encode(slice),
              });
              totalSaved +=
                  (res['savedCount'] as num?)?.toInt() ??
                  ((res['questions'] as List?)?.length ?? 0);
            } catch (error, stack) {
              AppLog.error('booklet_qa_controller', error, stack);
            }
          }
        }
      } else {
        final rawText = text.trim();
        const chunkChars = 12000;
        final chunks = <String>[];
        for (int i = 0; i < rawText.length; i += chunkChars) {
          chunks.add(
            rawText.substring(i, math.min(i + chunkChars, rawText.length)),
          );
          if (chunks.length >= 8) break;
        }
        final perChunkCount = math.max(
          6,
          (extractCount / chunks.length).ceil(),
        );
        for (int i = 0; i < chunks.length; i++) {
          if (_disposed) return false;
          uploadProgressText =
              'جاري تحليل القسم ${i + 1} من ${chunks.length} وتصنيف المواضيع…';
          _notify();
          final res = await _repository.generateFromBooklet({
            'subject': uploadSubject,
            'chapter': chapter.trim().isEmpty ? 'تلقائي' : chapter.trim(),
            'count': perChunkCount,
            'saveToBank': true,
            'autoSplit': true,
            'text': chunks[i],
          });
          totalSaved +=
              (res['savedCount'] as num?)?.toInt() ??
              ((res['questions'] as List?)?.length ?? 0);
        }
      }

      if (_disposed) return false;
      pdfBytes = null;
      pdfName = null;
      uploadProgressText = null;
      onMessage(
        'تم استخراج وحفظ $totalSaved سؤال (بالأنماط الأربعة والفصول) في بنك $uploadSubject! 🎉',
      );
      await load();
      return true;
    } catch (e) {
      if (!_disposed) onMessage(e.toString(), isError: true);
      return false;
    } finally {
      if (!_disposed) {
        extracting = false;
        uploadProgressText = null;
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
    // حذف فوري من الحالة المحلية حتى لا يرجع السؤال أبداً في الواجهة
    final removedIdx = questions.indexWhere((q) => q.id == id);
    final removedItem = removedIdx >= 0 ? questions[removedIdx] : null;
    if (removedIdx >= 0) {
      questions.removeWhere((q) => q.id == id);
      if (removedItem != null &&
          countsBySubject.containsKey(removedItem.subject)) {
        countsBySubject[removedItem.subject] = math.max(
          0,
          (countsBySubject[removedItem.subject] ?? 1) - 1,
        );
      }
      if (totalFiltered > 0) totalFiltered--;
      if (currentIndex >= questions.length && questions.isNotEmpty) {
        currentIndex = questions.length - 1;
      } else if (questions.isEmpty) {
        currentIndex = 0;
      }
      revealed.remove(id);
      pickedOpt.remove(id);
      gradedResults.remove(id);
    }
    _notify();

    try {
      await _repository.deleteBankQuestion(id);
      if (_disposed) return false;
      onMessage('تم حذف السؤال نهائياً من البنك ✓');
      return true;
    } catch (e) {
      if (!_disposed) {
        onMessage('تعذّر حذف السؤال: $e', isError: true);
        await load();
      }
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
