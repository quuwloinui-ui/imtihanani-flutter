import '../grading_paper_controller.dart';

import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/exam_model.dart';
import '../../../widgets/status_tag.dart';

class GradingScoringCard extends StatelessWidget {
  const GradingScoringCard({
    super.key,
    required this.exam,
    required this.colors,
    required this.themeProvider,
    required this.canEdit,
    required this.saving,
    required this.speechAvailable,
    required this.listening,
    required this.scoreControllers,
    required this.commentController,
    required this.newPhraseController,
    required this.onAppendComment,
    required this.onToggleDictation,
    required this.onAddPhrase,
    required this.onSave,
  });

  final ExamModel exam;
  final AppThemeColors colors;
  final ThemeProvider themeProvider;
  final bool canEdit;
  final bool saving;
  final bool speechAvailable;
  final bool listening;
  final List<TextEditingController> scoreControllers;
  final TextEditingController commentController;
  final TextEditingController newPhraseController;
  final ValueChanged<String> onAppendComment;
  final VoidCallback onToggleDictation;
  final VoidCallback onAddPhrase;
  final ValueChanged<bool> onSave;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(
                'الدرجات',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: colors.text,
                ),
              ),
              Builder(
                builder: (_) {
                  double sum = 0;
                  for (
                    var index = 0;
                    index < scoreControllers.length;
                    index++
                  ) {
                    final value =
                        GradingPaperController.parseScore(
                          scoreControllers[index].text.trim(),
                        ) ??
                        0;
                    sum += value.clamp(0.0, exam.qs[index].max);
                  }
                  return StatusTag(
                    'المجموع: ${Formatters.formatNum(sum)} / ${Formatters.formatNum(exam.maxScore)}',
                    tone: TagTone.primary,
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (var index = 0; index < exam.qs.length; index++) ...[
            Text(
              '${exam.qs[index].n} (من ${Formatters.formatNum(exam.qs[index].max)})',
              style: TextStyle(fontWeight: FontWeight.w600, color: colors.text),
            ),
            const SizedBox(height: 4),
            TextField(
              controller: scoreControllers[index],
              textInputAction: index + 1 < exam.qs.length
                  ? TextInputAction.next
                  : TextInputAction.done,
              decoration: InputDecoration(
                hintText:
                    'من 0 إلى ${Formatters.formatNum(exam.qs[index].max)}',
                errorText:
                    scoreControllers[index].text.isNotEmpty &&
                        (GradingPaperController.parseScore(
                                  scoreControllers[index].text,
                                ) ??
                                double.infinity) >
                            exam.qs[index].max
                    ? 'تحقق من الدرجة'
                    : null,
              ),
              enabled: canEdit,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
            ),
            if (canEdit)
              Wrap(
                spacing: 4,
                children: [
                  for (final label in ['كاملة', 'صفر', '+0.5', '−0.5'])
                    TextButton(
                      onPressed: () {
                        final input = scoreControllers[index];
                        final max = exam.qs[index].max;
                        final old =
                            GradingPaperController.parseScore(input.text) ?? 0;
                        final value = label == 'كاملة'
                            ? max
                            : label == 'صفر'
                            ? 0.0
                            : (old + (label == '+0.5' ? 0.5 : -0.5)).clamp(
                                0,
                                max,
                              );
                        input.text = Formatters.formatNum(value);
                      },
                      child: Text(label, textDirection: TextDirection.ltr),
                    ),
                ],
              ),
            const SizedBox(height: 10),
          ],
          Text(
            'ملاحظة للطالب',
            style: TextStyle(fontWeight: FontWeight.w600, color: colors.text),
          ),
          const SizedBox(height: 4),
          TextField(
            controller: commentController,
            enabled: canEdit,
            maxLines: 3,
          ),
          if (canEdit) ...[
            const SizedBox(height: 12),
            Text(
              'عبارات جاهزة (اضغط لإضافتها):',
              style: TextStyle(color: colors.muted, fontSize: 12.5),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ...AppConstants.quickPhrasesDefault.map(
                  (phrase) => ActionChip(
                    label: Text(phrase, style: const TextStyle(fontSize: 12.5)),
                    onPressed: () => onAppendComment(phrase),
                  ),
                ),
                for (
                  var index = 0;
                  index < themeProvider.quickPhrases.length;
                  index++
                )
                  InputChip(
                    label: Text(
                      themeProvider.quickPhrases[index],
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    onPressed: () =>
                        onAppendComment(themeProvider.quickPhrases[index]),
                    onDeleted: () => themeProvider.removeQuickPhrase(index),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: newPhraseController,
                    maxLength: 80,
                    decoration: const InputDecoration(
                      hintText: 'أضف عبارتك الخاصة',
                      counterText: '',
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                OutlinedButton(
                  onPressed: onAddPhrase,
                  child: const Text('+ حفظ'),
                ),
                if (speechAvailable) ...[
                  const SizedBox(width: 6),
                  OutlinedButton(
                    onPressed: onToggleDictation,
                    child: Text(listening ? '⏹ إيقاف' : '🎤 إملاء'),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'عند الحفظ تُرسل الدرجة والصفحات المؤشّر عليها للطالب في تليكرام.',
              style: TextStyle(color: colors.muted, fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: saving ? null : () => onSave(false),
                    child: const Text('حفظ وإرسال'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: saving ? null : () => onSave(true),
                    child: const Text('حفظ والتالي'),
                  ),
                ),
              ],
            ),
          ] else ...[
            const SizedBox(height: 8),
            Text(
              'التصحيح يتم عبر المصحح فقط.',
              style: TextStyle(color: colors.muted, fontSize: 13),
            ),
          ],
        ],
      ),
    ),
  );
}
