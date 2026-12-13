import 'dart:convert';

import '../core/storage/prefs_storage.dart';
import '../core/utils/app_log.dart';
import '../models/quiz_model.dart';

class SrsCardState {
  final int level;
  final int nextReviewAt;
  final int wrongCount;
  final int lastAt;

  const SrsCardState({
    required this.level,
    required this.nextReviewAt,
    required this.wrongCount,
    required this.lastAt,
  });

  factory SrsCardState.fromJson(Map<String, dynamic> j) => SrsCardState(
        level: (j['l'] as num?)?.toInt() ?? 0,
        nextReviewAt: (j['n'] as num?)?.toInt() ?? 0,
        wrongCount: (j['w'] as num?)?.toInt() ?? 0,
        lastAt: (j['a'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'l': level,
        'n': nextReviewAt,
        'w': wrongCount,
        'a': lastAt,
      };
}

class SrsService {
  static const String _storageKey = 'srs_v1_cards';
  static const List<int> _intervalsMs = [
    2 * 60 * 1000, // Level 0 (wrong): 2 minutes
    24 * 60 * 60 * 1000, // Level 1: 1 day
    3 * 24 * 60 * 60 * 1000, // Level 2: 3 days
    7 * 24 * 60 * 60 * 1000, // Level 3: 7 days
    14 * 24 * 60 * 60 * 1000, // Level 4: 14 days
  ];

  final Map<String, SrsCardState> _cards = {};
  Future<void>? _loadFuture;

  Future<void> ensureLoaded() => _loadFuture ??= _doLoad();

  Future<void> _doLoad() async {
    try {
      await PrefsStorage.init();
      final raw = PrefsStorage.getString(_storageKey);
      if (raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          decoded.forEach((k, v) {
            if (v is Map) {
              _cards[k.toString()] =
                  SrsCardState.fromJson(Map<String, dynamic>.from(v));
            }
          });
        }
      }
    } catch (e, st) {
      _loadFuture = null;
      AppLog.error('srs_service', e, st);
    }
  }

  Future<void> _save() async {
    try {
      final map = _cards.map((k, v) => MapEntry(k, v.toJson()));
      await PrefsStorage.setString(_storageKey, jsonEncode(map));
    } catch (e, st) {
      AppLog.error('srs_service', e, st);
    }
  }

  Future<SrsCardState> recordAttempt(String qId, bool correct) async {
    await ensureLoaded();
    final now = DateTime.now().millisecondsSinceEpoch;
    final prev = _cards[qId];
    final nextLevel =
        correct ? ((prev?.level ?? 0) + 1).clamp(1, _intervalsMs.length - 1) : 0;
    final wrongCount = (prev?.wrongCount ?? 0) + (correct ? 0 : 1);
    final interval = _intervalsMs[nextLevel];
    final state = SrsCardState(
      level: nextLevel,
      nextReviewAt: now + interval,
      wrongCount: wrongCount,
      lastAt: now,
    );
    _cards[qId] = state;
    await _save();
    return state;
  }

  bool isDue(String qId, [int? nowMs]) {
    final c = _cards[qId];
    if (c == null) return false;
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    return c.nextReviewAt <= now || c.level == 0;
  }

  int wrongCountFor(String qId) => _cards[qId]?.wrongCount ?? 0;

  int dueCount(Iterable<BankQuestionModel> questions) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return questions.where((q) => isDue(q.id, now)).length;
  }

  List<BankQuestionModel> prioritize(
    List<BankQuestionModel> list, {
    bool dueOnly = false,
  }) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final due = <BankQuestionModel>[];
    final unseen = <BankQuestionModel>[];
    final mastered = <BankQuestionModel>[];
    for (final q in list) {
      final st = _cards[q.id];
      if (st == null) {
        unseen.add(q);
      } else if (st.nextReviewAt <= now || st.level == 0) {
        due.add(q);
      } else {
        mastered.add(q);
      }
    }
    due.sort((a, b) =>
        (_cards[b.id]?.wrongCount ?? 0).compareTo(_cards[a.id]?.wrongCount ?? 0));
    if (dueOnly) return due;
    return [...due, ...unseen, ...mastered];
  }
}
