import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/data/ministerial_questions_2027.dart';
import '../../core/data/subject_notes_2027.dart';
import '../../core/theme/theme_provider.dart';
import '../../core/utils/formatters.dart';
import '../../widgets/status_tag.dart';

class ExamNightReviewScreen extends StatefulWidget {
  const ExamNightReviewScreen({super.key});

  @override
  State<ExamNightReviewScreen> createState() => _ExamNightReviewScreenState();
}

class _ExamNightReviewScreenState extends State<ExamNightReviewScreen> {
  String _subject = kSevenSubjects.first;
  int _mins = 15;
  bool _started = false;
  bool _showAnswer = false;
  int _idx = 0;
  int _remainingSec = 15 * 60;
  Timer? _timer;
  List<({String tag, String q, String a})> _cards = [];

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startSession() {
    final list = <({String tag, String q, String a})>[];
    for (final n in kSubjectNotes2027) {
      if (n.subject == _subject) {
        list.add((tag: n.category, q: n.title, a: n.content));
      }
    }
    final highYieldRe =
        RegExp(r'(علل|قارن|ما الفرق|ما المقصود|عرف|قانون|قاعدة|ملاحظة|أثبت)');
    for (final item in kMinisterialQuestions2027) {
      if (item.subject == _subject && highYieldRe.hasMatch(item.question)) {
        list.add((tag: item.chapter, q: item.question, a: item.answer));
        if (list.length >= 60) break;
      }
    }
    if (list.isEmpty) {
      for (final item in kMinisterialQuestions2027) {
        if (item.subject == _subject) {
          list.add((tag: item.chapter, q: item.question, a: item.answer));
          if (list.length >= 40) break;
        }
      }
    }

    setState(() {
      _cards = list;
      _idx = 0;
      _showAnswer = false;
      _started = true;
      _remainingSec = _mins * 60;
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_remainingSec > 1) {
        setState(() => _remainingSec--);
      } else {
        _timer?.cancel();
        showAppToast(context, 'انتهى مؤقت المراجعة السريعة! بالتوفيق في امتحانك 🌟');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);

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
                    Icon(Icons.nights_stay_rounded, color: c.primary, size: 28),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'مراجعة ليلة الامتحان (السريعة)',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                          color: c.text,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'أهم التعاليل، المقارنات، القوانين، والملاحظات المتكررة وزارياً على شكل بطاقات سريعة بلمسة واحدة.',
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
                    decoration: const InputDecoration(labelText: 'اختر المادة'),
                    items: kSevenSubjects
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _subject = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Text('مدة المراجعة: ',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, color: c.text)),
                      for (final m in [15, 30])
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: ChoiceChip(
                            label: Text('$m دقيقة'),
                            selected: _mins == m,
                            onSelected: (_) => setState(() => _mins = m),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: _startSession,
                    icon: const Icon(Icons.flash_on_rounded),
                    label: Text('ابدأ مراجعة ليلة الامتحان ($_mins د)'),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    final card = _cards[_idx];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                StatusTag('بطاقة ${_idx + 1} من ${_cards.length}'),
                const Spacer(),
                StatusTag(
                  '⏱ ${Formatters.formatClock(_remainingSec * 1000)}',
                  tone: _remainingSec < 60 ? TagTone.red : TagTone.green,
                ),
                TextButton(
                  onPressed: () {
                    _timer?.cancel();
                    setState(() => _started = false);
                  },
                  child: const Text('تغيير'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: StatusTag(card.tag, tone: TagTone.primary),
                ),
                const SizedBox(height: 10),
                Text(
                  card.q,
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 15.5,
                    color: c.text,
                  ),
                ),
                const SizedBox(height: 14),
                if (!_showAnswer)
                  ElevatedButton.icon(
                    onPressed: () => setState(() => _showAnswer = true),
                    icon: const Icon(Icons.visibility_rounded),
                    label: const Text('أظهر الإجابة النموذجية'),
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: c.bg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.primary.withValues(alpha: 0.3)),
                    ),
                    child: SelectableText(
                      card.a,
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.65,
                        color: c.text,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            if (_idx > 0)
              Expanded(
                child: OutlinedButton(
                  onPressed: () => setState(() {
                    _idx--;
                    _showAnswer = false;
                  }),
                  child: const Text('السابقة'),
                ),
              ),
            if (_idx > 0) const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton(
                onPressed: () => setState(() {
                  _idx = (_idx + 1) % _cards.length;
                  _showAnswer = false;
                }),
                child: Text(_idx + 1 < _cards.length ? 'البطاقة التالية' : 'إعادة من البداية'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
