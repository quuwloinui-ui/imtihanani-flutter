import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../../repositories/quiz_repository.dart';

class SeasonPanel extends StatefulWidget {
  const SeasonPanel(
      {super.key, required this.onRanking, required this.student});
  final ValueChanged<Map<String, dynamic>> onRanking;
  final bool student;
  @override
  State<SeasonPanel> createState() => _SeasonPanelState();
}

class _SeasonPanelState extends State<SeasonPanel> {
  final api = QuizRepository.instance.api;
  static const labels = {
    'score': 'النقاط',
    'answers': 'الإجابات',
    'correct': 'الصحيحة',
    'seconds': 'الدراسة'
  };
  String metric = 'score';
  int offset = 0, serial = 0;
  Map? board, study;
  bool failed = false;
  late final Timer timer;
  String get month {
    final now = DateTime.now().toUtc().add(const Duration(hours: 3));
    return DateTime.utc(now.year, now.month - offset)
        .toIso8601String()
        .substring(0, 7);
  }

  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(seconds: 45), (_) => load());
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  Future<void> load() async {
    final request = ++serial;
    try {
      final res = await Future.wait([
        api.get(offset == 0 && metric == 'score'
            ? 'quiz/monthly-leaderboard'
            : 'quiz/monthly-leaderboard?month=$month&metric=$metric'),
        if (widget.student) api.get('study/status')
      ]);
      if (mounted && request == serial) {
        setState(() {
          board = res.first;
          study = widget.student ? res.last : {};
          failed = false;
        });
      }
      if (mounted && request == serial && offset == 0 && metric == 'score') {
        widget.onRanking(res.first);
      }
    } catch (_) {
      if (mounted && request == serial) setState(() => failed = true);
    }
  }

  void change(String key, int back) {
    setState(() {
      metric = key;
      offset = back;
      board = null;
      failed = false;
    });
    load();
  }

  String time(dynamic seconds) {
    final s = (seconds as num?)?.toInt() ?? 0;
    return '${s ~/ 3600} س ${s % 3600 ~/ 60} د';
  }

  String value(dynamic x) => metric == 'seconds' ? time(x) : '${x ?? 0}';
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).colorScheme;
    final rows = (board?['top20'] as List?) ?? [];
    final people = (study?['active'] as List?) ?? [];
    final rival = study?['rival'];
    return RefreshIndicator(
        onRefresh: load,
        child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(14),
            children: [
              if (failed)
                TextButton.icon(
                    onPressed: load,
                    icon: const Icon(Icons.refresh),
                    label: const Text('تعذّر التحديث • إعادة المحاولة')),
              if (board == null && !failed) const LinearProgressIndicator(),
              if (widget.student) ...[
                const ListTile(
                    leading: Icon(Icons.school),
                    title: Text('هرمي الدراسي'),
                    subtitle: Text('وقت الدراسة الحالي بتوقيت بغداد')),
                for (final (i, key, title) in [
                  (0, 'today', 'اليوم'),
                  (1, 'weekly', 'هذا الأسبوع'),
                  (2, 'monthly', 'هذا الشهر')
                ])
                  Center(
                      child: FractionallySizedBox(
                          widthFactor: .70 + i * .15,
                          child: Container(
                              margin: const EdgeInsets.only(bottom: 4),
                              padding: const EdgeInsets.symmetric(
                                  vertical: 12, horizontal: 4),
                              decoration: BoxDecoration(
                                  color: Color.lerp(theme.primaryContainer,
                                      theme.tertiaryContainer, i * .5),
                                  borderRadius: BorderRadius.circular(12)),
                              child: Text('$title  •  ${time(study?[key])}',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      color: theme.onSurface,
                                      fontWeight: FontWeight.bold))))),
                Card(
                    child: Column(children: [
                  ListTile(
                      leading: const Icon(Icons.timer_outlined),
                      title: Text(study?['friend'] == true
                          ? 'منافسة صديق • هذا الشهر'
                          : 'منافسة عشوائية • هذا الشهر'),
                      subtitle: Text(rival == null
                          ? 'تبدأ المطابقة تلقائياً عند الدراسة'
                          : 'أنت  ${time(study?['monthly'])}\n${rival['name']}  ${time(rival['seconds'])}')),
                  if (rival != null)
                    LinearProgressIndicator(
                        value: ((study?['monthly'] ?? 0) + 1) /
                            ((study?['monthly'] ?? 0) +
                                (rival['seconds'] ?? 0) +
                                2)),
                  if (study?['friend'] == true)
                    TextButton(
                        onPressed: () async {
                          try {
                            await api.post('study/friend', {'code': ''});
                            if (mounted) unawaited(load());
                          } catch (_) {
                            if (mounted) setState(() => failed = true);
                          }
                        },
                        child: const Text('العودة للمنافسة العشوائية'))
                ])),
                ExpansionTile(
                    initiallyExpanded: true,
                    title: Text('يدرسون الآن • ${people.length}'),
                    children: [
                      Wrap(spacing: 6, children: [
                        for (final p in people)
                          Chip(
                              avatar: const Icon(Icons.circle,
                                  color: Colors.green, size: 13),
                              label: Text("${p['name']} • نشط الآن"))
                      ])
                    ]),
              ],
              const ListTile(
                  leading: Icon(Icons.emoji_events),
                  title: Text('هرم المتصدرين • أفضل 20'),
                  subtitle: Text('اختر موسماً سابقاً لعرض كؤوسك')),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                IconButton(
                    tooltip: 'الشهر السابق',
                    onPressed: () => change(metric, offset + 1),
                    icon: const Icon(Icons.arrow_back)),
                Text(month),
                IconButton(
                    tooltip: 'الشهر التالي',
                    onPressed:
                        offset == 0 ? null : () => change(metric, offset - 1),
                    icon: const Icon(Icons.arrow_forward))
              ]),
              Wrap(spacing: 5, children: [
                for (final e in labels.entries)
                  ChoiceChip(
                      label: Text(e.value),
                      selected: metric == e.key,
                      onSelected: (_) => change(e.key, offset))
              ]),
              if ((board?['cup'] ?? 0) > 0)
                Text("🏆 كأس ${labels[metric]} • المركز ${board?['cup']}",
                    textAlign: TextAlign.center),
              if (rows.isEmpty && board != null)
                const ListTile(title: Text('لم تُسجّل نتائج بعد')),
              if (rows.isNotEmpty)
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  for (final i in [1, 0, 2])
                    if (i < rows.length)
                      Expanded(
                          child: Column(children: [
                        Text(rows[i]['name'] ?? '',
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        Text(value(rows[i]['score'])),
                        Container(
                            height: [78.0, 57.0, 40.0][i],
                            margin: const EdgeInsets.all(3),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                                color: theme.secondaryContainer,
                                borderRadius: BorderRadius.circular(10)),
                            child: Text("${[
                              '🥇',
                              '🥈',
                              '🥉'
                            ][rows[i]['rank'] - 1]} #${rows[i]['rank']}"))
                      ]))
                ]),
              for (final row in rows.skip(3))
                ListTile(
                    dense: true,
                    leading: Text("#${row['rank']}"),
                    title: Text(row['name'] ?? ''),
                    trailing: Text(value(row['score']))),
              Card(
                  color: theme.primaryContainer,
                  child: ListTile(
                      title: Text((board?['myRank'] ?? 0) > 0
                          ? "ترتيبي  #${board?['myRank']}"
                          : 'بلا ترتيب'),
                      trailing: Text(value(board?['myScore']))))
            ]));
  }
}
