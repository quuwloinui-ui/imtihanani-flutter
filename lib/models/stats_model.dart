import 'exam_model.dart';

class RankRow {
  final int rank;
  final String name;
  final double total;
  final bool me;

  const RankRow({
    required this.rank,
    required this.name,
    required this.total,
    this.me = false,
  });

  factory RankRow.fromJson(Map<String, dynamic> j) => RankRow(
        rank: (j['rank'] as num?)?.toInt() ?? 0,
        name: (j['name'] ?? '').toString(),
        total: (j['total'] as num?)?.toDouble() ?? 0,
        me: j['me'] == true,
      );
}

class RankResult {
  final double max;
  final List<RankRow> rows;

  const RankResult({required this.max, required this.rows});

  factory RankResult.fromJson(Map<String, dynamic> j) => RankResult(
        max: (j['max'] as num?)?.toDouble() ?? 0,
        rows: (j['rows'] is List)
            ? (j['rows'] as List)
                .whereType<Map>()
                .map((e) => RankRow.fromJson(Map<String, dynamic>.from(e)))
                .toList()
            : const [],
      );
}

class StatsQuestion {
  final String n;
  final double max;
  final double avg;

  const StatsQuestion({required this.n, required this.max, required this.avg});

  factory StatsQuestion.fromJson(Map<String, dynamic> j) => StatsQuestion(
        n: (j['n'] ?? '').toString(),
        max: (j['max'] as num?)?.toDouble() ?? 0,
        avg: (j['avg'] as num?)?.toDouble() ?? 0,
      );
}

class StatsGroup {
  final String name;
  final int n;
  final double avg;

  const StatsGroup({required this.name, required this.n, required this.avg});

  factory StatsGroup.fromJson(Map<String, dynamic> j) => StatsGroup(
        name: (j['name'] ?? '').toString(),
        n: (j['n'] as num?)?.toInt() ?? 0,
        avg: (j['avg'] as num?)?.toDouble() ?? 0,
      );
}

class StatsRow {
  final String name;
  final String group;
  final bool graded;
  final int n;
  final double total;
  final List<double?> scores;

  const StatsRow({
    required this.name,
    required this.group,
    required this.graded,
    required this.n,
    required this.total,
    required this.scores,
  });

  factory StatsRow.fromJson(Map<String, dynamic> j) => StatsRow(
        name: (j['name'] ?? '').toString(),
        group: (j['group'] ?? '').toString(),
        graded: j['graded'] == true,
        n: (j['n'] as num?)?.toInt() ?? 0,
        total: (j['total'] as num?)?.toDouble() ?? 0,
        scores: (j['scores'] is List)
            ? (j['scores'] as List).map((e) => (e as num?)?.toDouble()).toList()
            : const [],
      );
}

class ExamStats {
  final String title;
  final int start;
  final double max;
  final List<ExamQuestion> examQs;
  final int total;
  final int submitted;
  final int none;
  final int graded;
  final int pending;
  final double avg;
  final double hi;
  final double lo;
  final List<int> dist;
  final List<StatsQuestion> qs;
  final List<StatsGroup> groups;
  final List<StatsRow> rows;

  const ExamStats({
    required this.title,
    required this.start,
    required this.max,
    required this.examQs,
    required this.total,
    required this.submitted,
    required this.none,
    required this.graded,
    required this.pending,
    required this.avg,
    required this.hi,
    required this.lo,
    required this.dist,
    required this.qs,
    required this.groups,
    required this.rows,
  });

  factory ExamStats.fromJson(Map<String, dynamic> j) {
    final ex = (j['exam'] is Map)
        ? Map<String, dynamic>.from(j['exam'])
        : <String, dynamic>{};
    return ExamStats(
      title: (ex['title'] ?? '').toString(),
      start: (ex['start'] as num?)?.toInt() ?? 0,
      max: (ex['max'] as num?)?.toDouble() ?? 0,
      examQs: (ex['qs'] is List)
          ? (ex['qs'] as List)
              .whereType<Map>()
              .map((e) => ExamQuestion.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
      total: (j['total'] as num?)?.toInt() ?? 0,
      submitted: (j['submitted'] as num?)?.toInt() ?? 0,
      none: (j['none'] as num?)?.toInt() ?? 0,
      graded: (j['graded'] as num?)?.toInt() ?? 0,
      pending: (j['pending'] as num?)?.toInt() ?? 0,
      avg: (j['avg'] as num?)?.toDouble() ?? 0,
      hi: (j['hi'] as num?)?.toDouble() ?? 0,
      lo: (j['lo'] as num?)?.toDouble() ?? 0,
      dist: (j['dist'] is List)
          ? (j['dist'] as List).map((e) => (e as num?)?.toInt() ?? 0).toList()
          : const [0, 0, 0, 0],
      qs: (j['qs'] is List)
          ? (j['qs'] as List)
              .whereType<Map>()
              .map((e) => StatsQuestion.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
      groups: (j['groups'] is List)
          ? (j['groups'] as List)
              .whereType<Map>()
              .map((e) => StatsGroup.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
      rows: (j['rows'] is List)
          ? (j['rows'] as List)
              .whereType<Map>()
              .map((e) => StatsRow.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
    );
  }
}

class MonthlyRankResult {
  final int candidates;
  final List<({String title, double max})> exams;
  final List<
      ({
        int rank,
        String name,
        List<double?> sc,
        double total,
        double max,
        num pct
      })> rows;

  const MonthlyRankResult({
    required this.candidates,
    required this.exams,
    required this.rows,
  });

  factory MonthlyRankResult.fromJson(Map<String, dynamic> j) {
    final ex = (j['exams'] is List)
        ? (j['exams'] as List)
            .whereType<Map>()
            .map((e) => (
                  title: (e['title'] ?? '').toString(),
                  max: (e['max'] as num?)?.toDouble() ?? 0,
                ))
            .toList()
        : <({String title, double max})>[];

    final rw = (j['rows'] is List)
        ? (j['rows'] as List).whereType<Map>().map((r) {
            final sc = (r['sc'] is List)
                ? (r['sc'] as List).map((v) => (v as num?)?.toDouble()).toList()
                : <double?>[];
            return (
              rank: (r['rank'] as num?)?.toInt() ?? 0,
              name: (r['name'] ?? '').toString(),
              sc: sc,
              total: (r['total'] as num?)?.toDouble() ?? 0,
              max: (r['max'] as num?)?.toDouble() ?? 0,
              pct: (r['pct'] as num?) ?? 0,
            );
          }).toList()
        : <({
            int rank,
            String name,
            List<double?> sc,
            double total,
            double max,
            num pct
          })>[];

    return MonthlyRankResult(
      candidates: (j['candidates'] as num?)?.toInt() ?? rw.length,
      exams: ex,
      rows: rw,
    );
  }
}
