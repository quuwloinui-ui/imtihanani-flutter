import '../../../core/utils/page_activity.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../repositories/quiz_repository.dart';

class SeasonPanel extends StatefulWidget {
  const SeasonPanel({
    super.key,
    required this.onRanking,
    required this.student,
  });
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
    'seconds': 'الدراسة',
  };
  String metric = 'score';
  int offset = 0, serial = 0;
  Map? board, study;
  bool failed = false, studyFailed = false;
  late final Timer timer;
  String get month {
    final now = DateTime.now().toUtc().add(const Duration(hours: 3));
    return DateTime.utc(
      now.year,
      now.month - offset,
    ).toIso8601String().substring(0, 7);
  }

  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(seconds: 45), (_) {
      if (mounted && pageInForeground(context)) load();
    });
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  Future<void> load() async {
    final request = ++serial;
    try {
      if (widget.student &&
          (study == null || (offset == 0 && metric == 'score'))) {
        unawaited(_studyStatus(request));
      }
      final res = await api.get(
        offset == 0 && metric == 'score'
            ? 'quiz/monthly-leaderboard'
            : 'quiz/monthly-leaderboard?month=$month&metric=$metric',
      );
      if (!mounted || request != serial) return;
      setState(() {
        board = res;
        failed = false;
      });
      if (offset == 0 && metric == 'score') widget.onRanking(res);
    } catch (_) {
      if (mounted && request == serial) setState(() => failed = true);
    }
  }

  Future<void> _studyStatus(int request) async {
    try {
      final res = await api.get('study/status');
      if (mounted && request == serial) {
        setState(() {
          study = res;
          studyFailed = false;
        });
      }
    } catch (_) {
      // The ranking is independent of the student's study summary.
      if (mounted && request == serial) setState(() => studyFailed = true);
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
    int place(int index) => switch (rows[index]['rank']) {
      1 => 0,
      2 => 1,
      _ => 2,
    };
    final people = (study?['active'] as List?) ?? [];
    final rival = study?['rival'];
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 36),
        children: [
          if (failed)
            TextButton.icon(
              onPressed: load,
              icon: const Icon(Icons.refresh),
              label: const Text('تعذّر التحديث • إعادة المحاولة'),
            ),
          if (board == null && !failed) const LinearProgressIndicator(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: _icon(Icons.emoji_events_outlined, theme.primary),
            title: const Text(
              'هرم المتصدرين • أفضل 20',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            subtitle: const Text('اختر موسماً سابقاً لعرض كؤوسك'),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                tooltip: 'الشهر السابق',
                onPressed: () => change(metric, offset + 1),
                icon: const Icon(Icons.arrow_back),
              ),
              Text(month),
              IconButton(
                tooltip: 'الشهر التالي',
                onPressed: offset == 0
                    ? null
                    : () => change(metric, offset - 1),
                icon: const Icon(Icons.arrow_forward),
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.all(4),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: theme.surface,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                for (final e in labels.entries)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: metric == e.key,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => change(e.key, offset),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          padding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 3,
                          ),
                          decoration: BoxDecoration(
                            color: metric == e.key
                                ? theme.primaryContainer
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              e.value,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: metric == e.key
                                    ? theme.primary
                                    : theme.onSurface,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if ((board?['cup'] ?? 0) > 0)
            ListTile(
              leading: const Icon(
                Icons.emoji_events_rounded,
                color: Color(0xffe29a22),
              ),
              title: Text("كأس ${labels[metric]} • المركز ${board?['cup']}"),
            ),
          if (rows.isEmpty && board != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'لم تُسجّل نتائج بعد',
                textAlign: TextAlign.center,
                style: TextStyle(color: theme.onSurfaceVariant),
              ),
            ),
          if (rows.isNotEmpty)
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final i in [1, 0, 2])
                  if (i < rows.length)
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            rows[i]['name'] ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(value(rows[i]['score'])),
                          Container(
                            constraints: BoxConstraints(
                              minHeight: [82.0, 65.0, 48.0][place(i)],
                            ),
                            padding: const EdgeInsets.all(6),
                            margin: const EdgeInsets.symmetric(
                              horizontal: 3,
                              vertical: 8,
                            ),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: [
                                const Color(0xffe6a121),
                                theme.onSurfaceVariant,
                                const Color(0xffc47b4c),
                              ][place(i)].withValues(alpha: .18),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (place(i) == 0)
                                  const Icon(
                                    Icons.emoji_events_rounded,
                                    color: Color(0xffe6a121),
                                  ),
                                Text(
                                  "#${rows[i]['rank']}",
                                  textDirection: TextDirection.ltr,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 16,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          for (final row in rows.skip(3))
            ListTile(
              dense: true,
              leading: Text("#${row['rank']}"),
              title: Text(row['name'] ?? ''),
              trailing: Text(value(row['score'])),
            ),
          if (board != null)
            Card(
              color: theme.primaryContainer,
              child: ListTile(
                title: Text(
                  (board?['myRank'] ?? 0) > 0
                      ? "ترتيبي  #${board?['myRank']}"
                      : 'بلا ترتيب',
                ),
                trailing: Text(value(board?['myScore'])),
              ),
            ),
          const SizedBox(height: 16),
          if (widget.student && studyFailed)
            TextButton.icon(
              onPressed: () => _studyStatus(serial),
              icon: const Icon(Icons.refresh),
              label: const Text('إعادة تحميل ساعات الدراسة'),
            ),
          if (widget.student && study != null) ...[
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: _icon(Icons.school_outlined, theme.secondary),
              title: const Text(
                'هرمي الدراسي',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              subtitle: const Text('وقت الدراسة الحالي بتوقيت بغداد'),
            ),
            for (final (i, key, title) in [
              (0, 'today', 'اليوم'),
              (1, 'weekly', 'هذا الأسبوع'),
              (2, 'monthly', 'هذا الشهر'),
            ])
              Center(
                child: FractionallySizedBox(
                  widthFactor: .70 + i * .15,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 4),
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Color.lerp(
                        theme.primaryContainer,
                        theme.secondaryContainer,
                        i * .5,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '$title  •  ${time(study?[key])}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: theme.onSurface,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: _icon(Icons.timer_outlined, theme.primary),
                    title: Text(
                      study?['friend'] == true
                          ? 'منافسة صديق • هذا الشهر'
                          : 'منافسة عشوائية • هذا الشهر',
                    ),
                    subtitle: Text(
                      rival == null
                          ? 'تبدأ المطابقة تلقائياً عند الدراسة'
                          : 'أنت  ${time(study?['monthly'])}\n${rival['name']}  ${time(rival['seconds'])}',
                    ),
                  ),
                  if (rival != null)
                    LinearProgressIndicator(
                      value:
                          ((study?['monthly'] ?? 0) + 1) /
                          ((study?['monthly'] ?? 0) +
                              (rival['seconds'] ?? 0) +
                              2),
                    ),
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
                      child: const Text('العودة للمنافسة العشوائية'),
                    ),
                ],
              ),
            ),
            ExpansionTile(
              initiallyExpanded: true,
              title: Text('يدرسون الآن • ${people.length}'),
              children: [
                Wrap(
                  spacing: 6,
                  children: [
                    for (final p in people)
                      Chip(
                        avatar: const Icon(
                          Icons.circle,
                          color: Colors.green,
                          size: 13,
                        ),
                        label: Text("${p['name']} • نشط الآن"),
                      ),
                  ],
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _icon(IconData icon, Color color) => Container(
    width: 38,
    height: 38,
    decoration: BoxDecoration(
      color: color.withValues(alpha: .15),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Icon(icon, size: 21, color: color),
  );
}
