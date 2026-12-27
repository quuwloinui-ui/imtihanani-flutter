import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class MinisterialQaItem {
  final String subject;
  final String chapter;
  final String topic;
  final String year;
  final String round;
  final String question;
  final String answer;
  final int? originalIndex;
  final bool needsEducationalReview;

  const MinisterialQaItem({
    required this.subject,
    required this.chapter,
    this.topic = 'عام',
    required this.year,
    required this.round,
    required this.question,
    required this.answer,
    this.originalIndex,
    this.needsEducationalReview = false,
  });

  factory MinisterialQaItem.fromJson(Map<String, dynamic> json) {
    return MinisterialQaItem(
      originalIndex: json['originalIndex'] as int?,
      needsEducationalReview: json['needsEducationalReview'] == true,
      subject: (json['subject'] ?? '').toString(),
      chapter: (json['chapter'] ?? '').toString(),
      topic: (json['topic'] ?? 'عام').toString(),
      year: (json['year'] ?? '').toString(),
      round: (json['round'] ?? '').toString(),
      question: (json['question'] ?? '').toString(),
      answer: (json['answer'] ?? '').toString(),
    );
  }

  static List<String> chaptersFor(String subject,
      [List<MinisterialQaItem>? extra]) {
    final all = [...?extra, ...kMinisterialQuestions2027];
    final set = <String>{};
    for (final q in all) {
      if (subject == 'الكل' || q.subject == subject) {
        if (q.chapter.trim().isNotEmpty) set.add(q.chapter.trim());
      }
    }
    return set.toList();
  }

  static List<String> topicsFor(String subject, String chapter,
      [List<MinisterialQaItem>? extra]) {
    final all = [...?extra, ...kMinisterialQuestions2027];
    final set = <String>{};
    for (final q in all) {
      if ((subject == 'الكل' || q.subject == subject) &&
          (chapter == 'الكل' || q.chapter == chapter)) {
        if (q.topic.trim().isNotEmpty) set.add(q.topic.trim());
      }
    }
    return set.toList();
  }
}

const List<String> kMinisterialYears = [
  'الكل',
  '2026',
  '2025',
  '2024',
  '2023',
  '2022',
  '2021',
  '2020',
  '2019',
  '2018',
  '2017',
  '2016',
  '2015',
];

const List<String> kMinisterialRounds = [
  'الكل',
  'الدور الأول',
  'الدور الثاني',
  'الدور الثالث',
  'التمهيدي',
];

List<MinisterialQaItem> _cachedQuestions = const [];
Future<List<MinisterialQaItem>>? _loadFuture;

List<MinisterialQaItem> get kMinisterialQuestions2027 => _cachedQuestions;

bool get isMinisterialQuestionsLoaded => _cachedQuestions.isNotEmpty;

List<MinisterialQaItem> _parseMinisterialJson(String raw) {
  final decoded = jsonDecode(raw) as List<dynamic>;
  return decoded
      .whereType<Map<String, dynamic>>()
      .map(MinisterialQaItem.fromJson)
      .toList(growable: false);
}

@visibleForTesting
List<MinisterialQaItem> parseMinisterialJsonForTest(String raw) =>
    _parseMinisterialJson(raw);

@visibleForTesting
void setMinisterialQuestionsForTest(List<MinisterialQaItem> items) {
  _cachedQuestions = items;
  _loadFuture = Future.value(items);
}

@visibleForTesting
void resetMinisterialQuestionsForTest() {
  _cachedQuestions = const [];
  _loadFuture = null;
}

Future<List<MinisterialQaItem>> ensureMinisterialQuestionsLoaded() {
  if (_cachedQuestions.isNotEmpty) return Future.value(_cachedQuestions);
  return _loadFuture ??= _loadFromAsset();
}

Future<List<MinisterialQaItem>> _loadFromAsset() async {
  try {
    final raw = await rootBundle.loadString(
        'assets/data/ministerial_questions_2027.json',
        cache: false);
    _cachedQuestions = await compute(_parseMinisterialJson, raw);
    if (_cachedQuestions.isEmpty) _loadFuture = null;
    return _cachedQuestions;
  } catch (_) {
    _loadFuture = null;
    return const [];
  }
}

bool matchesMinisterialYear(String value, String year) =>
    year == 'الكل' ||
    RegExp(r'[0-9]+').allMatches(value).any((m) => m[0] == year);

bool matchesMinisterialRound(String value, String round) {
  if (round == 'الكل') return true;
  String normalize(String s) =>
      s.replaceAll(RegExp('[أإآ]'), 'ا').replaceAll(RegExp(r'\s+'), ' ').trim();
  final target = RegExp.escape(normalize(round));
  return RegExp('(^|[^ء-ي])و?$target(?![ء-ي])').hasMatch(normalize(value));
}
