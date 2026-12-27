import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/data/local_bank_exporter.dart';
import '../../core/data/subject_notes_2027.dart';
import '../../core/navigation/app_nav.dart';
import '../../core/storage/mistake_notebook_service.dart';
import '../../services/local_kb_service.dart';
import '../../services/study_pdf_service.dart';
import '../../core/theme/theme_provider.dart';
import '../../models/quiz_model.dart';
import '../../widgets/status_tag.dart';
import '../quiz/quiz_play_screen.dart';

class MistakeNotebookScreen extends StatefulWidget {
  const MistakeNotebookScreen({super.key});

  @override
  State<MistakeNotebookScreen> createState() => _MistakeNotebookScreenState();
}

class _MistakeNotebookScreenState extends State<MistakeNotebookScreen> {
  String _selectedSubject = 'الكل';
  List<MistakeItem> _items = [];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() {
      _items = MistakeNotebookService.loadAll();
    });
  }

  Future<void> _showLocalExplanation(MistakeItem m) async {
    final hits = await LocalKbService.instance.searchLocal(
      m.question,
      subjectFilter: m.subject,
      limit: 2,
    );
    if (!mounted) return;
    final c = context.read<ThemeProvider>().colors(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.58,
          maxChildSize: 0.88,
          minChildSize: 0.35,
          builder: (_, scrollCtrl) => ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
            children: [
              Row(
                children: [
                  Icon(Icons.menu_book_rounded, color: c.primary, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'الشرح وملاحظات الحل المحلية',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 15.5,
                        color: c.text,
                      ),
                    ),
                  ),
                  StatusTag(m.subject, tone: TagTone.primary),
                ],
              ),
              const SizedBox(height: 10),
              if (hits.isEmpty) ...[
                Builder(builder: (_) {
                  final fallbackNotes = kSubjectNotes2027
                      .where((n) => n.subject == m.subject)
                      .take(3)
                      .toList();
                  if (fallbackNotes.isEmpty) {
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: c.bg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: c.border),
                      ),
                      child: Text(
                        'لم يُعثر على مطابقة نصية مباشرة لهذا السؤال في المراجع المحلية.',
                        style: TextStyle(color: c.muted, fontSize: 13.5),
                      ),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'ملاحظات مركّزة لمادة ${m.subject}:',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          color: c.primary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final note in fallbackNotes)
                        Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: c.bg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: c.border),
                          ),
                          child: SelectableText(
                            '• ${note.title}\n${note.content}',
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.55,
                              color: c.text,
                            ),
                          ),
                        ),
                    ],
                  );
                }),
              ]
              else
                for (final h in hits) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: c.bg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '${LocalKbService.formatSourceLabel(h.subject, h.docType)} • صفحة ${h.pageNum}',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                            color: c.primary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SelectableText(
                          LocalKbService.extractRelevantAnswer(
                            h.rawText,
                            LocalKbService.extractKeywords(m.question),
                            maxLength: 750,
                          ),
                          style: TextStyle(
                            fontSize: 13.5,
                            height: 1.6,
                            color: c.text,
                          ),
                        ),
                        if (h.hasSolutionNotes) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: c.gold.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: c.gold.withValues(alpha: 0.35),
                              ),
                            ),
                            child: SelectableText(
                              '📌 ملاحظات الحل والتنبيهات:\n${h.solutionNotes}',
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.55,
                                color: c.text,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
            ],
          ),
        );
      },
    );
  }

  Future<void> _startMistakeQuiz(List<MistakeItem> list) async {
    if (list.isEmpty) return;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final qs = list
        .take(30)
        .map((m) => QuizQuestionModel(
              type: 'written',
              text: m.question,
              correctIndex: -1,
              modelAnswer: m.modelAnswer,
              points: 10,
              explanation: m.modelAnswer,
            ))
        .toList();
    final quiz = OnlineQuizModel(
      id: '${LocalBankExporter.localQuizPrefix}mistakes_$nowMs',
      title: 'مراجعة أخطائي ($_selectedSubject)',
      subject: _selectedSubject == 'الكل' ? list.first.subject : _selectedSubject,
      start: nowMs - 60000,
      mins: 30,
      ended: false,
      questions: qs,
    );
    await AppNav.push(context, QuizPlayScreen(quiz: quiz));
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final filtered = _selectedSubject == 'الكل'
        ? _items
        : _items.where((e) => e.subject == _selectedSubject).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [c.error.withValues(alpha: 0.14), c.surface],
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
                  Icon(Icons.auto_fix_high_rounded, color: c.error, size: 26),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'دفتر الأخطاء الذكي',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        color: c.text,
                      ),
                    ),
                  ),
                  StatusTag('${filtered.length} خطأ', tone: TagTone.red),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'أي سؤال تخطئ فيه في الاختبارات يُحفظ هنا تلقائياً، ويُحذف بعد أن تحلّه بشكل صحيح مرتين متتاليتين.',
                style: TextStyle(fontSize: 12.5, color: c.muted),
              ),
              if (filtered.isNotEmpty) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _startMistakeQuiz(filtered),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text(
                            'اختبر نفسك (${filtered.length > 30 ? 30 : filtered.length} سؤال)'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () => StudyPdfService.printMistakeNotebook(
                        _selectedSubject,
                        filtered,
                      ),
                      icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                      label: const Text('PDF'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: ['الكل', ...kSevenSubjects].map((s) {
              final active = _selectedSubject == s;
              return Padding(
                padding: const EdgeInsets.only(left: 6),
                child: ChoiceChip(
                  label: Text(s, style: const TextStyle(fontSize: 12)),
                  selected: active,
                  onSelected: (_) => setState(() => _selectedSubject = s),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                children: [
                  Icon(Icons.verified_rounded, size: 44, color: c.ok),
                  const SizedBox(height: 10),
                  Text(
                    'لا توجد أخطاء مسجّلة حالياً! استمر بهذا المستوى الرائع.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: c.text,
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          ...filtered.map((m) => Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: c.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        StatusTag(m.subject, tone: TagTone.primary),
                        const SizedBox(width: 6),
                        StatusTag('إتقان ${m.streak}/2',
                            tone: m.streak > 0 ? TagTone.green : TagTone.orange),
                        const Spacer(),
                        IconButton(
                          tooltip: 'تم الإتقان (حذف)',
                          icon: Icon(Icons.check_circle_outline_rounded,
                              color: c.ok, size: 20),
                          onPressed: () async {
                            await MistakeNotebookService.removeById(m.id);
                            _reload();
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      m.question,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: c.text,
                      ),
                    ),
                    if (m.userAnswer.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'إجابتك السابقة: ${m.userAnswer}',
                        style: TextStyle(fontSize: 12.5, color: c.error),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: c.bg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.border),
                      ),
                      child: SelectableText(
                        'الحل النموذجي:\n${m.modelAnswer}',
                        style: TextStyle(
                            fontSize: 12.5, height: 1.55, color: c.text),
                      ),
                    ),
                    if (LocalKbService.instance.isSupported) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton.icon(
                          onPressed: () => _showLocalExplanation(m),
                          icon: const Icon(Icons.menu_book_rounded, size: 17),
                          label: const Text('ملاحظات الحل من المرجع المحلي'),
                        ),
                      ),
                    ],
                  ],
                ),
              )),
      ],
    );
  }
}
