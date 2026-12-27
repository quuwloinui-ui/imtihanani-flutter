import 'package:material_ui/material_ui.dart';
import '../../../models/exam_model.dart';
import '../../../widgets/perf_chart.dart';
import '../../../widgets/status_tag.dart';
import '../account_controller.dart';

Widget buildAccountPerfCard(
    AccountController controller, List<ExamModel> graded, dynamic c) {
  final ordered = graded.reversed.where((e) => e.maxScore > 0).toList();
  if (ordered.isEmpty) return const SizedBox.shrink();
  final recent =
      ordered.length > 12 ? ordered.sublist(ordered.length - 12) : ordered;
  final pts = recent.map((e) {
    final mx = e.maxScore;
    final sub = controller.mine[e.id]!;
    final v = (sub.total / mx * 100).round();
    final a = controller.averages[e.id] != null
        ? (controller.averages[e.id]! / mx * 100).round()
        : null;
    return PerfPoint(studentPct: v, avgPct: a, title: e.title);
  }).toList();

  final last = pts.last.studentPct;
  final prev = pts.length > 1 ? pts[pts.length - 2].studentPct : null;
  final hi = pts.map((p) => p.studentPct).reduce((a, b) => a > b ? a : b);
  final diff = prev == null ? 0 : last - prev;

  ({String n, String t, int r})? best;
  ({String n, String t, int r})? worst;
  for (final e in graded) {
    final s = controller.mine[e.id]!;
    for (int i = 0; i < e.qs.length; i++) {
      final q = e.qs[i];
      if (q.max <= 0) continue;
      final sc = i < s.scores.length ? (s.scores[i] ?? 0) : 0;
      final r = (sc / q.max * 100).round();
      final item = (n: q.n, t: e.title, r: r);
      if (best == null || r > best.r) best = item;
      if (worst == null || r < worst.r) worst = item;
    }
  }

  return Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('تحليل أدائي',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: c.bg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.border),
                  ),
                  child: Column(
                    children: [
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text('$last%',
                              style: const TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.w700)),
                          if (prev != null) ...[
                            const SizedBox(width: 4),
                            StatusTag(
                              diff > 0
                                  ? '▲ $diff%'
                                  : (diff < 0 ? '▼ ${-diff}%' : 'ثابت'),
                              tone: diff > 0
                                  ? TagTone.green
                                  : (diff < 0 ? TagTone.red : TagTone.neutral),
                            ),
                          ],
                        ],
                      ),
                      Text('آخر نتيجة',
                          style: TextStyle(fontSize: 12, color: c.muted)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: c.bg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.border),
                  ),
                  child: Column(
                    children: [
                      Text('$hi%',
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w700)),
                      Text('أعلى نتيجة',
                          style: TextStyle(fontSize: 12, color: c.muted)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          PerfChart(points: pts),
          if (best != null &&
              worst != null &&
              (best.n != worst.n || best.t != worst.t)) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('💪 أقوى سؤال'),
                      Text('${best.n} · ${best.t}',
                          style: TextStyle(color: c.muted, fontSize: 12)),
                    ],
                  ),
                ),
                StatusTag('${best.r}%', tone: TagTone.green),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('🎯 يحتاج مراجعة'),
                      Text('${worst.n} · ${worst.t}',
                          style: TextStyle(color: c.muted, fontSize: 12)),
                    ],
                  ),
                ),
                StatusTag('${worst.r}%', tone: TagTone.red),
              ],
            ),
          ],
        ],
      ),
    ),
  );
}
