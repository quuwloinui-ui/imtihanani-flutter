import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/quiz_model.dart';
import '../../../widgets/status_tag.dart';
import '../booklet_qa_controller.dart';

class BookletManagerUploadCard extends StatelessWidget {
  const BookletManagerUploadCard({
    super.key,
    required this.colors,
    required this.controller,
    required this.chapterCtrl,
    required this.textCtrl,
    required this.onPickPdf,
    required this.onExtract,
  });

  final AppThemeColors colors;
  final BookletQaController controller;
  final TextEditingController chapterCtrl;
  final TextEditingController textCtrl;
  final VoidCallback onPickPdf;
  final VoidCallback onExtract;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: ExpansionTile(
        initiallyExpanded: true,
        leading: Icon(Icons.auto_awesome_rounded, color: colors.primary),
        title: const Text(
          'رفع ملزمة كاملة واستخراج س&ج بالذكاء الاصطناعي',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          'يستخرج الذكاء الاصطناعي كل سؤال وجوابه النموذجي من الملزمة ويعممها للطلاب',
          style: TextStyle(fontSize: 12, color: colors.muted),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  value: controller.uploadSubject,
                  decoration:
                      const InputDecoration(labelText: 'المادة الدراسية'),
                  items: AppConstants.iraqi6thSubjects
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) => controller.setUploadSubject(
                      v ?? AppConstants.iraqi6thSubjects.first),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: chapterCtrl,
                        decoration: const InputDecoration(
                            labelText: 'الفصل / الموضوع (اختياري)'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        value: controller.extractCount,
                        decoration: const InputDecoration(labelText: 'العدد'),
                        items: const [10, 20, 40, 60, 100, 200, 500, 1000, 2000, 4000]
                            .map((n) =>
                                DropdownMenuItem(value: n, child: Text('$n س')))
                            .toList(),
                        onChanged: (v) => controller.setExtractCount(v ?? 20),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: controller.extracting ? null : onPickPdf,
                  icon: const Icon(Icons.picture_as_pdf_rounded),
                  label: Text(controller.pdfName != null
                      ? 'تم اختيار: ${controller.pdfName}'
                      : 'رفع ملف الملزمة (PDF)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: textCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'أو الصق نص الملزمة هنا',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: controller.extracting ? null : onExtract,
                  icon: controller.extracting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.auto_fix_high_rounded),
                  label: Text(controller.extracting
                      ? (controller.extractProgress.isNotEmpty ? controller.extractProgress : 'جارٍ الاستخراج والتعميم…')
                      : 'استخراج وتعميم الأسئلة والأجوبة'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class BookletQaCard extends StatelessWidget {
  const BookletQaCard({
    super.key,
    required this.colors,
    required this.index,
    required this.question,
    required this.selfQuizMode,
    required this.revealed,
    required this.pickedOption,
    required this.onReveal,
    required this.onPickOption,
  });

  final AppThemeColors colors;
  final int index;
  final BankQuestionModel question;
  final bool selfQuizMode;
  final bool revealed;
  final int? pickedOption;
  final VoidCallback onReveal;
  final void Function(int optionIndex) onPickOption;

  @override
  Widget build(BuildContext context) {
    final isRevealed = !selfQuizMode || revealed;
    final ansText = question.modelAnswer.isNotEmpty
        ? question.modelAnswer
        : (question.correctIndex >= 0 &&
                question.correctIndex < question.options.length
            ? question.options[question.correctIndex]
            : 'راجع الملزمة');

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                StatusTag('س$index · ${question.subject}',
                    tone: TagTone.primary),
                const SizedBox(width: 6),
                if (question.chapter.isNotEmpty)
                  Expanded(
                    child: Text(
                      question.chapter,
                      style: TextStyle(
                          fontSize: 12,
                          color: colors.muted,
                          fontWeight: FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              question.text,
              style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: colors.text,
                  height: 1.45),
            ),
            if (question.options.isNotEmpty) ...[
              const SizedBox(height: 10),
              ...question.options.asMap().entries.map((opt) {
                final i = opt.key;
                final isCorrect = i == question.correctIndex;
                final isPicked = pickedOption == i;
                Color border = colors.border;
                Color bg = colors.surface;
                if (isRevealed && isCorrect) {
                  border = colors.ok;
                  bg = colors.okBg;
                } else if (isPicked && !isCorrect && selfQuizMode) {
                  border = colors.no;
                  bg = colors.noBg;
                }
                return InkWell(
                  onTap: selfQuizMode ? () => onPickOption(i) : null,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: border),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(opt.value,
                              style: TextStyle(
                                  fontSize: 13.5, color: colors.text)),
                        ),
                        if (isRevealed && isCorrect)
                          Icon(Icons.check_circle_rounded,
                              color: colors.ok, size: 18),
                      ],
                    ),
                  ),
                );
              }),
            ],
            if (!isRevealed)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: onReveal,
                  icon: const Icon(Icons.visibility_rounded, size: 18),
                  label: const Text('إظهار الجواب النموذجي'),
                ),
              )
            else ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.okBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colors.ok.withValues(alpha: 0.35)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('الجواب النموذجي من الملزمة:',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: colors.ok)),
                    const SizedBox(height: 4),
                    Text(ansText,
                        style: TextStyle(
                            fontSize: 13.5, color: colors.text, height: 1.45)),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
