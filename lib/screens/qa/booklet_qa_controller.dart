import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../core/constants/app_constants.dart';
import '../../models/quiz_model.dart';
import '../../repositories/quiz_repository.dart';

class BookletQaController extends ChangeNotifier {
  BookletQaController({
    required this.onMessage,
    QuizRepository? repository,
  }) : _repository = repository ?? QuizRepository.instance;

  final void Function(String message, {bool isError}) onMessage;
  final QuizRepository _repository;

  String selectedSubject = 'الكل';
  String search = '';
  bool loading = true;
  bool loadingMore = false;
  bool hasMore = false;
  int page = 1;
  int totalCount = 0;
  bool selfQuizMode = false;
  List<BankQuestionModel> questions = [];
  final Map<String, bool> revealed = {};
  final Map<String, int> pickedOpt = {};

  String uploadSubject = AppConstants.iraqi6thSubjects.first;
  int extractCount = 20;
  String? pdfName;
  String? pdfBase64;
  bool extracting = false;
  String extractProgress = '';
  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  List<BankQuestionModel> get filteredQuestions {
    if (search.isEmpty) return questions;
    final s = search.toLowerCase();
    return questions
        .where((q) =>
            q.text.toLowerCase().contains(s) ||
            q.chapter.toLowerCase().contains(s) ||
            q.modelAnswer.toLowerCase().contains(s))
        .toList();
  }

  void setSearch(String value) {
    search = value.trim();
    _notify();
  }

  void setSelfQuizMode(bool value) {
    selfQuizMode = value;
    _notify();
  }

  void setSubject(String subject) {
    selectedSubject = subject;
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
    page = 1;
    _notify();
    try {
      final res = await _repository.qaBank(
        subject: selectedSubject == 'الكل' ? null : selectedSubject,
        page: 1,
        limit: 40,
      );
      if (_disposed) return;
      questions = ((res['questions'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => BankQuestionModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      totalCount = (res['total'] as num?)?.toInt() ?? questions.length;
      hasMore = res['hasMore'] == true;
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
    if (loadingMore || !hasMore) return;
    loadingMore = true;
    _notify();
    try {
      final nextPage = page + 1;
      final res = await _repository.qaBank(
        subject: selectedSubject == 'الكل' ? null : selectedSubject,
        page: nextPage,
        limit: 40,
      );
      if (_disposed) return;
      final more = ((res['questions'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => BankQuestionModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      questions.addAll(more);
      page = nextPage;
      totalCount = (res['total'] as num?)?.toInt() ?? questions.length;
      hasMore = res['hasMore'] == true;
    } catch (e) {
      if (!_disposed) onMessage(e.toString(), isError: true);
    } finally {
      if (!_disposed) {
        loadingMore = false;
        _notify();
      }
    }
  }

  Future<bool> extractBooklet({
    required String chapter,
    required String text,
  }) async {
    final cleanText = text.trim();
    if (pdfBase64 == null && cleanText.isEmpty) {
      onMessage('ارفع ملف الملزمة (PDF) أو الصق نصها أولاً', isError: true);
      return false;
    }
    extracting = true;
    extractProgress = '';
    _notify();

    const batchSize = 50;
    final totalBatches = max(1, (extractCount / batchSize).ceil());
    int totalSaved = 0;

    try {
      for (int i = 0; i < totalBatches; i++) {
        if (_disposed) return false;
        final remaining = extractCount - (i * batchSize);
        final currentCount = min(batchSize, remaining);
        extractProgress = totalBatches > 1
            ? 'دفعة ${i + 1} من $totalBatches ($totalSaved سؤال محفوظ)…'
            : 'جارٍ الاستخراج والتعميم…';
        _notify();

        String batchText = cleanText;
        if (cleanText.isNotEmpty && totalBatches > 1) {
          final sliceLen = max(1, (cleanText.length / totalBatches).ceil());
          final start = min(cleanText.length, i * sliceLen);
          final end = min(cleanText.length, (i + 1) * sliceLen);
          batchText = cleanText.substring(start, end);
          if (batchText.isEmpty) batchText = cleanText;
        }

        final res = await _repository.generateFromBooklet({
          'subject': uploadSubject,
          'chapter': chapter.trim().isEmpty ? 'عام' : chapter.trim(),
          'count': currentCount,
          'partIndex': i,
          'totalParts': totalBatches,
          'saveToBank': true,
          if (pdfBase64 != null) 'pdfBase64': pdfBase64,
          if (batchText.isNotEmpty) 'text': batchText,
        });
        if (_disposed) return false;
        final qs = (res['questions'] as List?) ?? [];
        final saved = (res['savedCount'] as num?)?.toInt() ?? qs.length;
        totalSaved += saved;
        if (saved == 0 && qs.isEmpty) break;
      }

      pdfBase64 = null;
      pdfName = null;
      extractProgress = '';
      onMessage(
          'تم استخراج وحفظ $totalSaved سؤال وجواب من الملزمة بشكل اقتصادي! 🎉');
      await load();
      return true;
    } catch (e) {
      if (!_disposed) onMessage(e.toString(), isError: true);
      return false;
    } finally {
      if (!_disposed) {
        extracting = false;
        extractProgress = '';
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
