class ExamQuestion {
  final String n;
  final double max;

  const ExamQuestion({required this.n, required this.max});

  factory ExamQuestion.fromJson(Map<String, dynamic> j) => ExamQuestion(
        n: (j['n'] ?? '').toString(),
        max: (j['max'] as num?)?.toDouble() ?? 0,
      );

  Map<String, dynamic> toJson() => {'n': n, 'max': max};
}

enum ExamStatus { up, open, end }

class ExamModel {
  final String id;
  final String title;
  final int start;
  final int mins;
  final bool ended;
  final bool pub;
  final String by;
  final List<ExamQuestion> qs;
  final List<String> qimgs;
  final List<String> aimgs;
  final List<String> gids;

  const ExamModel({
    required this.id,
    required this.title,
    required this.start,
    required this.mins,
    this.ended = false,
    this.pub = false,
    this.by = '',
    this.qs = const [],
    this.qimgs = const [],
    this.aimgs = const [],
    this.gids = const [],
  });

  double get maxScore => qs.fold(0, (a, q) => a + q.max);

  ExamStatus statusAt(int nowMs) {
    if (ended || nowMs > start + mins * 60000) return ExamStatus.end;
    if (nowMs < start) return ExamStatus.up;
    return ExamStatus.open;
  }

  factory ExamModel.fromJson(Map<String, dynamic> j) {
    return ExamModel(
      id: (j['id'] ?? '').toString(),
      title: (j['title'] ?? '').toString(),
      start: (j['start'] as num?)?.toInt() ?? 0,
      mins: (j['mins'] as num?)?.toInt() ?? 60,
      ended: j['ended'] == true,
      pub: j['pub'] == true,
      by: (j['by'] ?? '').toString(),
      qs: (j['qs'] is List)
          ? (j['qs'] as List)
              .whereType<Map>()
              .map((e) => ExamQuestion.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
      qimgs: (j['qimgs'] is List)
          ? (j['qimgs'] as List).map((e) => e.toString()).toList()
          : const [],
      aimgs: (j['aimgs'] is List)
          ? (j['aimgs'] as List).map((e) => e.toString()).toList()
          : const [],
      gids: (j['gids'] is List)
          ? (j['gids'] as List).map((e) => e.toString()).toList()
          : const [],
    );
  }

  ExamModel copyWith({bool? pub, bool? ended}) {
    return ExamModel(
      id: id,
      title: title,
      start: start,
      mins: mins,
      ended: ended ?? this.ended,
      pub: pub ?? this.pub,
      by: by,
      qs: qs,
      qimgs: qimgs,
      aimgs: aimgs,
      gids: gids,
    );
  }
}
