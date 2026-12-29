import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/quiz_model.dart';
import '../../../widgets/status_tag.dart';
import '../self_test_controller.dart';

class SelfTestSubjectListView extends StatelessWidget {
  const SelfTestSubjectListView({
    super.key,
    required this.colors,
    required this.subjects,
    required this.onSelectSubject,
  });

  final AppThemeColors colors;
  final Map<String, List<BankQuestionModel>> subjects;
  final void Function(String name) onSelectSubject;

  @override
  Widget build(BuildContext context) {
    final allNames = <String>{
      ...AppConstants.iraqi6thSubjects,
      ...subjects.keys,
    }.toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Text(
          'مواد السادس إعدادي (العراق) — أسئلة دائمة من الملازم (اختيارات، كتابة، صوتيات):',
          style: TextStyle(color: colors.muted, fontSize: 13),
        ),
        const SizedBox(height: 8),
        ...allNames.map((name) {
          final list = subjects[name] ?? const [];
          return Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: colors.primarySoft,
                child: Icon(Icons.menu_book_rounded, color: colors.primary),
              ),
              title: Text(
                name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                list.isNotEmpty
                    ? '${list.length} سؤال دائم من الملزمة'
                    : 'بانتظار رفع الملزمة لهذه المادة',
                style: TextStyle(
                  color: list.isNotEmpty ? colors.ok : colors.muted,
                  fontSize: 12.5,
                ),
              ),
              trailing: list.isNotEmpty ? const Icon(Icons.chevron_left) : null,
              onTap: list.isEmpty ? null : () => onSelectSubject(name),
            ),
          );
        }),
      ],
    );
  }
}

class SelfTestPracticeView extends StatelessWidget {
  const SelfTestPracticeView({
    super.key,
    required this.colors,
    required this.controller,
    required this.allSubjectQs,
    required this.writtenCtrl,
    required this.onNextOrRestart,
  });

  final AppThemeColors colors;
  final SelfTestController controller;
  final List<BankQuestionModel> allSubjectQs;
  final TextEditingController writtenCtrl;
  final void Function(int totalQuestions) onNextOrRestart;

  @override
  Widget build(BuildContext context) {
    if (allSubjectQs.isEmpty) return const SizedBox.shrink();
    final chapters = controller.chapters;
    final qs = controller.practice;
    if (qs.isEmpty) return const SizedBox.shrink();
    final safeIdx = controller.qIndex.clamp(0, qs.length - 1);
    final q = qs[safeIdx];
    final typeLabel = switch (q.type) {
      'written' => '✍️ إجابة كتابية / صوتية',
      'voice' => '🎤 إجابة صوتية / كتابية',
      _ => '☑️ اختيارات',
    };
    final result = controller.result;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            StatusTag('سؤال ${safeIdx + 1} من ${qs.length}'),
            StatusTag(typeLabel, tone: TagTone.orange),
            StatusTag(
              '⏱ ${Formatters.formatClock(controller.qRemainingSec * 1000)}',
              tone: controller.qRemainingSec <= 60
                  ? TagTone.red
                  : TagTone.green,
            ),
            TextButton(
              onPressed: controller.clearSubject,
              child: const Text('تغيير المادة'),
            ),
          ],
        ),
        if (chapters.length > 2) ...[
          const SizedBox(height: 6),
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: chapters.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, i) => ChoiceChip(
                label: Text(chapters[i], style: const TextStyle(fontSize: 12)),
                selected: controller.selectedChapter == chapters[i],
                onSelected: (_) {
                  writtenCtrl.clear();
                  controller.selectChapter(chapters[i]);
                },
              ),
            ),
          ),
        ],
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Text(
                'الوقت: ',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: colors.muted,
                ),
              ),
              for (final m in [5, 10, 15, 20, 30])
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: ChoiceChip(
                    label: Text('$m د', style: const TextStyle(fontSize: 11.5)),
                    selected: controller.selectedMinutes == m,
                    onSelected: (_) => controller.setTimerMinutes(m),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  q.text,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: colors.text,
                  ),
                ),
                const SizedBox(height: 14),
                if (q.type == 'mcq' || q.type == 'tf')
                  for (int i = 0; i < q.options.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: InkWell(
                        onTap: () => controller.selectMcq(i),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: controller.selectedMcq == i
                                ? colors.primarySoft
                                : colors.bg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: controller.selectedMcq == i
                                  ? colors.primary
                                  : colors.border,
                              width: controller.selectedMcq == i ? 2 : 1,
                            ),
                          ),
                          child: Text(
                            q.options[i],
                            style: TextStyle(
                              fontWeight: controller.selectedMcq == i
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    )
                else ...[
                  TextField(
                    controller: writtenCtrl,
                    enabled: result == null && !controller.checking,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      hintText: 'في المسائل الرياضية اكتب الناتج النهائي فقط (أو أجب بصوتك) — وسيظهر الحل الكامل عند التحقق…',
                    ),
                  ),
                  if (controller.speechReady && result == null) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: controller.toggleVoice,
                      icon: Icon(
                        controller.listening
                            ? Icons.stop
                            : Icons.mic_none_rounded,
                      ),
                      label: Text(
                        controller.listening
                            ? '⏹ إيقاف التسجيل'
                            : '🎤 أجب بصوتك',
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 14),
                if (result == null)
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: controller.checking
                              ? null
                              : () =>
                                    controller.checkAnswer(q, writtenCtrl.text),
                          child: Text(
                            controller.checking
                                ? 'جارٍ التصحيح…'
                                : 'تحقق من إجابتي',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: controller.checking
                            ? null
                            : () => controller.revealBookletAnswer(q),
                        icon: const Icon(Icons.visibility_outlined, size: 18),
                        label: const Text('إظهار الإجابة'),
                      ),
                    ],
                  )
                else ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: result.correct ? colors.okBg : colors.noBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${result.correct ? "✅ أحسنت!" : "❌ تحتاج مراجعة"} (${result.score} / ${q.points} نقطة)',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: result.correct ? colors.ok : colors.no,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'الحل النموذجي من الملزمة:\n${result.feedback}',
                          style: TextStyle(color: colors.text),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton(
                    onPressed: () => onNextOrRestart(qs.length),
                    child: Text(
                      controller.qIndex < qs.length - 1
                          ? 'السؤال التالي'
                          : 'إعادة التدرب من البداية 🔄',
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
