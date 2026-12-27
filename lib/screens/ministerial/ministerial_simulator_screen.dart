import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/data/local_bank_exporter.dart';
import '../../models/quiz_model.dart';
import '../../core/data/ministerial_questions_2027.dart';
import '../../core/storage/achievements_service.dart';
import '../../core/storage/study_streak_service.dart';
import '../../core/storage/mistake_notebook_service.dart';
import '../../widgets/celebration_overlay.dart';
import '../../core/theme/theme_provider.dart';
import '../../core/utils/formatters.dart';
import '../../widgets/status_tag.dart';

class MinisterialSimulatorScreen extends StatefulWidget {
  const MinisterialSimulatorScreen({super.key});

  @override
  State<MinisterialSimulatorScreen> createState() =>
      _MinisterialSimulatorScreenState();
}

class _MinisterialSimulatorScreenState
    extends State<MinisterialSimulatorScreen> {
  String _subject = LocalBankExporter.allSevenSubjects.first;
  String _chapter = 'المنهج كامل';
  int _mins = 30;

  bool _started = false;
  bool _submitted = false;
  bool _submitting = false;
  List<MinisterialQaItem> _questions = [];
  List<TextEditingController> _ctrls = [];
  int? _skippedIdx;
  int _remainingSec = 30 * 60;
  Timer? _timer;

  int _totalScore = 0;
  List<int> _scores = [];

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in _ctrls) {
      c.dispose();
    }
    super.dispose();
  }

  void _startExam() {
    final pool = kMinisterialQuestions2027
        .where((e) => e.subject == _subject)
        .where((e) => _chapter == 'المنهج كامل' || e.chapter == _chapter)
        .toList();
    if (pool.isEmpty) {
      showAppToast(context, 'لا توجد أسئلة كافية في هذا الاختيار', isError: true);
      return;
    }
    pool.shuffle(Random());
    final picked = pool.take(6).toList();
    for (final c in _ctrls) {
      c.dispose();
    }
    setState(() {
      _questions = picked;
      _ctrls = List.generate(picked.length, (_) => TextEditingController());
      _skippedIdx = null;
      _submitted = false;
      _started = true;
      _remainingSec = _mins * 60;
      _totalScore = 0;
      _scores = List.filled(picked.length, 0);
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _submitted) return;
      if (_remainingSec > 1) {
        setState(() => _remainingSec--);
      } else {
        _submitExam();
      }
    });
  }

  Future<void> _submitExam() async {
    if (_submitting || _submitted) return;
    _submitting = true;
    _timer?.cancel();
    final perQ = <int>[];
    try {
    for (var i = 0; i < _questions.length; i++) {
      if (_skippedIdx == i) {
        perQ.add(-1); // متروك
        continue;
      }
      final ans = _ctrls[i].text.trim();
      final q = _questions[i];
      final res = LocalBankExporter.gradeLocalBankAnswer(
        BankQuestionModel(
          id: 'sim_$i',
          subject: q.subject,
          chapter: q.chapter,
          type: 'written',
          text: q.question,
          options: const [],
          correctIndex: -1,
          modelAnswer: q.answer,
          points: 20,
        ),
        writtenAnswer: ans,
      );
      final ok = res['correct'] == true;
      perQ.add(ok ? 20 : 0);
      if (!ok) {
        await MistakeNotebookService.recordMistake(
          subject: q.subject,
          chapter: q.chapter,
          question: q.question,
          modelAnswer: q.answer,
          userAnswer: ans,
        );
      }
    }

    // حساب الدرجة من 100 بنظام الترك:
    // إذا لم يترك الطالب سؤالاً، نترك تلقائياً السؤال الأقل درجة إذا كان عدد الأسئلة 6
    final activeScores = <int>[];
    int? autoDrop;
    if (_skippedIdx == null && perQ.length == 6) {
      var minIdx = 0;
      for (var i = 1; i < perQ.length; i++) {
        if (perQ[i] < perQ[minIdx]) minIdx = i;
      }
      autoDrop = minIdx;
      for (var i = 0; i < perQ.length; i++) {
        if (i != minIdx) activeScores.add(perQ[i]);
      }
    } else {
      for (final s in perQ) {
        if (s >= 0) activeScores.add(s);
      }
    }

    final sum = activeScores.fold<int>(0, (a, b) => a + b).clamp(0, 100);
    if (!mounted) return;
    setState(() {
      _skippedIdx ??= autoDrop;
      _scores = perQ;
      _totalScore = sum;
      _submitted = true;
    });
    await StudyStreakService.recordActivity(questions: activeScores.length);
    final b1 = await AchievementsService.incrementMetric('ministerial_sims');
    final b2 = sum >= 90
        ? await AchievementsService.incrementMetric('ministerial_90')
        : <AchievementBadge>[];
    final allNew = [...b1, ...b2];
    if (allNew.isNotEmpty && mounted) {
      await showAchievementCelebration(context, allNew.first);
    }
    } finally {
      _submitting = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final chapters = [
      'المنهج كامل',
      ...LocalBankExporter.chaptersForSubject(_subject),
    ];
    if (!chapters.contains(_chapter)) _chapter = 'المنهج كامل';

    if (!_started) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [c.primarySoft, c.surface],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: c.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.assignment_turned_in_rounded,
                        color: c.primary, size: 28),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'محاكي الامتحان الوزاري (من 100 بنظام الترك)',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15.5,
                          color: c.text,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'ورقة وزارية من 6 أسئلة (لكل سؤال 20 درجة): أجب عن 5 أسئلة واترك سؤالاً واحداً — أو أجب عن الكل وسيترك النظام أقل درجة تلقائياً!',
                  style: TextStyle(fontSize: 12.5, color: c.muted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: _subject,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'المادة'),
                    items: LocalBankExporter.allSevenSubjects
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setState(() {
                          _subject = v;
                          _chapter = 'المنهج كامل';
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: _chapter,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'الفصل / المنهج'),
                    items: chapters
                        .map((ch) => DropdownMenuItem(
                              value: ch,
                              child: Text(ch, overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _chapter = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Text('الوقت: ',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, color: c.text)),
                      for (final m in [10, 15, 20, 30])
                        Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: ChoiceChip(
                            label: Text('$m د'),
                            selected: _mins == m,
                            onSelected: (_) => setState(() => _mins = m),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: _startExam,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('بدء الامتحان الوزاري (6 أسئلة · أجب عن 5)'),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ورقة $_subject ($_chapter)',
                        style: TextStyle(
                            fontWeight: FontWeight.w900, color: c.text),
                      ),
                      Text(
                        _submitted
                            ? 'الدرجة النهائية: $_totalScore / 100'
                            : 'أجب عن 5 أسئلة فقط (يمكنك ترك سؤال واحد)',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: _submitted ? c.primary : c.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                StatusTag(
                  _submitted
                      ? '$_totalScore / 100'
                      : '⏱ ${Formatters.formatClock(_remainingSec * 1000)}',
                  tone: _submitted ? TagTone.primary : TagTone.green,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        ...List.generate(_questions.length, (i) {
          final q = _questions[i];
          final skipped = _skippedIdx == i;
          return Card(
            color: skipped ? c.bg : c.surface,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      StatusTag('سؤال ${i + 1} (20 درجة)',
                          tone: skipped ? TagTone.neutral : TagTone.primary),
                      const Spacer(),
                      if (!_submitted)
                        TextButton.icon(
                          onPressed: () {
                            setState(() {
                              _skippedIdx = skipped ? null : i;
                            });
                          },
                          icon: Icon(
                            skipped
                                ? Icons.undo_rounded
                                : Icons.block_rounded,
                            size: 16,
                          ),
                          label: Text(skipped ? 'إلغاء الترك' : 'ترك هذا السؤال'),
                        )
                      else if (skipped)
                        const StatusTag('متروك (تُرك)', tone: TagTone.orange)
                      else
                        StatusTag(
                          _scores[i] > 0 ? '20 / 20 ✓' : '0 / 20 ✗',
                          tone: _scores[i] > 0 ? TagTone.green : TagTone.red,
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    q.question,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: skipped ? c.muted : c.text,
                    ),
                  ),
                  if (!skipped) ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: _ctrls[i],
                      enabled: !_submitted,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        hintText:
                            'اكتب إجابتك (في المسائل الرياضية يكفي الناتج النهائي فقط)…',
                      ),
                    ),
                  ],
                  if (_submitted) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: c.bg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.border),
                      ),
                      child: SelectableText(
                        'الحل النموذجي الكامل:\n${q.answer}',
                        style: TextStyle(
                            fontSize: 12.5, height: 1.55, color: c.text),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 12),
        if (!_submitted)
          ElevatedButton.icon(
            onPressed: _submitExam,
            icon: const Icon(Icons.fact_check_rounded),
            label: const Text('تسليم الدفتر وحساب الدرجة من 100'),
          )
        else
          OutlinedButton.icon(
            onPressed: () => setState(() => _started = false),
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('امتحان وزاري جديد'),
          ),
      ],
    );
  }
}
