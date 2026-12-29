import '../../question_bank_gate.dart';

import 'package:material_ui/material_ui.dart';

import '../../../core/data/local_bank_exporter.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/quiz_model.dart';

Future<OnlineQuizModel?> showChallengeSetupSheet({
  required BuildContext context,
  required AppThemeColors colors,
  required List<OnlineQuizModel> serverQuizzes,
  String? opponentName,
  bool isRandom = false,
  bool solo = false,
}) {
  return showModalBottomSheet<OnlineQuizModel>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    backgroundColor: Colors.transparent,
    builder: (_) => QuestionBankGate(
      _ChallengeSetupSheet(
        colors: colors,
        serverQuizzes: serverQuizzes,
        opponentName: opponentName,
        isRandom: isRandom,
        solo: solo,
      ),
    ),
  );
}

class _ChallengeSetupSheet extends StatefulWidget {
  const _ChallengeSetupSheet({
    required this.colors,
    required this.serverQuizzes,
    this.opponentName,
    required this.isRandom,
    required this.solo,
  });

  final AppThemeColors colors;
  final List<OnlineQuizModel> serverQuizzes;
  final String? opponentName;
  final bool isRandom;
  final bool solo;

  @override
  State<_ChallengeSetupSheet> createState() => _ChallengeSetupSheetState();
}

class _ChallengeSetupSheetState extends State<_ChallengeSetupSheet> {
  bool _useServerQuiz = false;
  String? _selectedServerQuizId;

  String _subject = LocalBankExporter.allSevenSubjects.first;
  String? _selectedTopic; // null = كل المواضيع عشوائياً
  int _questionCount = 15;
  String _mode = 'mixed';
  int _mins = 10;
  String _topicQuery = '';
  final _countsBySubject = <String, Map<String, int>>{};

  static const _counts = [10, 15, 20];
  static const _durations = [5, 10, 15];
  static const _modes = <(String, String, IconData)>[
    ('mixed', 'مختلط', Icons.auto_awesome_rounded),
    ('mcq', 'اختيارات', Icons.checklist_rounded),
    ('tf', 'صح / خطأ', Icons.flaky_rounded),
    ('written', 'كتابي', Icons.edit_note_rounded),
  ];

  @override
  void initState() {
    super.initState();
    if (widget.serverQuizzes.isNotEmpty) {
      _selectedServerQuizId = widget.serverQuizzes.first.id;
    }
  }

