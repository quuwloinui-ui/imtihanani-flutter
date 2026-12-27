import 'package:imtihanani/core/utils/app_log.dart';

import 'dart:convert';

import '../data/subject_notes_2027.dart';
import 'prefs_storage.dart';

class NoteReviewState {
  final String noteId;
  final String level; // 'hard' | 'medium' | 'mastered'
  final int nextDueMs;

  const NoteReviewState({
    required this.noteId,
    required this.level,
    required this.nextDueMs,
  });

  Map<String, dynamic> toJson() => {
    'noteId': noteId,
    'level': level,
    'nextDueMs': nextDueMs,
  };

  factory NoteReviewState.fromJson(Map<String, dynamic> m) => NoteReviewState(
    noteId: (m['noteId'] ?? '').toString(),
    level: (m['level'] ?? 'medium').toString(),
    nextDueMs: (m['nextDueMs'] as num?)?.toInt() ?? 0,
  );
}

class NotesSpacedRepetitionService {
  static const String _storageKey = 'notes_sr_v1';

  static Map<String, NoteReviewState> loadMap() {
    final raw = PrefsStorage.getString(_storageKey);
    if (raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final out = <String, NoteReviewState>{};
        decoded.forEach((k, v) {
          if (v is Map) {
            out[k.toString()] = NoteReviewState.fromJson(
              Map<String, dynamic>.from(v),
            );
          }
        });
        return out;
      }
    } catch (error, stack) {
      AppLog.error('notes_sr_service', error, stack);
    }
    return {};
  }

  static Future<void> _writeLock = Future.value();

  static Future<void> rateNote(String noteId, String level) {
    final op = _writeLock.then((_) async {
      await PrefsStorage.init();
      final map = loadMap();
      final days = switch (level) {
        'hard' => 1,
        'medium' => 3,
        _ => 7,
      };
      final nextDue = DateTime.now()
          .add(Duration(days: days))
          .millisecondsSinceEpoch;
      map[noteId] = NoteReviewState(
        noteId: noteId,
        level: level,
        nextDueMs: nextDue,
      );
      final jsonMap = <String, dynamic>{};
      map.forEach((k, v) => jsonMap[k] = v.toJson());
      await PrefsStorage.setString(_storageKey, jsonEncode(jsonMap));
    });
    _writeLock = op.then((_) {}, onError: (_) {});
    return op;
  }

  static List<SubjectNoteItem> dueNotes({String? subject}) {
    final map = loadMap();
    final now = DateTime.now().millisecondsSinceEpoch;
    return kSubjectNotes2027.where((n) {
      if (subject != null && subject != 'الكل' && n.subject != subject) {
        return false;
      }
      final st = map[n.id];
      if (st == null) return false;
      return st.nextDueMs <= now;
    }).toList();
  }
}
