import '../core/l10n/app_strings.dart';
import 'dart:typed_data';

class AiChatMessage {
  final String text;
  final bool isUser;
  final DateTime at;
  final Uint8List? imageBytes;
  final Map<String, dynamic>? schedule;

  const AiChatMessage({
    required this.text,
    required this.isUser,
    required this.at,
    this.imageBytes,
    this.schedule,
  });
}

class QuizQuestionModel {
  final String text;
  final String type; // 'mcq', 'tf', 'written'
  final List<String> options;

  /// -1 عندما لا يرسل الخادم الإجابة (الطلاب)؛ المشرفون فقط يستلمونها.
  final int correctIndex;
  final String modelAnswer;
  final int points;
  final String explanation;

  const QuizQuestionModel({
    required this.text,
    this.type = 'mcq',
    required this.options,
    this.correctIndex = -1,
    this.modelAnswer = '',
    this.points = 10,
    this.explanation = '',
  });

  factory QuizQuestionModel.fromJson(Map<String, dynamic> j) {
    final opts = (j['opts'] is List)
        ? (j['opts'] as List).map((e) => e.toString()).toList()
        : const <String>[];
    final rawType = (j['type'] ?? '').toString();
    final resolvedType = rawType.isNotEmpty
        ? rawType
        : (opts.isEmpty ? 'written' : 'mcq');
    return QuizQuestionModel(
      text: (j['t'] ?? j['text'] ?? '').toString(),
      type: resolvedType,
      options: opts,
      correctIndex: (j['ans'] as num?)?.toInt() ?? -1,
      modelAnswer: (j['modelAnswer'] ?? j['exp'] ?? '').toString(),
      points: (j['pts'] as num?)?.toInt() ?? 10,
      explanation: (j['exp'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        't': text,
        'type': type,
        'opts': options,
        'ans': correctIndex < 0 ? 0 : correctIndex,
        if (modelAnswer.isNotEmpty) 'modelAnswer': modelAnswer,
        'pts': points,
        if (explanation.isNotEmpty) 'exp': explanation,
      };
}

/// نتيجة سؤال واحد بعد التسليم (يحسبها الخادم فقط).
class QuizReviewItem {
  final String type;
  final int correctIndex;
  final String modelAnswer;
  final String explanation;
  final bool ok;

  const QuizReviewItem({
    this.type = 'mcq',
    required this.correctIndex,
    this.modelAnswer = '',
    this.explanation = '',
    this.ok = false,
  });

  factory QuizReviewItem.fromJson(Map<String, dynamic> j) => QuizReviewItem(
        type: (j['type'] ?? 'mcq').toString(),
        correctIndex: (j['ans'] as num?)?.toInt() ?? -1,
        modelAnswer: (j['modelAnswer'] ?? '').toString(),
        explanation: (j['exp'] ?? '').toString(),
        ok: j['ok'] == true,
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
  final bool open24h;
  final List<QuizQuestionModel> questions;
  final int? myScore;
  final int? myRank;
  final int? _declaredMaxPoints;

  const OnlineQuizModel({
    required this.id,
    required this.title,
    this.subject = '',
    required this.start,
    required this.mins,
    this.ended = false,
    this.open24h = false,
    this.questions = const [],
    this.myScore,
    this.myRank,
    int? maxPoints,
  }) : _declaredMaxPoints = maxPoints;

  int get maxPoints =>
      _declaredMaxPoints ?? questions.fold(0, (a, q) => a + q.points);

  String statusAt(int nowMs) {
    if (open24h) return 'open';
    if (ended || nowMs > start + mins * 60000) return 'end';
    if (nowMs < start) return 'up';
    return 'open';
  }

  factory OnlineQuizModel.fromJson(Map<String, dynamic> j) => OnlineQuizModel(
        id: (j['id'] ?? '').toString(),
        title: (j['title'] ?? '').toString(),
        subject: (j['subject'] ?? '').toString(),
        start: (j['start'] as num?)?.toInt() ?? 0,
        mins: (j['mins'] as num?)?.toInt() ?? 15,
        ended: j['ended'] == true,
        open24h: j['open24h'] == true,
        questions: (j['qs'] is List)
            ? (j['qs'] as List)
                .whereType<Map>()
                .map((e) =>
                    QuizQuestionModel.fromJson(Map<String, dynamic>.from(e)))
                .toList()
            : const [],
        myScore: (j['myScore'] as num?)?.toInt(),
        myRank: (j['myRank'] as num?)?.toInt(),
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
  final String status;
  final bool fromInRoom;
  final bool toInRoom;
  final bool bank24h;
  final int? fromScore;
  final int? fromTime;
  final int? toScore;
  final int? toTime;
  final String winnerCode;

  const ChallengeModel({
    required this.id,
    required this.quizId,
    required this.quizTitle,
    required this.fromCode,
    required this.fromName,
    required this.toCode,
    required this.toName,
    this.status = 'pending',
    this.fromInRoom = false,
    this.toInRoom = false,
    this.bank24h = false,
    this.fromScore,
    this.fromTime,
    this.toScore,
    this.toTime,
    this.winnerCode = '',
  });

  bool get bothReady => fromInRoom && toInRoom;

  factory ChallengeModel.fromJson(Map<String, dynamic> j) => ChallengeModel(
        id: (j['id'] ?? '').toString(),
        quizId: (j['quizId'] ?? '').toString(),
        quizTitle: (j['quizTitle'] ?? '').toString(),
        fromCode: (j['fromCode'] ?? '').toString(),
        fromName: (j['fromName'] ?? '').toString(),
        toCode: (j['toCode'] ?? '').toString(),
        toName: (j['toName'] ?? '').toString(),
        status: (j['status'] ?? 'pending').toString(),
        fromInRoom: j['fromInRoom'] == true,
        toInRoom: j['toInRoom'] == true,
        bank24h: j['bank24h'] == true,
        fromScore: (j['fromScore'] as num?)?.toInt(),
        fromTime: (j['fromTime'] as num?)?.toInt(),
        toScore: (j['toScore'] as num?)?.toInt(),
        toTime: (j['toTime'] as num?)?.toInt(),
        winnerCode: (j['winnerCode'] ?? '').toString(),
      );
}

class BankQuestionModel {
  final String id;
  final String subject;
  final String chapter;
  final String type; // 'mcq', 'tf', 'written', 'voice'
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
    final resolvedType =
        (type == 'voice' || (type == 'written' && options.isEmpty))
            ? 'written'
            : type;
    return QuizQuestionModel(
      text: text,
      type: resolvedType,
      options: resolvedType == 'written' ? const [] : options,
      correctIndex:
          options.isNotEmpty && correctIndex >= 0 ? correctIndex : 0,
      modelAnswer: modelAnswer,
      points: points,
      explanation: modelAnswer,
    );
  }
}
