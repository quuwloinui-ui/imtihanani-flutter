import 'package:imtihanani/core/utils/app_log.dart';

import 'dart:convert';

import 'achievements_service.dart';
import 'prefs_storage.dart';

class MistakeItem {
  final String id;
  final String subject;
  final String chapter;
  final String question;
  final String modelAnswer;
  final String userAnswer;
  final int streak; // يحذف تلقائياً عند الوصول إلى 2 إجابات صحيحة متتالية
  final int updatedAtMs;

  const MistakeItem({
    required this.id,
    required this.subject,
    required this.chapter,
    required this.question,
    required this.modelAnswer,
    required this.userAnswer,
    this.streak = 0,
    required this.updatedAtMs,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'subject': subject,
    'chapter': chapter,
    'question': question,
    'modelAnswer': modelAnswer,
    'userAnswer': userAnswer,
    'streak': streak,
    'updatedAtMs': updatedAtMs,
  };

  factory MistakeItem.fromJson(Map<String, dynamic> m) => MistakeItem(
    id: (m['id'] ?? '').toString(),
    subject: (m['subject'] ?? '').toString(),
    chapter: (m['chapter'] ?? '').toString(),
    question: (m['question'] ?? '').toString(),
    modelAnswer: (m['modelAnswer'] ?? '').toString(),
    userAnswer: (m['userAnswer'] ?? '').toString(),
    streak: (m['streak'] as num?)?.toInt() ?? 0,
    updatedAtMs: (m['updatedAtMs'] as num?)?.toInt() ?? 0,
  );
}

class MistakeNotebookService {
  static String? _account;
  static String get _storageKey => 'mistakes_v2_${_account ?? "guest"}';
  static void bindAccount(String? code) {
    _account = code;
  }

  static String get account => _account ?? 'guest';

  static List<MistakeItem> loadAll() {
    final raw = PrefsStorage.getString(_storageKey);
    if (raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => MistakeItem.fromJson(Map<String, dynamic>.from(e)))
            .toList()
          ..sort((a, b) => b.updatedAtMs.compareTo(a.updatedAtMs));
      }
    } catch (error, stack) {
      AppLog.error('mistake_notebook_service', error, stack);
    }
    return [];
  }

  static Future<void> _saveAll(List<MistakeItem> items) async {
    await PrefsStorage.setString(
      _storageKey,
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }

  static Future<void> _lock = Future.value();

  static Future<void> _synchronized(Future<void> Function() fn) {
    final owner = account;
    final next = _lock.then((_) async {
      await PrefsStorage.init();
      if (account == owner) await fn();
    });
    _lock = next.then((_) {}, onError: (_) {});
    return next;
  }

  static String _stableId(String text) {
    var hash = 0x811c9dc5;
    for (final unit in text.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash.toRadixString(16);
  }

  static Future<void> recordMistake({
    required String subject,
    required String chapter,
    required String question,
    required String modelAnswer,
    required String userAnswer,
  }) => _synchronized(() async {
    final qTrim = question.trim();
    if (qTrim.isEmpty) return;
    final items = loadAll();
    final id = _stableId(jsonEncode([subject, chapter, qTrim]));
    final idx = items.indexWhere(
      (e) => e.id == id && e.question.trim() == qTrim,
    );
    final now = DateTime.now().millisecondsSinceEpoch;
    final entry = MistakeItem(
      id: id,
      subject: subject,
      chapter: chapter,
      question: qTrim,
      modelAnswer: modelAnswer,
      userAnswer: userAnswer.trim(),
      streak: 0,
      updatedAtMs: now,
    );
    if (idx >= 0) {
      items[idx] = entry;
    } else {
      items.insert(0, entry);
    }
    await _saveAll(items);
  });

  static Future<void> recordCorrect(
    String question, {
    String? subject,
    String? chapter,
  }) => _synchronized(() async {
    final qTrim = question.trim();
    final items = loadAll();
    final idx = items.indexWhere(
      (e) =>
          e.question.trim() == qTrim &&
          (subject == null || subject == e.subject) &&
          (chapter == null || chapter == e.chapter),
    );
    if (idx < 0) return;
    final cur = items[idx];
    final nextStreak = cur.streak + 1;
    if (nextStreak >= 2) {
      items.removeAt(idx);
      await _saveAll(items);
      await AchievementsService.incrementMetric('mistakes_cleared');
      return;
    } else {
      items[idx] = MistakeItem(
        id: cur.id,
        subject: cur.subject,
        chapter: cur.chapter,
        question: cur.question,
        modelAnswer: cur.modelAnswer,
        userAnswer: cur.userAnswer,
        streak: nextStreak,
        updatedAtMs: DateTime.now().millisecondsSinceEpoch,
      );
    }
    await _saveAll(items);
  });

  static Future<void> removeById(String id) => _synchronized(() async {
    final items = loadAll()..removeWhere((e) => e.id == id);
    await _saveAll(items);
  });
}
