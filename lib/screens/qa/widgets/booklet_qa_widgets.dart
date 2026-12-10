import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/quiz_model.dart';
import '../../../widgets/status_tag.dart';
import '../booklet_qa_controller.dart';

class BankInteractiveDashboard extends StatelessWidget {
  const BankInteractiveDashboard({
    super.key,
    required this.colors,
    required this.controller,
    required this.isOwner,
    required this.onAddQuestion,
  });

  final AppThemeColors colors;
  final BookletQaController controller;
  final bool isOwner;
  final VoidCallback onAddQuestion;

  @override
  Widget build(BuildContext context) {
    final total = controller.totalBankCount;
    final maxPer = controller.maxPerSubject;
    final chapters = controller.availableChapters;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: colors.gold.withValues(alpha: 0.38)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: colors.primarySoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.dashboard_customize_rounded,
                      color: colors.primary, size: 21),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'لوحة بنك الأسئلة التفاعلية',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: colors.text,
                        ),
                      ),
                      Text(
                        'الإجمالي: $total سؤال · السعة $maxPer سؤال لكل مادة',
                        style: TextStyle(fontSize: 11.5, color: colors.muted),
                      ),
                    ],
                  ),
                ),
                if (isOwner)
                  ElevatedButton.icon(
                    onPressed: controller.mutating ? null : onAddQuestion,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('إضافة سؤال',
                        style: TextStyle(fontSize: 12.5)),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            ...AppConstants.iraqi6thSubjects.map((subj) {
              final count = controller.countForSubject(subj);
              final ratio = maxPer > 0 ? (count / maxPer).clamp(0.0, 1.0) : 0.0;
              final active = controller.selectedSubject == subj;
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => controller.setSubject(active ? 'الكل' : subj),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 7),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: active ? colors.primarySoft : colors.bg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: active ? colors.primary : colors.border,
                    ),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              subj,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight:
                                    active ? FontWeight.w800 : FontWeight.w600,
                                color: active ? colors.primary : colors.text,
                              ),
                            ),
                          ),
                          Text(
                            '$count / $maxPer',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: colors.muted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 6,
                          backgroundColor: colors.border,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            active ? colors.primary : colors.gold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
            if (chapters.length > 1) ...[
              const SizedBox(height: 6),
              Text(
                'تصفية سريعة حسب الفصل:',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: colors.muted,
                ),
              ),
              const SizedBox(height: 6),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: chapters.map((ch) {
                    final active = controller.selectedChapter == ch;
                    return Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: ChoiceChip(
                        label: Text(ch, style: const TextStyle(fontSize: 12)),
                        selected: active,
                        onSelected: (_) => controller.setChapter(ch),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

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
                      ? 'جارٍ الاستخراج والحفظ في البنك…'
                      : 'استخراج وإضافة الأسئلة للبنك'),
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

class BankQuestionEditorSheet extends StatefulWidget {
  const BankQuestionEditorSheet({
    super.key,
    required this.colors,
    required this.initialSubject,
    this.existing,
    required this.onSave,
  });

  final AppThemeColors colors;
  final String initialSubject;
  final BankQuestionModel? existing;
  final Future<bool> Function(Map<String, dynamic> payload) onSave;

  static Future<void> show(
    BuildContext context, {
    required AppThemeColors colors,
    required String initialSubject,
    BankQuestionModel? existing,
    required Future<bool> Function(Map<String, dynamic> payload) onSave,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BankQuestionEditorSheet(
        colors: colors,
        initialSubject: initialSubject,
        existing: existing,
        onSave: onSave,
      ),
    );
  }

  @override
  State<BankQuestionEditorSheet> createState() =>
      _BankQuestionEditorSheetState();
}

class _BankQuestionEditorSheetState extends State<BankQuestionEditorSheet> {
  late String _subject;
  late String _type;
  late int _ans;
  late final TextEditingController _chapterCtrl;
  late final TextEditingController _textCtrl;
  late final TextEditingController _answerCtrl;
  late final TextEditingController _ptsCtrl;
  late final List<TextEditingController> _optCtrls;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _subject = (e != null && AppConstants.iraqi6thSubjects.contains(e.subject))
        ? e.subject
        : (AppConstants.iraqi6thSubjects.contains(widget.initialSubject)
            ? widget.initialSubject
            : AppConstants.iraqi6thSubjects.first);
    _type = e?.type == 'written' ? 'written' : 'mcq';
    _ans = (e?.correctIndex ?? 0).clamp(0, 3);
    _chapterCtrl = TextEditingController(text: e?.chapter ?? 'الفصل الأول');
    _textCtrl = TextEditingController(text: e?.text ?? '');
    _answerCtrl = TextEditingController(text: e?.modelAnswer ?? '');
    _ptsCtrl = TextEditingController(text: '${e?.points ?? 10}');
    _optCtrls = List.generate(
      4,
      (i) => TextEditingController(
        text: (e != null && i < e.options.length) ? e.options[i] : '',
      ),
    );
  }

  @override
  void dispose() {
    _chapterCtrl.dispose();
    _textCtrl.dispose();
    _answerCtrl.dispose();
    _ptsCtrl.dispose();
    for (final c in _optCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final qText = _textCtrl.text.trim();
    if (qText.isEmpty) {
      showAppToast(context, 'اكتب نص السؤال أولاً', isError: true);
      return;
    }
    final opts = _type == 'mcq'
        ? _optCtrls
            .map((c) => c.text.trim())
            .where((s) => s.isNotEmpty)
            .toList()
        : <String>[];
    if (_type == 'mcq' && opts.length < 2) {
      showAppToast(context, 'أدخل خيارين على الأقل للسؤال', isError: true);
      return;
    }

    setState(() => _saving = true);
    final payload = <String, dynamic>{
      if (widget.existing != null) 'id': widget.existing!.id,
      'subject': _subject,
      'chapter': _chapterCtrl.text.trim().isEmpty
          ? 'عام'
          : _chapterCtrl.text.trim(),
      'type': _type,
      't': qText,
      'opts': opts,
      'ans': _ans.clamp(0, opts.isEmpty ? 0 : opts.length - 1),
      'modelAnswer': _answerCtrl.text.trim(),
      'pts': int.tryParse(_ptsCtrl.text.trim()) ?? 10,
    };
    final ok = await widget.onSave(payload);
    if (mounted) {
      setState(() => _saving = false);
      if (ok) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        margin: EdgeInsets.only(top: 40, bottom: bottom),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(color: c.border),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.existing == null
                          ? 'إضافة سؤال جديد للبنك'
                          : 'تعديل سؤال في البنك',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: c.text,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: _subject,
                decoration: const InputDecoration(labelText: 'المادة الدراسية'),
                items: AppConstants.iraqi6thSubjects
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _subject = v);
                },
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _chapterCtrl,
                      decoration: const InputDecoration(labelText: 'الفصل'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _ptsCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'الدرجة'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'mcq', label: Text('اختيار من متعدد')),
                  ButtonSegment(value: 'written', label: Text('سؤال كتابي')),
                ],
                selected: {_type},
                onSelectionChanged: (s) => setState(() => _type = s.first),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _textCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'نص السؤال',
                  alignLabelWithHint: true,
                ),
              ),
              if (_type == 'mcq') ...[
                const SizedBox(height: 10),
                Text(
                  'الخيارات (حدد الإجابة الصحيحة):',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: c.muted,
                  ),
                ),
                const SizedBox(height: 6),
                for (int i = 0; i < 4; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Radio<int>(
                          value: i,
                          groupValue: _ans,
                          onChanged: (v) {
                            if (v != null) setState(() => _ans = v);
                          },
                        ),
                        Expanded(
                          child: TextField(
                            controller: _optCtrls[i],
                            decoration: InputDecoration(
                              labelText: 'الخيار ${i + 1}',
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              const SizedBox(height: 8),
              TextField(
                controller: _answerCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'الحل النموذجي / الشرح من الملزمة',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: _saving ? null : _submit,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.save_rounded),
                label: Text(_saving
                    ? 'جاري الحفظ...'
                    : (widget.existing == null
                        ? 'إضافة للبنك'
                        : 'حفظ التعديلات')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


class SoloChallengeQuestionCard extends StatefulWidget {
  const SoloChallengeQuestionCard({
    super.key,
    required this.colors,
    required this.controller,
    required this.canManage,
    this.onEdit,
    this.onDelete,
  });

  final AppThemeColors colors;
  final BookletQaController controller;
  final bool canManage;
  final void Function(BankQuestionModel q)? onEdit;
  final void Function(BankQuestionModel q)? onDelete;

  @override
  State<SoloChallengeQuestionCard> createState() =>
      _SoloChallengeQuestionCardState();
}

class _SoloChallengeQuestionCardState extends State<SoloChallengeQuestionCard> {
  final TextEditingController _writtenCtrl = TextEditingController();
  String _lastQId = '';

  @override
  void dispose() {
    _writtenCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    final ctrl = widget.controller;
    final q = ctrl.currentQuestion;
    if (q == null) return const SizedBox.shrink();

    if (_lastQId != q.id) {
      _lastQId = q.id;
      _writtenCtrl.clear();
    }

    final total =
        ctrl.totalFiltered > 0 ? ctrl.totalFiltered : ctrl.questions.length;
    final currentNum = ctrl.currentIndex + 1;
    final graded = ctrl.gradedResults[q.id];
    final answered = ctrl.isQuestionAnswered(q.id);
    final isCorrect = graded?['correct'] == true;
    final feedback = (graded?['feedback'] ?? '').toString();
    final serverCorrectIdx = (graded?['correctIndex'] as num?)?.toInt();
    final correctIdx = serverCorrectIdx ?? q.correctIndex;
    final picked = ctrl.pickedOpt[q.id];
    final hasNext =
        ctrl.currentIndex + 1 < ctrl.questions.length || ctrl.hasMore;

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: c.primary.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                StatusTag('⚡ تحدي فردي · س$currentNum من $total',
                    tone: TagTone.primary),
                const Spacer(),
                StatusTag('🔥 ${ctrl.streak}', tone: TagTone.orange),
                const SizedBox(width: 6),
                StatusTag('✓ ${ctrl.sessionCorrect}/${ctrl.sessionAnswered}',
                    tone: TagTone.green),
              ],
            ),
            if (ctrl.srsDueCount > 0 || ctrl.wrongCountFor(q.id) > 0) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (ctrl.wrongCountFor(q.id) > 0)
                    StatusTag(
                      '🔁 تكرار متباعد (أخطأت سابقاً ${ctrl.wrongCountFor(q.id)}×)',
                      tone: TagTone.red,
                    ),
                  if (ctrl.srsDueCount > 0)
                    FilterChip(
                      selected: ctrl.srsDueOnly,
                      label: Text(
                        'مراجعة أخطائي (${ctrl.srsDueCount})',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      visualDensity: VisualDensity.compact,
                      onSelected: ctrl.setSrsDueOnly,
                    ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: total > 0 ? (currentNum / total).clamp(0.0, 1.0) : 0.0,
                minHeight: 7,
                backgroundColor: c.primarySoft,
                color: c.primary,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                StatusTag(q.subject, tone: TagTone.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    q.chapter,
                    style: TextStyle(
                        fontSize: 12,
                        color: c.muted,
                        fontWeight: FontWeight.w700),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (widget.canManage) ...[
                  IconButton(
                    tooltip: 'تعديل السؤال',
                    icon: Icon(Icons.edit_outlined, size: 20, color: c.primary),
                    onPressed:
                        widget.onEdit != null ? () => widget.onEdit!(q) : null,
                    visualDensity: VisualDensity.compact,
                  ),
                  IconButton(
                    tooltip: 'حذف السؤال',
                    icon: Icon(Icons.delete_outline_rounded,
                        size: 20, color: c.no),
                    onPressed: widget.onDelete != null
                        ? () => widget.onDelete!(q)
                        : null,
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            Text(
              q.text,
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: c.text,
                  height: 1.5),
            ),
            const SizedBox(height: 14),
            if (q.options.isNotEmpty) ...[
              ...q.options.asMap().entries.map((opt) {
                final i = opt.key;
                final isThisCorrect = answered && i == correctIdx;
                final isThisPicked = picked == i;
                Color border = c.border;
                Color bg = c.surface;
                if (isThisCorrect) {
                  border = c.ok;
                  bg = c.okBg;
                } else if (answered && isThisPicked && !isThisCorrect) {
                  border = c.no;
                  bg = c.noBg;
                }
                return InkWell(
                  onTap: (!answered && !ctrl.checking)
                      ? () => ctrl.submitSoloMcq(q, i)
                      : null,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                          color: border, width: isThisCorrect ? 1.8 : 1),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            opt.value,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: isThisPicked || isThisCorrect
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: c.text,
                            ),
                          ),
                        ),
                        if (isThisCorrect)
                          Icon(Icons.check_circle_rounded,
                              color: c.ok, size: 20)
                        else if (answered && isThisPicked && !isThisCorrect)
                          Icon(Icons.cancel_rounded, color: c.no, size: 20),
                      ],
                    ),
                  ),
                );
              }),
            ] else ...[
              if (!answered) ...[
                TextField(
                  controller: _writtenCtrl,
                  maxLines: 3,
                  enabled: !ctrl.checking,
                  decoration: const InputDecoration(
                    labelText: 'اكتب إجابتك هنا للتصحيح الفوري…',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: ctrl.checking
                            ? null
                            : () =>
                                ctrl.submitSoloWritten(q, _writtenCtrl.text),
                        icon: ctrl.checking
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.auto_awesome_rounded, size: 18),
                        label: Text(
                            ctrl.checking ? 'جارٍ التصحيح…' : 'تصحيح إجابتي'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed:
                          ctrl.checking ? null : () => ctrl.giveUpSolo(q),
                      icon: const Icon(Icons.visibility_rounded, size: 18),
                      label: const Text('الحل'),
                    ),
                  ],
                ),
              ],
            ],
            if (ctrl.checking && q.options.isNotEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (answered) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isCorrect ? c.okBg : c.noBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                      color: (isCorrect ? c.ok : c.no).withValues(alpha: 0.45)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isCorrect
                          ? 'أحسنت! إجابة صحيحة ✓ (+${graded?['score'] ?? q.points} نقطة)'
                          : 'تحتاج مراجعة · تم تسجيل الخطأ في ملفك للذكاء الاصطناعي',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: isCorrect ? c.ok : c.no,
                      ),
                    ),
                    if (feedback.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        feedback,
                        style: TextStyle(
                            fontSize: 13.5, color: c.text, height: 1.5),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                if (ctrl.currentIndex > 0)
                  OutlinedButton.icon(
                    onPressed: ctrl.prevSoloQuestion,
                    icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                    label: const Text('السابق'),
                  ),
                if (ctrl.currentIndex > 0) const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: (answered && hasNext && !ctrl.loadingMore)
                        ? ctrl.nextSoloQuestion
                        : null,
                    icon: ctrl.loadingMore
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.arrow_back_rounded, size: 18),
                    label: Text(
                      !answered
                          ? 'أجب عن السؤال أولاً'
                          : (hasNext
                              ? 'السؤال التالي'
                              : 'أكملت جميع الأسئلة المتاحة 🎉'),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
