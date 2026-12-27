import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/data/subject_notes_2027.dart';
import '../../core/storage/achievements_service.dart';
import '../../core/storage/notes_sr_service.dart';
import '../../widgets/celebration_overlay.dart';
import '../../core/theme/theme_provider.dart';
import '../../widgets/status_tag.dart';

class SpacedReviewScreen extends StatefulWidget {
  const SpacedReviewScreen({super.key});

  @override
  State<SpacedReviewScreen> createState() => _SpacedReviewScreenState();
}

class _SpacedReviewScreenState extends State<SpacedReviewScreen> {
  String _selectedSubject = 'الكل';
  final Set<String> _revealed = {};

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final reviewMap = NotesSpacedRepetitionService.loadMap();

    final allInSubj = _selectedSubject == 'الكل'
        ? kSubjectNotes2027
        : kSubjectNotes2027.where((n) => n.subject == _selectedSubject).toList();
    final due = NotesSpacedRepetitionService.dueNotes(
      subject: _selectedSubject == 'الكل' ? null : _selectedSubject,
    );
    final list = due.isNotEmpty ? due : allInSubj.take(15).toList();

    final hardCount =
        reviewMap.values.where((v) => v.level == 'hard').length;
    final medCount =
        reviewMap.values.where((v) => v.level == 'medium').length;
    final mastCount =
        reviewMap.values.where((v) => v.level == 'mastered').length;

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
                  Icon(Icons.psychology_rounded, color: c.primary, size: 28),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'خطة الإنقاذ والتكرار المتباعد',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 15.5,
                        color: c.text,
                      ),
                    ),
                  ),
                  StatusTag('${due.length} للمراجعة', tone: TagTone.primary),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'اختبر حفظك للملاحظات والقوانين الحرفية وقيّم مستواك (صعبة = غداً، متوسطة = 3 أيام، أتقنتها = أسبوع).',
                style: TextStyle(fontSize: 12.5, color: c.muted),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  StatusTag('صعبة: $hardCount', tone: TagTone.red),
                  StatusTag('متوسطة: $medCount', tone: TagTone.orange),
                  StatusTag('متقنة: $mastCount', tone: TagTone.green),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: ['الكل', ...kSevenSubjects].map((s) {
              return Padding(
                padding: const EdgeInsets.only(left: 6),
                child: ChoiceChip(
                  label: Text(s, style: const TextStyle(fontSize: 12)),
                  selected: _selectedSubject == s,
                  onSelected: (_) => setState(() => _selectedSubject = s),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        ...list.map((n) {
          final isRev = _revealed.contains(n.id);
          final state = reviewMap[n.id];
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      StatusTag(n.subject, tone: TagTone.primary),
                      const SizedBox(width: 6),
                      if (state != null)
                        StatusTag(
                          state.level == 'hard'
                              ? 'صعبة'
                              : (state.level == 'medium' ? 'متوسطة' : 'متقنة'),
                          tone: state.level == 'hard'
                              ? TagTone.red
                              : (state.level == 'medium'
                                  ? TagTone.orange
                                  : TagTone.green),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    n.title,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: c.text,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (!isRev)
                    OutlinedButton.icon(
                      onPressed: () => setState(() => _revealed.add(n.id)),
                      icon: const Icon(Icons.visibility_rounded, size: 18),
                      label: const Text('أظهر الملاحظة / القانون الكامل'),
                    )
                  else ...[
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: c.bg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.border),
                      ),
                      child: SelectableText(
                        n.content,
                        style: TextStyle(
                            fontSize: 13, height: 1.6, color: c.text),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () async {
                              await NotesSpacedRepetitionService.rateNote(
                                  n.id, 'hard');
                              final unlocked = await AchievementsService.incrementMetric('notes_reviewed');
                              if (mounted) {
                                setState(() {});
                                if (context.mounted && unlocked.isNotEmpty) {
                                  await showAchievementCelebration(context, unlocked.first);
                                }
                              }
                            },
                            child: const Text('صعبة (غداً)',
                                style: TextStyle(fontSize: 11.5)),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () async {
                              await NotesSpacedRepetitionService.rateNote(
                                  n.id, 'medium');
                              final unlocked = await AchievementsService.incrementMetric('notes_reviewed');
                              if (mounted) {
                                setState(() {});
                                if (context.mounted && unlocked.isNotEmpty) {
                                  await showAchievementCelebration(context, unlocked.first);
                                }
                              }
                            },
                            child: const Text('متوسطة (3 أيام)',
                                style: TextStyle(fontSize: 11.5)),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () async {
                              await NotesSpacedRepetitionService.rateNote(
                                  n.id, 'mastered');
                              final unlocked = await AchievementsService.incrementMetric('notes_reviewed');
                              if (mounted) {
                                setState(() {});
                                if (context.mounted && unlocked.isNotEmpty) {
                                  await showAchievementCelebration(context, unlocked.first);
                                }
                              }
                            },
                            child: const Text('أتقنتها',
                                style: TextStyle(fontSize: 11.5)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}
