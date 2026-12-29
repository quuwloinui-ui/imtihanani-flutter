import 'dart:convert';

import '../core/utils/app_log.dart';

class DrawStroke {
  final String colorHex;
  final double width;
  final List<double> points; // أزواج x,y مقاسة من 0..1000 نسبة للعرض

  DrawStroke({
    required this.colorHex,
    required this.width,
    required this.points,
  });

  factory DrawStroke.fromJson(Map<String, dynamic> j) => DrawStroke(
    colorHex: (j['c'] ?? '#e11d48').toString(),
    width: (j['w'] as num?)?.toDouble() ?? 3.0,
    points: (j['p'] is List)
        ? (j['p'] as List)
              .map(
                (e) => e is num
                    ? e.toDouble()
                    : double.tryParse(e?.toString() ?? ''),
              )
              .whereType<double>()
              .toList()
        : <double>[],
  );

  Map<String, dynamic> toJson() => {
    'c': colorHex,
    'w': width,
    'p': points.map((e) => e.round()).toList(),
  };
}

class SubmissionPage {
  final int i;
  final int v;
  final String uploadKey;

  const SubmissionPage({required this.i, this.v = 0, this.uploadKey = ''});

  Map<String, dynamic> get identity => {'i': i, 'key': uploadKey, 'v': v};
  factory SubmissionPage.fromJson(Map<String, dynamic> j) => SubmissionPage(
    i: (j['i'] as num?)?.toInt() ?? 0,
    uploadKey: (j['key'] ?? '').toString(),
    v: (j['v'] as num?)?.toInt() ?? 0,
  );
}

class ObjectionModel {
  final String status; // 'open', 'closed'
  final int q;
  final String text;
  final String reply;
  final int n;

  const ObjectionModel({
    required this.status,
    required this.q,
    required this.text,
    this.reply = '',
    this.n = 1,
  });

  factory ObjectionModel.fromJson(Map<String, dynamic> j) => ObjectionModel(
    status: (j['status'] ?? '').toString(),
    q: (j['q'] as num?)?.toInt() ?? -1,
    text: (j['text'] ?? '').toString(),
    reply: (j['reply'] ?? '').toString(),
    n: (j['n'] as num?)?.toInt() ?? 1,
  );
}

class SubmissionModel {
  final String exam;
  final int n;
  final int doneAt;
  final String receipt;
  final bool done;
  final bool graded;
  final double total;
  final List<double?> scores;
  final String comment;
  final List<SubmissionPage> pages;
  final List<List<DrawStroke>> annotations;

  const SubmissionModel({
    this.exam = '',
    this.n = 0,
    this.doneAt = 0,
    this.receipt = '',
    this.done = false,
    this.graded = false,
    this.total = 0,
    this.scores = const [],
    this.comment = '',
    this.pages = const [],
    this.annotations = const [],
  });

  factory SubmissionModel.fromJson(Map<String, dynamic> j) {
    final rawAnn = (j['ann'] is List) ? (j['ann'] as List) : const [];
    final parsedAnn = rawAnn.map((s) {
      try {
        final decoded = s is String ? jsonDecode(s) : s;
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map((m) => DrawStroke.fromJson(Map<String, dynamic>.from(m)))
              .toList();
        }
      } catch (e, st) {
        AppLog.error('submission_model', e, st);
      }
      return <DrawStroke>[];
    }).toList();

    return SubmissionModel(
      exam: (j['exam'] ?? '').toString(),
      n: (j['n'] as num?)?.toInt() ?? 0,
      doneAt: (j['doneAt'] as num?)?.toInt() ?? 0,
      receipt: (j['receipt'] ?? '').toString(),
      done: j['done'] == true,
      graded: j['graded'] == true,
      total: (j['total'] as num?)?.toDouble() ?? 0,
      scores: (j['scores'] is List)
          ? (j['scores'] as List).map((e) => (e as num?)?.toDouble()).toList()
          : const [],
      comment: (j['comment'] ?? '').toString(),
      pages: (j['pages'] is List)
          ? (j['pages'] as List)
                .whereType<Map>()
                .map(
                  (e) => SubmissionPage.fromJson(Map<String, dynamic>.from(e)),
                )
                .toList()
          : const [],
      annotations: parsedAnn,
    );
  }
}

class StudentSubRow {
  final String code;
  final String name;
  final int n;
  final bool graded;
  final double total;
  final bool obj;
  final bool done;

  StudentSubRow({
    required this.code,
    required this.name,
    required this.n,
    required this.graded,
    required this.total,
    required this.obj,
    this.done = false,
  });

  factory StudentSubRow.fromJson(Map<String, dynamic> j) => StudentSubRow(
    code: (j['code'] ?? '').toString(),
    name: (j['name'] ?? '').toString(),
    n: (j['n'] as num?)?.toInt() ?? 0,
    graded: j['graded'] == true,
    total: (j['total'] as num?)?.toDouble() ?? 0,
    obj: j['obj'] == true,
    done: j['done'] == true,
  );
}
