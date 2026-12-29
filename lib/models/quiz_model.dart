import '../core/l10n/app_strings.dart';

import 'dart:typed_data';

class AiChatMessage {
  final String text;
  final bool isUser;
  final DateTime at;
  final Uint8List? imageBytes;
  final Uint8List? generatedImageBytes;
  final String? localQuery;

  const AiChatMessage({
    required this.text,
    required this.isUser,
    required this.at,
    this.imageBytes,
    this.generatedImageBytes,
    this.localQuery,
  });
}

class QuizQuestionModel {
  final String type; // 'mcq', 'tf', 'fill', 'written'
  final String text;
  final List<String> options;

  /// -1 عندما لا يرسل الخادم الإجابة (الطلاب)؛ المشرفون فقط يستلمونها.
  final int correctIndex;
  final String modelAnswer;
  final int points;
  final String explanation;

  const QuizQuestionModel({
    this.type = 'mcq',
    required this.text,
    this.options = const [],
    this.correctIndex = -1,
    this.modelAnswer = '',
    this.points = 10,
    this.explanation = '',
  });

  factory QuizQuestionModel.fromJson(Map<String, dynamic> j) {
    final rawType = (j['type'] ?? 'mcq').toString();
    final t = (rawType == 'tf' || rawType == 'fill' || rawType == 'written')
        ? rawType
        : 'mcq';
    var opts = (j['opts'] is List)
        ? (j['opts'] as List).map((e) => e.toString()).toList()
        : const <String>[];
    if (t == 'tf' && opts.isEmpty) {
      opts = const ['صح', 'خطأ'];
    }
    return QuizQuestionModel(
      type: t,
      text: (j['t'] ?? j['text'] ?? '').toString(),
      options: opts,
      correctIndex: (j['ans'] as num?)?.toInt() ?? -1,
      modelAnswer: (j['modelAnswer'] ?? j['exp'] ?? '').toString(),
      points: (j['pts'] as num?)?.toInt() ?? 10,
      explanation: (j['exp'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'type': type,
    't': text,
    'opts': type == 'tf' && options.isEmpty ? const ['صح', 'خطأ'] : options,
    if (type == 'mcq' || type == 'tf')
      'ans': correctIndex < 0 ? 0 : correctIndex,
    if (modelAnswer.isNotEmpty) 'modelAnswer': modelAnswer,
    'pts': points,
    if (explanation.isNotEmpty) 'exp': explanation,
  };
}

/// نتيجة سؤال واحد بعد التسليم (يحسبها الخادم فقط).
class QuizReviewItem {
  final int correctIndex;
  final String modelAnswer;
  final String explanation;
  final bool ok;
  final bool half;

  const QuizReviewItem({
    required this.correctIndex,
    this.modelAnswer = '',
    this.explanation = '',
    this.ok = false,
    this.half = false,
  });

  factory QuizReviewItem.fromJson(Map<String, dynamic> j) => QuizReviewItem(
    correctIndex: (j['ans'] as num?)?.toInt() ?? -1,
    modelAnswer: (j['modelAnswer'] ?? '').toString(),
    explanation: (j['exp'] ?? '').toString(),
    ok: j['ok'] == true,
    half: j['half'] == true,
  );

  static List<QuizReviewItem> listFrom(dynamic raw) => raw is List
      ? raw
            .whereType<Map>()
            .map((e) => QuizReviewItem.fromJson(Map<String, dynamic>.from(e)))
            .toList()
      : const [];
}

class OnlineQuizModel {
  final String id;
  final String title;
  final String subject;
  final int start;
  final int mins;
  final bool ended;
  final List<QuizQuestionModel> questions;
  final int? myScore;
  final int? myRank;
  final int? _declaredMaxPoints;
  final int? _declaredCount;
  int get questionCount => _declaredCount ?? questions.length;

  const OnlineQuizModel({
    required this.id,
    required this.title,
    this.subject = '',
    required this.start,
    required this.mins,
    this.ended = false,
    this.questions = const [],
    this.myScore,
    this.myRank,
    int? maxPoints,
    int? questionCount,
  }) : _declaredMaxPoints = maxPoints,
       _declaredCount = questionCount;

  int get maxPoints =>
      _declaredMaxPoints ?? questions.fold(0, (a, q) => a + q.points);

  String statusAt(int nowMs) {
    if (ended || (start > 0 && nowMs > start + mins * 60000)) return 'end';
    if (start > 0 && nowMs < start) return 'up';
    return 'open';
  }

  factory OnlineQuizModel.fromJson(Map<String, dynamic> j) => OnlineQuizModel(
    id: (j['id'] ?? '').toString(),
    title: (j['title'] ?? '').toString(),
    subject: (j['subject'] ?? '').toString(),
    start: (j['start'] as num?)?.toInt() ?? 0,
    mins: (j['mins'] as num?)?.toInt() ?? 15,
    ended: j['ended'] == true,
    questions: (j['qs'] is List)
        ? (j['qs'] as List)
              .whereType<Map>()
              .map(
                (e) => QuizQuestionModel.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList()
        : const [],
    myScore: (j['myScore'] as num?)?.toInt(),
    myRank: (j['myRank'] as num?)?.toInt(),
    questionCount: (j['questionCount'] as num?)?.toInt(),
    maxPoints: (j['maxPoints'] as num?)?.toInt(),
  );
}

class QuizLeaderboardEntry {
  final int rank;
  final String name;
  final int score;
  final int timeSec;
  final bool me;

  const QuizLeaderboardEntry({
    required this.rank,
    required this.name,
    required this.score,
    required this.timeSec,
    this.me = false,
  });

  factory QuizLeaderboardEntry.fromJson(Map<String, dynamic> j) =>
      QuizLeaderboardEntry(
        rank: (j['rank'] as num?)?.toInt() ?? 0,
        name: (j['name'] ?? '').toString(),
        score: (j['score'] as num?)?.toInt() ?? 0,
        timeSec: (j['timeSec'] as num?)?.toInt() ?? 0,
        me: j['me'] == true,
      );
}

class FriendLookupModel {
  final String id;
  final String name;

  const FriendLookupModel({required this.id, required this.name});

  factory FriendLookupModel.fromJson(Map<String, dynamic> j) =>
      FriendLookupModel(
        id: (j['id'] ?? j['code'] ?? '').toString().toUpperCase(),
        name: (j['name'] ?? '').toString(),
      );
}

class ChallengeModel {
  final String id;
  final String quizId;
  final String quizTitle;
  final String fromCode;
  final String fromName;
  final String toCode;
  final String toName;
  final int? fromScore;
  final int? fromTime;
  final int? toScore;
  final int? toTime;
  final String winnerCode;
  final String status;
  final int? expiresAt;
  final int? roundEndsAt;
  final String forfeitedBy;
  final int? fromAnswered;
  final int? toAnswered;
  final String subject;
  final int mins;
  final int questionCount;
  final List<QuizQuestionModel> questions;

  const ChallengeModel({
    required this.id,
    required this.quizId,
    required this.quizTitle,
    required this.fromCode,
    required this.fromName,
    required this.toCode,
    required this.toName,
    this.fromScore,
    this.fromTime,
    this.toScore,
    this.toTime,
    this.winnerCode = '',
    this.status = '',
    this.expiresAt,
    this.roundEndsAt,
    this.forfeitedBy = '',
    this.fromAnswered,
    this.toAnswered,
    this.subject = '',
    this.mins = 10,
    this.questionCount = 0,
    this.questions = const [],
  });

  bool isExpiredAt(int nowMs) =>
      status == 'expired' ||
      (status == 'pending' && expiresAt != null && nowMs > expiresAt!);

  OnlineQuizModel toOnlineQuizModel() => OnlineQuizModel(
    id: quizId.isNotEmpty ? quizId : id,
    title: quizTitle.isNotEmpty ? quizTitle : 'تحدي أونلاين',
    subject: subject,
    start: DateTime.now().millisecondsSinceEpoch - 60000,
    mins: mins > 0 ? mins : 10,
    ended: false,
    questions: questions,
  );

  factory ChallengeModel.fromJson(Map<String, dynamic> j) {
    final parsedQs = (j['qs'] is List)
        ? (j['qs'] as List)
              .whereType<Map>()
              .map(
                (e) => QuizQuestionModel.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList()
        : const <QuizQuestionModel>[];
    return ChallengeModel(
      id: (j['id'] ?? '').toString(),
      quizId: (j['quizId'] ?? '').toString(),
      quizTitle: (j['quizTitle'] ?? j['title'] ?? '').toString(),
      fromCode: (j['fromCode'] ?? '').toString(),
      fromName: (j['fromName'] ?? '').toString(),
      toCode: (j['toCode'] ?? '').toString(),
      toName: (j['toName'] ?? '').toString(),
      fromScore: (j['fromScore'] as num?)?.toInt(),
      fromTime: (j['fromTime'] as num?)?.toInt(),
      toScore: (j['toScore'] as num?)?.toInt(),
      toTime: (j['toTime'] as num?)?.toInt(),
      winnerCode: (j['winnerCode'] ?? '').toString(),
      status: (j['status'] ?? '').toString(),
      expiresAt: (j['expiresAt'] as num?)?.toInt(),
      roundEndsAt: (j['roundEndsAt'] as num?)?.toInt(),
      forfeitedBy: (j['forfeitedBy'] ?? '').toString(),
      fromAnswered: (j['fromAnswered'] as num?)?.toInt(),
      toAnswered: (j['toAnswered'] as num?)?.toInt(),
      subject: (j['subject'] ?? '').toString(),
      mins: (j['mins'] as num?)?.toInt() ?? 10,
      questionCount: (j['questionCount'] as num?)?.toInt() ?? parsedQs.length,
      questions: parsedQs,
    );
  }
}

class BankQuestionModel {
  final String id;
  final String subject;
  final String chapter;
  final String type; // 'mcq', 'tf', 'fill', 'written', 'voice'
  final String text;
  final List<String> options;
  final int correctIndex;
  final String modelAnswer;
  final int points;

  const BankQuestionModel({
    required this.id,
    required this.subject,
    this.chapter = AppStrings.general,
    this.type = 'mcq',
    required this.text,
    this.options = const [],
    this.correctIndex = -1,
    this.modelAnswer = '',
    this.points = 10,
  });

  factory BankQuestionModel.fromJson(Map<String, dynamic> j) =>
      BankQuestionModel(
        id: (j['id'] ?? '').toString(),
        subject: (j['subject'] ?? AppStrings.general).toString(),
        chapter: (j['chapter'] ?? j['ch'] ?? AppStrings.general).toString(),
        type: (j['type'] ?? 'mcq').toString(),
        text: (j['t'] ?? j['text'] ?? '').toString(),
        options: (j['opts'] is List)
            ? (j['opts'] as List).map((e) => e.toString()).toList()
            : const [],
        correctIndex: (j['ans'] as num?)?.toInt() ?? -1,
        modelAnswer: (j['modelAnswer'] ?? j['exp'] ?? '').toString(),
        points: (j['pts'] as num?)?.toInt() ?? 10,
      );

  QuizQuestionModel toQuizQuestion() {
    final normalizedType = (type == 'tf' || type == 'fill' || type == 'written')
        ? type
        : (options.length >= 2 ? 'mcq' : 'written');
    return QuizQuestionModel(
      type: normalizedType,
      text: text,
      options: normalizedType == 'tf'
          ? (options.length >= 2 ? options : const ['صح', 'خطأ'])
          : options,
      correctIndex: options.isNotEmpty && correctIndex >= 0 ? correctIndex : 0,
      modelAnswer: modelAnswer,
      points: points,
      explanation: modelAnswer,
    );
  }
}
