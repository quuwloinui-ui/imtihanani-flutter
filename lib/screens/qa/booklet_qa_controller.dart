import 'dart:convert';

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
  bool selfQuizMode = false;
  List<BankQuestionModel> questions = [];
  final Map<String, bool> revealed = {};
  final Map<String, int> pickedOpt = {};

  String uploadSubject = AppConstants.iraqi6thSubjects.first;
  int extractCount = 20;
  String? pdfName;
  String? pdfBase64;
  bool extracting = false;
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
    _notify();
    try {
      final res = await _repository.qaBank(
        subject: selectedSubject == 'الكل' ? null : selectedSubject,
      );
      if (_disposed) return;
      questions = ((res['questions'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => BankQuestionModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      loading = false;
      _notify();
    } catch (e) {
      if (_disposed) return;
      loading = false;
      _notify();
      onMessage(e.toString(), isError: true);
    }
  }

  Future<bool> extractBooklet({
    required String chapter,
    required String text,
  }) async {
    if (pdfBase64 == null && text.trim().isEmpty) {
      onMessage('ارفع ملف الملزمة (PDF) أو الصق نصها أولاً', isError: true);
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
      pdfBase64 = null;
      pdfName = null;
      onMessage(
          'تم استخراج ${qs.length} سؤال وجواب من الملزمة وتعميمها للطلاب! 🎉');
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

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