  IconData _subjectIcon(String s) {
    if (s.contains('الإسلامية')) return Icons.menu_book_rounded;
    if (s.contains('العربية')) return Icons.translate_rounded;
    if (s.contains('الإنكليزية')) return Icons.language_rounded;
    if (s.contains('الأحياء')) return Icons.biotech_rounded;
    if (s.contains('الرياضيات')) return Icons.calculate_rounded;
    if (s.contains('الفيزياء')) return Icons.bolt_rounded;
    if (s.contains('الكيمياء')) return Icons.science_rounded;
    return Icons.school_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    final counts = _countsBySubject.putIfAbsent(
      _subject,
      () => LocalBankExporter.chapterCountsForSubject(_subject),
    );
    final allTopics = counts.keys.toList();
    final filteredTopics = _topicQuery.trim().isEmpty
        ? allTopics
        : allTopics
              .where(
                (t) =>
                    t.toLowerCase().contains(_topicQuery.trim().toLowerCase()),
              )
              .toList();

    final availableCount = _selectedTopic == null
        ? counts.values.fold<int>(0, (sum, count) => sum + count)
        : counts[_selectedTopic] ?? 0;
    final effectiveCount = availableCount < _questionCount
        ? availableCount
        : _questionCount;

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            Center(
              child: Container(
                width: 44,
                height: 4.5,
                decoration: BoxDecoration(
                  color: c.border,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
              child: Row(
                children: [
                  c.tileIcon(
                    widget.solo
                        ? Icons.tune_rounded
                        : widget.isRandom
                        ? Icons.radar_rounded
                        : Icons.people_outline_rounded,
                    c.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.solo
                              ? 'اختبار مخصّص'
                              : widget.isRandom
                              ? 'إعداد البحث العشوائي'
                              : 'تحدي ضد ${widget.opponentName ?? 'صديق'}',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w900,
                            color: c.text,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'اختر المادة ونمط الأسئلة ووقت الجولة',
                          style: TextStyle(fontSize: 12, color: c.muted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.close_rounded, color: c.muted),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: c.border),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.serverQuizzes.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: c.bg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: c.border),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _SegButton(
                                label: 'تحدي عشوائي سريع',
                                selected: !_useServerQuiz,
                                colors: c,
                                onTap: () =>
                                    setState(() => _useServerQuiz = false),
                              ),
                            ),
                            Expanded(
                              child: _SegButton(
                                label:
                                    'بطولة رسمية (${widget.serverQuizzes.length})',
                                selected: _useServerQuiz,
                                colors: c,
                                onTap: () =>
                                    setState(() => _useServerQuiz = true),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (_useServerQuiz && widget.serverQuizzes.isNotEmpty) ...[
                      Text(
                        'اختر البطولة الرسمية:',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          color: c.text,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...widget.serverQuizzes.map((q) {
                        final sel = _selectedServerQuizId == q.id;
                        return InkWell(
                          onTap: () =>
                              setState(() => _selectedServerQuizId = q.id),
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: sel ? c.primarySoft : c.bg,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: sel ? c.primary : c.border,
                                width: sel ? 1.6 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.emoji_events_rounded,
                                  color: sel ? c.primary : c.muted,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        q.title,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: c.text,
                                        ),
                                      ),
                                      Text(
                                        '${q.questions.length} سؤال · ${q.mins} دقيقة',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: c.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  sel
                                      ? Icons.radio_button_checked
                                      : Icons.radio_button_unchecked,
                                  color: sel ? c.primary : c.muted,
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ] else ...[
                      Text(
                        '1. المادة الدراسية',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          color: c.text,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height:
                            24 +
                            MediaQuery.textScalerOf(context).scale(12.5) * 2,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: LocalBankExporter.allSevenSubjects.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (_, i) {
                            final subj = LocalBankExporter.allSevenSubjects[i];
                            final sel = _subject == subj;
                            return InkWell(
                              onTap: () => setState(() {
                                _subject = subj;
                                _selectedTopic = null;
                                _topicQuery = '';
                              }),
                              borderRadius: BorderRadius.circular(14),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: sel ? c.primary : c.bg,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: sel ? c.primary : c.border,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      _subjectIcon(subj),
                                      size: 16,
                                      color: sel ? c.onPrimary : c.primary,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      subj,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: sel ? c.onPrimary : c.text,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Text(
                            '2. الموضوع / الفصل',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: c.text,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            'عشوائي من $availableCount سؤال',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: c.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (allTopics.length > 6) ...[
                        TextField(
                          onChanged: (v) => setState(() => _topicQuery = v),
                          decoration: InputDecoration(
                            hintText: 'ابحث عن موضوع…',
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              size: 19,
                            ),
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            filled: true,
                            fillColor: c.bg,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: c.border),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 135),
                        child: SingleChildScrollView(
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              _TopicPill(
                                label: 'كل المواضيع (مختلط)',
                                selected: _selectedTopic == null,
                                colors: c,
                                onTap: () =>
                                    setState(() => _selectedTopic = null),
                              ),
                              ...filteredTopics.map(
                                (t) => _TopicPill(
                                  label: t,
                                  selected: _selectedTopic == t,
                                  colors: c,
                                  onTap: () =>
                                      setState(() => _selectedTopic = t),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        '3. عدد الأسئلة العشوائية',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          color: c.text,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: _counts.map((cnt) {
                          final sel = _questionCount == cnt;
                          return Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 3,
                              ),
                              child: InkWell(
                                onTap: () =>
                                    setState(() => _questionCount = cnt),
                                borderRadius: BorderRadius.circular(14),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 11,
                                  ),
                                  decoration: BoxDecoration(
                                    color: sel ? c.primary : c.bg,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: sel ? c.primary : c.border,
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      '$cnt سؤال',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                        color: sel ? c.onPrimary : c.text,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        '4. نمط الأسئلة',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          color: c.text,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: _modes.map((m) {
                          final sel = _mode == m.$1;
                          return Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 3,
                              ),
                              child: InkWell(
                                onTap: () => setState(() => _mode = m.$1),
                                borderRadius: BorderRadius.circular(14),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: sel ? c.primarySoft : c.bg,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: sel ? c.primary : c.border,
                                      width: sel ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      Icon(
                                        m.$3,
                                        size: 18,
                                        color: sel ? c.primary : c.muted,
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        m.$2,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: sel ? c.primary : c.text,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        '5. وقت الجولة',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          color: c.text,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: _durations.map((d) {
                          final sel = _mins == d;
                          return Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 3,
                              ),
                              child: InkWell(
                                onTap: () => setState(() => _mins = d),
                                borderRadius: BorderRadius.circular(14),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: sel ? c.primarySoft : c.bg,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: sel ? c.primary : c.border,
                                      width: sel ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      '$d دقائق',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12.5,
                                        color: sel ? c.primary : c.text,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
              child: ElevatedButton.icon(
                onPressed: (!_useServerQuiz && availableCount == 0)
                    ? null
                    : () {
                        if (_useServerQuiz && widget.serverQuizzes.isNotEmpty) {
                          final chosen = widget.serverQuizzes.firstWhere(
                            (q) => q.id == _selectedServerQuizId,
                            orElse: () => widget.serverQuizzes.first,
                          );
                          Navigator.pop(context, chosen);
                          return;
                        }
                        final built = LocalBankExporter.buildCustomOnlineQuiz(
                          subject: _subject,
                          chapters: _selectedTopic == null
                              ? const []
                              : [_selectedTopic!],
                          fullChapter: _selectedTopic == null,
                          durationMins: _mins,
                          questionCount: _questionCount,
                          mode: _mode,
                        );
                        if (built.questions.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'لا توجد أسئلة متجانسة كافية. اختر فصلاً أوسع أو النمط المختلط.',
                              ),
                            ),
                          );
                          return;
                        }
                        Navigator.pop(context, built);
                      },
                icon: Icon(
                  widget.solo
                      ? Icons.play_arrow_rounded
                      : widget.isRandom
                      ? Icons.search_rounded
                      : Icons.send_rounded,
                ),
                label: Text(
                  _useServerQuiz
                      ? 'بدء التحدي في البطولة'
                      : "${widget.solo
                            ? 'ابدأ الاختبار'
                            : widget.isRandom
                            ? 'بدء البحث'
                            : 'إرسال التحدي'} ($effectiveCount سؤال · $_mins د)",
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 14.5,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 52),
                  shape: const StadiumBorder(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SegButton extends StatelessWidget {
  const _SegButton({
    required this.label,
    required this.selected,
    required this.colors,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final AppThemeColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: selected ? colors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: selected ? colors.onPrimary : colors.text,
            ),
          ),
        ),
      ),
    );
  }
}

class _TopicPill extends StatelessWidget {
  const _TopicPill({
    required this.label,
    required this.selected,
    required this.colors,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final AppThemeColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? colors.primarySoft : colors.bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? colors.primary : colors.border,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? colors.primary : colors.text,
          ),
        ),
      ),
    );
  }
}
