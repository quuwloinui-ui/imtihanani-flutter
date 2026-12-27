part of 'booklet_qa_widgets.dart';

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
    final remaining = controller.remainingForSubject(controller.uploadSubject);
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: ExpansionTile(
        initiallyExpanded: false,
        leading: Icon(Icons.auto_awesome_rounded, color: colors.primary),
        title: const Text(
          'رفع ملزمة واستخراج أسئلة للبنك (حتى 5000 سؤال/مادة)',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
        subtitle: Text(
          'المتبقي في ${controller.uploadSubject}: $remaining سؤال من ${controller.maxPerSubject}',
          style: TextStyle(fontSize: 12, color: colors.muted),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: controller.uploadSubject,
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
                        initialValue: controller.extractCount,
                        decoration: const InputDecoration(labelText: 'الدفعة'),
                        items: const [10, 20, 30, 40, 50, 60]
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
                      : 'رفع ملف الملزمة (PDF / TXT حتى 500 ميغا)'),
                ),
                const SizedBox(height: 6),
                Text(
                  '✨ تُقسّم الملزمة تلقائياً إلى فصول ومواضيع وبالأنماط الأربعة (اختياري، صح/خطأ، ملء فراغ، مقالي) بدون اختيار يدوي.',
                  style: TextStyle(fontSize: 11.5, color: colors.muted),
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
                if (controller.uploadProgressText != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    controller.uploadProgressText!,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: colors.primary),
                  ),
                ],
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
                      ? 'جارٍ الاستخراج والتصنيف التلقائي…'
                      : 'رفع واستخراج الأسئلة تلقائياً'),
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
    this.canManage = false,
    this.onEdit,
    this.onDelete,
  });

  final AppThemeColors colors;
  final int index;
  final BankQuestionModel question;
  final bool selfQuizMode;
  final bool revealed;
  final int? pickedOption;
  final VoidCallback onReveal;
  final void Function(int optionIndex) onPickOption;
  final bool canManage;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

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
                if (canManage) ...[
                  IconButton(
                    tooltip: 'تعديل السؤال',
                    icon: Icon(Icons.edit_outlined,
                        size: 20, color: colors.primary),
                    onPressed: onEdit,
                    visualDensity: VisualDensity.compact,
                  ),
                  IconButton(
                    tooltip: 'حذف السؤال',
                    icon: Icon(Icons.delete_outline_rounded,
                        size: 20, color: colors.no),
                    onPressed: onDelete,
                    visualDensity: VisualDensity.compact,
                  ),
                ],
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
