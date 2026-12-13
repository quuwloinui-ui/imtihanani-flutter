import 'dart:async';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/quiz_model.dart';
import '../../../services/ai_voice_service.dart';
import '../../../services/self_voice_recorder_service.dart';
import '../../../widgets/math_rich_text.dart';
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

  static const List<Color> _calmTints = [
    Color(0xFF2E7D6B), // أخضر هادئ
    Color(0xFF4A6FA5), // أزرق رمادي هادئ
    Color(0xFF6C638E), // لافندر مطفأ
    Color(0xFF8C7A5B), // رملي دافئ
    Color(0xFF4F7978), // تيل هادئ
    Color(0xFF7C6A76), // موف ترابي
    Color(0xFF5D7A58), // زيتوني ناعم
  ];

  static IconData _subjectIcon(String subj) {
    if (subj.contains('إسلامية')) return Icons.mosque_rounded;
    if (subj.contains('عربية')) return Icons.menu_book_rounded;
    if (subj.contains('إنكليزية')) return Icons.translate_rounded;
    if (subj.contains('أحياء')) return Icons.biotech_rounded;
    if (subj.contains('رياضيات')) return Icons.functions_rounded;
    if (subj.contains('فيزياء')) return Icons.bolt_rounded;
    if (subj.contains('كيمياء')) return Icons.science_rounded;
    return Icons.auto_stories_rounded;
  }

  void _openChaptersSheet(BuildContext context, String subj, Color tint) {
    final chapMap = controller.chaptersWithCountsFor(subj);
    final chapEntries = chapMap.entries.toList();
    final totalSubj = controller.countForSubject(subj);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.62,
          minChildSize: 0.4,
          maxChildSize: 0.88,
          expand: false,
          builder: (_, scrollCtrl) {
            return Container(
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border.all(color: colors.border),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 42,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: colors.muted.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: tint.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(_subjectIcon(subj), color: tint, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                subj,
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w900,
                                  color: colors.text,
                                ),
                              ),
                              Text(
                                '$totalSubj سؤال · ${chapEntries.length} فصول ومواضيع',
                                style: TextStyle(fontSize: 12, color: colors.muted),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: Icon(Icons.close_rounded, color: colors.muted),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: colors.border),
                  Expanded(
                    child: ListView(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                      children: [
                        // خيار المادة كاملة
                        InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () {
                            Navigator.of(ctx).pop();
                            controller.selectSubjectAndChapter(subj, 'الكل');
                          },
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 14),
                            decoration: BoxDecoration(
                              color: tint.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                  color: tint.withValues(alpha: 0.4)),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.all_inclusive_rounded,
                                    color: tint, size: 20),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'كل فصول $subj',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: colors.text,
                                    ),
                                  ),
                                ),
                                Text(
                                  '$totalSubj سؤال',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: tint,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Icon(Icons.arrow_back_ios_new_rounded,
                                    size: 14, color: tint),
                              ],
                            ),
                          ),
                        ),
                        ...chapEntries.asMap().entries.map((entry) {
                          final i = entry.key;
                          final ch = entry.value.key;
                          final cnt = entry.value.value;
                          final isSel = controller.selectedSubject == subj &&
                              controller.selectedChapter == ch;
                          return InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () {
                              Navigator.of(ctx).pop();
                              controller.selectSubjectAndChapter(subj, ch);
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 13),
                              decoration: BoxDecoration(
                                color: isSel
                                    ? tint.withValues(alpha: 0.14)
                                    : colors.bg,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: isSel ? tint : colors.border,
                                  width: isSel ? 1.6 : 1.0,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 28,
                                    height: 28,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: tint.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      '${i + 1}',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: tint,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      ch,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: colors.text,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '$cnt سؤال',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: colors.muted,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Icon(Icons.arrow_back_ios_new_rounded,
                                      size: 13, color: colors.muted),
                                ],
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = controller.totalBankCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'اختر المادة والفصل',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w900,
                        color: colors.text,
                      ),
                    ),
                    Text(
                      '$total سؤال وزاري جاهز للمذاكرة',
                      style: TextStyle(fontSize: 12, color: colors.muted),
                    ),
                  ],
                ),
              ),
              if (isOwner)
                ElevatedButton.icon(
                  onPressed: controller.mutating ? null : onAddQuestion,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('إضافة', style: TextStyle(fontSize: 12.5)),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(
          height: 106,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: AppConstants.iraqi6thSubjects.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, idx) {
              final subj = AppConstants.iraqi6thSubjects[idx];
              final count = controller.countForSubject(subj);
              final active = controller.selectedSubject == subj;
              final tint = _calmTints[idx % _calmTints.length];
              return GestureDetector(
                onTap: () => _openChaptersSheet(context, subj, tint),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  width: active ? 152 : 140,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: active
                        ? tint.withValues(alpha: 0.18)
                        : colors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: active ? tint : colors.border,
                      width: active ? 1.8 : 1.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: tint.withValues(alpha: active ? 0.14 : 0.04),
                        blurRadius: active ? 10 : 4,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: tint.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(_subjectIcon(subj),
                                color: tint, size: 18),
                          ),
                          if (active)
                            Icon(Icons.check_circle_rounded,
                                color: tint, size: 18),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            subj,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: colors.text,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            '$count سؤال',
                            style: TextStyle(
                              color: colors.muted,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        if (controller.selectedSubject != 'الكل') ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: colors.primarySoft.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${controller.selectedSubject} · ${controller.selectedChapter}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: () => controller.selectSubjectAndChapter('الكل', 'الكل'),
                icon: const Icon(Icons.close_rounded, size: 15),
                label: const Text('عرض الكل', style: TextStyle(fontSize: 12)),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 12),
      ],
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
  final AiVoiceService _voice = AiVoiceService();
  final SelfVoiceRecorderService _selfVoice = SelfVoiceRecorderService();
  String _lastQId = '';
  int _answerMode = 4; // 4: بطاقة حفظ, 5: سجّل وقارن, 0: اختيارات, 1: صح وخطأ, 2: كتابة, 3: تسميع صوتي
  bool _listening = false;
  bool _speakingQ = false;
  String? _voiceStatus;
  bool? _tfPicked;
  bool _flashcardFlipped = false;
  bool _selfRecording = false;
  bool _selfPlaying = false;
  String? _selfRecordedPath;
  double _selfSpeed = 1.0;
  int _recordSeconds = 0;
  Timer? _recTimer;
  late final ConfettiController _confetti;
  String? _cheerMessage;
  int _lastCelebratedCorrect = 0;

  static const List<String> _cheerPhrases = [
    'عاشت إيدك! مستواك يتصاعد 🌟',
    'ممتاز، خطوة أقرب للـ 100! ✨',
    'تذكّر رائع، استمر بهذا التركيز 💪',
    'أداء بطل! كل سؤال يفرق 🎯',
  ];

  @override
  void initState() {
    super.initState();
    _confetti = ConfettiController(duration: const Duration(milliseconds: 900));
  }

  @override
  void dispose() {
    _recTimer?.cancel();
    _confetti.dispose();
    _writtenCtrl.dispose();
    _voice.dispose();
    _selfVoice.dispose();
    super.dispose();
  }

  Future<void> _toggleSelfRecord(String qId) async {
    if (_selfRecording) {
      _recTimer?.cancel();
      final path = await _selfVoice.stopRecording();
      if (mounted) {
        setState(() {
          _selfRecording = false;
          _selfRecordedPath = path;
        });
      }
      return;
    }
    await _selfVoice.stopPlayback();
    final ok = await _selfVoice.startRecording(qId);
    if (!mounted) return;
    if (!ok) {
      widget.controller.onMessage('تعذّر الوصول للميكروفون، تأكد من الصلاحية', isError: true);
      return;
    }
    _recTimer?.cancel();
    setState(() {
      _selfRecording = true;
      _selfPlaying = false;
      _selfRecordedPath = null;
      _recordSeconds = 0;
    });
    _recTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _selfRecording) {
        setState(() => _recordSeconds++);
      }
    });
  }

  Future<void> _toggleSelfPlay() async {
    if (_selfPlaying) {
      await _selfVoice.stopPlayback();
      if (mounted) setState(() => _selfPlaying = false);
      return;
    }
    setState(() => _selfPlaying = true);
    final ok = await _selfVoice.playRecording(
      speed: _selfSpeed,
      onComplete: () {
        if (mounted) setState(() => _selfPlaying = false);
      },
    );
    if (!ok && mounted) {
      setState(() => _selfPlaying = false);
      widget.controller.onMessage('تعذّر تشغيل التسجيل', isError: true);
    }
  }

  Widget _flashcardRateBtn({
    required String label,
    required String sub,
    required Color bg,
    required Color fg,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: fg.withValues(alpha: 0.35)),
          ),
          child: Column(
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: fg,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: fg.withValues(alpha: 0.85),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _toggleSpeakQuestion(String text) async {
    if (_speakingQ) {
      await _voice.stopSpeaking();
      if (mounted) setState(() => _speakingQ = false);
      return;
    }
    setState(() => _speakingQ = true);
    await _voice.speak(text, onComplete: () {
      if (mounted) setState(() => _speakingQ = false);
    });
  }

  Future<void> _toggleVoiceRecite() async {
    if (_listening) {
      await _voice.stopListening();
      if (mounted) setState(() => _listening = false);
      return;
    }
    setState(() {
      _listening = true;
      _voiceStatus = 'تحدّث الآن بإجابتك بوضوح…';
    });
    final ok = await _voice.startListening(
      onResult: (text, isFinal) {
        if (!mounted) return;
        setState(() {
          _writtenCtrl.text = text;
          if (isFinal) {
            _listening = false;
            _voiceStatus = 'تم التقاط إجابتك، اضغط تصحيح التسميع';
          }
        });
      },
    );
    if (!ok && mounted) {
      setState(() {
        _listening = false;
        _voiceStatus = 'تعذّر تشغيل الميكروفون؛ تأكد من منح الإذن';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    final ctrl = widget.controller;
    final q = ctrl.currentQuestion;
    if (q == null) return const SizedBox.shrink();

    if (ctrl.sessionCorrect > _lastCelebratedCorrect) {
      _lastCelebratedCorrect = ctrl.sessionCorrect;
      if (ctrl.sessionCorrect == 1 || ctrl.sessionCorrect % 3 == 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _confetti.play();
          setState(() {
            _cheerMessage =
                _cheerPhrases[ctrl.sessionCorrect % _cheerPhrases.length];
          });
        });
      }
    }

    if (_lastQId != q.id) {
      _lastQId = q.id;
      _writtenCtrl.clear();
      _tfPicked = null;
      _flashcardFlipped = false;
      _selfRecordedPath = null;
      _selfPlaying = false;
      _recordSeconds = 0;
      _recTimer?.cancel();
      if (_selfRecording) {
        _selfVoice.stopRecording();
        _selfRecording = false;
      }
      _selfVoice.stopPlayback();
      _voiceStatus = null;
      if (_listening) {
        _voice.stopListening();
        _listening = false;
      }
      if (_speakingQ) {
        _voice.stopSpeaking();
        _speakingQ = false;
      }
      if ((q.options.isEmpty && _answerMode == 0) ||
          _answerMode == 1 ||
          _answerMode == 3) {
        _answerMode = 4;
      }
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

    final modeTabs = <(int, String, IconData)>[
      (4, 'بطاقة حفظ', Icons.style_rounded),
      (5, 'سجّل وقارن', Icons.graphic_eq_rounded),
      if (q.options.isNotEmpty) (0, 'اختيارات', Icons.checklist_rounded),
      (2, 'كتابة', Icons.keyboard_alt_outlined),
    ];

    // True/False statement derivation for ALL questions (MCQ + written)
    bool tfIsTrueStatement = true;
    String tfStatement = '';
    if (q.options.isNotEmpty) {
      final safeCorrect = (q.correctIndex >= 0 && q.correctIndex < q.options.length)
          ? q.correctIndex
          : 0;
      final showTrue = q.id.hashCode.isEven || q.options.length < 2;
      if (showTrue) {
        tfIsTrueStatement = true;
        tfStatement = q.options[safeCorrect];
      } else {
        tfIsTrueStatement = false;
        tfStatement = q.options[(safeCorrect + 1) % q.options.length];
      }
    } else {
      final trueAns = q.modelAnswer.trim();
      final showTrue = q.id.hashCode.isEven;
      if (showTrue || trueAns.isEmpty) {
        tfIsTrueStatement = true;
        tfStatement = trueAns.isNotEmpty ? trueAns : 'راجع الجواب النموذجي في الملزمة';
      } else {
        // Pick a plausible distractor from the same chapter or subject
        String? distractor;
        final sameChap = ctrl.questions.where((other) =>
            other.id != q.id &&
            other.subject == q.subject &&
            other.chapter == q.chapter &&
            other.modelAnswer.trim().isNotEmpty &&
            other.modelAnswer.trim() != trueAns).toList();
        if (sameChap.isNotEmpty) {
          distractor = sameChap[q.id.hashCode.abs() % sameChap.length].modelAnswer.trim();
        } else {
          final sameSubj = ctrl.questions.where((other) =>
              other.id != q.id &&
              other.subject == q.subject &&
              other.modelAnswer.trim().isNotEmpty &&
              other.modelAnswer.trim() != trueAns).toList();
          if (sameSubj.isNotEmpty) {
            distractor = sameSubj[q.id.hashCode.abs() % sameSubj.length].modelAnswer.trim();
          }
        }
        if (distractor != null && distractor.isNotEmpty) {
          tfIsTrueStatement = false;
          tfStatement = distractor;
        } else {
          tfIsTrueStatement = true;
          tfStatement = trueAns;
        }
      }
    }

    return Stack(
      alignment: Alignment.topCenter,
      children: [
        Card(
          elevation: 2,
          shadowColor: c.primary.withValues(alpha: 0.12),
          margin: const EdgeInsets.only(bottom: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: c.primary.withValues(alpha: 0.22)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_cheerMessage != null)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 280),
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: c.okBg.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.ok.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      _cheerMessage!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: c.ok,
                      ),
                    ),
                  ),
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: c.primarySoft,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.emoji_events_rounded,
                          size: 15, color: c.primary),
                      const SizedBox(width: 5),
                      Text(
                        '$currentNum / $total',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: c.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (ctrl.srsDueCount > 0)
                  InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => ctrl.setSrsDueOnly(!ctrl.srsDueOnly),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: ctrl.srsDueOnly ? c.ok : c.okBg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.repeat_rounded,
                              size: 14,
                              color: ctrl.srsDueOnly ? Colors.white : c.ok),
                          const SizedBox(width: 4),
                          Text(
                            '${ctrl.srsDueCount} للإعادة',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: ctrl.srsDueOnly ? Colors.white : c.ok,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const Spacer(),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(
                  begin: 0,
                  end: total > 0 ? (currentNum / total).clamp(0.0, 1.0) : 0.0,
                ),
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeOutCubic,
                builder: (_, val, __) => LinearProgressIndicator(
                  value: val,
                  minHeight: 6,
                  backgroundColor: c.border.withValues(alpha: 0.45),
                  valueColor: AlwaysStoppedAnimation<Color>(c.primary),
                ),
              ),
            ),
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
                IconButton(
                  tooltip: _speakingQ ? 'إيقاف القراءة' : 'استماع للسؤال',
                  icon: Icon(
                    _speakingQ
                        ? Icons.stop_circle_rounded
                        : Icons.volume_up_rounded,
                    size: 22,
                    color: _speakingQ ? c.no : c.primary,
                  ),
                  onPressed: () => _toggleSpeakQuestion(q.text),
                  visualDensity: VisualDensity.compact,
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
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: modeTabs.map((m) {
                  final selected = _answerMode == m.$1;
                  return Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: ChoiceChip(
                      selected: selected,
                      avatar: Icon(m.$3,
                          size: 16,
                          color: selected ? c.onPrimary : c.primary),
                      label: Text(m.$2,
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w700)),
                      visualDensity: VisualDensity.compact,
                      onSelected: answered
                          ? null
                          : (_) => setState(() => _answerMode = m.$1),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),
            if (_answerMode != 4 && _answerMode != 5) ...[
              MathRichText(
                q.text,
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: c.text,
                    height: 1.5),
              ),
              const SizedBox(height: 14),
            ],
            if (_answerMode == 5) ...[
              // نمط سجّل صوتك واستمع لنفسك وقارن مع الحل النموذجي
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: c.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    MathRichText(
                      q.text,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: c.text,
                        height: 1.55,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (_selfRecordedPath == null && !answered) ...[
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
                  decoration: BoxDecoration(
                    color: _selfRecording
                        ? c.noBg.withValues(alpha: 0.45)
                        : c.primarySoft.withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: (_selfRecording ? c.no : c.primary).withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    children: [
                      Text(
                        _selfRecording
                            ? 'جاري تسجيل إجابتك… (${_recordSeconds.toString().padLeft(2, '0')} ث)'
                            : 'سجل إجابتك بصوتك لتسمعها وتقارنها بالحل',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: _selfRecording ? c.no : c.text,
                        ),
                      ),
                      const SizedBox(height: 16),
                      InkWell(
                        onTap: () => _toggleSelfRecord(q.id),
                        customBorder: const CircleBorder(),
                        child: AnimatedScale(
                          scale: _selfRecording ? 1.12 : 1.0,
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOutBack,
                          child: Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _selfRecording ? c.no : const Color(0xFFE91E63),
                            boxShadow: [
                              BoxShadow(
                                color: (_selfRecording ? c.no : const Color(0xFFE91E63))
                                    .withValues(alpha: 0.35),
                                blurRadius: 14,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Icon(
                            _selfRecording ? Icons.stop_rounded : Icons.mic_rounded,
                            color: Colors.white,
                            size: 32,
                          ),
                        ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _selfRecording ? 'اضغط للإيقاف وعرض الحل' : 'اضغط لبدء التسجيل',
                        style: TextStyle(fontSize: 11.5, color: c.muted),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                // عرض الإجابة الصحيحة + مشغل صوت الطالب
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: c.okBg.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: c.ok.withValues(alpha: 0.4)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.verified_rounded, size: 18, color: c.ok),
                          const SizedBox(width: 6),
                          Text(
                            'الإجابة الصحيحة',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: c.ok,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        q.modelAnswer.trim().isNotEmpty
                            ? q.modelAnswer.trim()
                            : (q.options.isNotEmpty &&
                                    q.correctIndex >= 0 &&
                                    q.correctIndex < q.options.length
                                ? q.options[q.correctIndex]
                                : 'راجع الحل النموذجي في الملزمة'),
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: c.text,
                          height: 1.6,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: c.primarySoft.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: c.primary.withValues(alpha: 0.35)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.volume_up_rounded, size: 18, color: c.primary),
                          const SizedBox(width: 6),
                          Text(
                            'استمع لإجابتك (${_recordSeconds}ث)',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: c.text,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: _toggleSelfPlay,
                        customBorder: const CircleBorder(),
                        child: Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: c.primary,
                          ),
                          child: Icon(
                            _selfPlaying ? Icons.stop_rounded : Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 32,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [1.0, 1.5, 2.0].map((spd) {
                          final active = _selfSpeed == spd;
                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: ChoiceChip(
                              selected: active,
                              label: Text(
                                spd == 1.0 ? 'x1' : (spd == 1.5 ? 'x1.5' : 'x2'),
                                style: const TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w800),
                              ),
                              visualDensity: VisualDensity.compact,
                              onSelected: (_) async {
                                setState(() => _selfSpeed = spd);
                                await _selfVoice.setSpeed(spd);
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
                if (!answered) ...[
                  const SizedBox(height: 14),
                  Text(
                    'كيف كانت إجابتك؟',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: c.text,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _flashcardRateBtn(
                        label: 'ممتاز',
                        sub: 'كاملة',
                        bg: c.okBg,
                        fg: c.ok,
                        onTap: () => ctrl.submitFlashcardRating(q, 4),
                      ),
                      const SizedBox(width: 6),
                      _flashcardRateBtn(
                        label: 'جيد',
                        sub: 'قريبة',
                        bg: c.primarySoft,
                        fg: c.primary,
                        onTap: () => ctrl.submitFlashcardRating(q, 3),
                      ),
                      const SizedBox(width: 6),
                      _flashcardRateBtn(
                        label: 'جزئي',
                        sub: 'ناقصة',
                        bg: Colors.amber.withValues(alpha: 0.16),
                        fg: Colors.amber.shade800,
                        onTap: () => ctrl.submitFlashcardRating(q, 2),
                      ),
                      const SizedBox(width: 6),
                      _flashcardRateBtn(
                        label: 'سيء',
                        sub: 'إعادة',
                        bg: c.noBg,
                        fg: c.no,
                        onTap: () => ctrl.submitFlashcardRating(q, 1),
                      ),
                    ],
                  ),
                ],
              ],
            ] else if (_answerMode == 4) ...[
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: !_flashcardFlipped && !answered
                    ? Container(
                        key: ValueKey('fc_front_${q.id}'),
                        width: double.infinity,
                        constraints: const BoxConstraints(minHeight: 190),
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: c.border),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Icon(Icons.menu_book_rounded,
                                    size: 18, color: c.primary),
                                Text(
                                  'الجهة الأمامية',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: c.muted,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 22),
                            MathRichText(
                              q.text,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: c.text,
                                height: 1.6,
                              ),
                            ),
                            const SizedBox(height: 22),
                          ],
                        ),
                      )
                    : Container(
                        key: ValueKey('fc_back_${q.id}'),
                        width: double.infinity,
                        constraints: const BoxConstraints(minHeight: 190),
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: c.primarySoft.withValues(alpha: 0.28),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                              color: c.primary.withValues(alpha: 0.35)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Icon(Icons.visibility_rounded,
                                    size: 18, color: c.primary),
                                Text(
                                  'الجهة الخلفية',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: c.primary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              q.modelAnswer.trim().isNotEmpty
                                  ? q.modelAnswer.trim()
                                  : (q.options.isNotEmpty &&
                                          q.correctIndex >= 0 &&
                                          q.correctIndex < q.options.length
                                      ? q.options[q.correctIndex]
                                      : 'راجع الحل النموذجي في الملزمة'),
                              textAlign: TextAlign.start,
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: c.text,
                                height: 1.65,
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
              const SizedBox(height: 14),
              if (!answered && !_flashcardFlipped)
                ElevatedButton.icon(
                  onPressed: () => setState(() => _flashcardFlipped = true),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 48),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                  icon: const Icon(Icons.visibility_rounded, size: 20),
                  label: const Text(
                    'إظهار الجواب',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                )
              else if (!answered && _flashcardFlipped) ...[
                Text(
                  'شكد كان التذكر واضح؟',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: c.text,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _flashcardRateBtn(
                      label: 'سهل',
                      sub: 'واضحة',
                      bg: c.okBg,
                      fg: c.ok,
                      onTap: () => ctrl.submitFlashcardRating(q, 4),
                    ),
                    const SizedBox(width: 6),
                    _flashcardRateBtn(
                      label: 'جيد',
                      sub: 'تذكرت',
                      bg: c.primarySoft,
                      fg: c.primary,
                      onTap: () => ctrl.submitFlashcardRating(q, 3),
                    ),
                    const SizedBox(width: 6),
                    _flashcardRateBtn(
                      label: 'صعب',
                      sub: 'بصعوبة',
                      bg: Colors.amber.withValues(alpha: 0.16),
                      fg: Colors.amber.shade800,
                      onTap: () => ctrl.submitFlashcardRating(q, 2),
                    ),
                    const SizedBox(width: 6),
                    _flashcardRateBtn(
                      label: 'مرة ثانية',
                      sub: 'ضعيفة',
                      bg: c.noBg,
                      fg: c.no,
                      onTap: () => ctrl.submitFlashcardRating(q, 1),
                    ),
                  ],
                ),
              ],
            ] else if (_answerMode == 0 && q.options.isNotEmpty) ...[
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
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: border,
                          width: isThisCorrect || isThisPicked ? 2 : 1.2),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            opt.value,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: isThisPicked || isThisCorrect
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: c.text,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        if (isThisCorrect)
                          Icon(Icons.check_circle_rounded,
                              color: c.ok, size: 22)
                        else if (answered && isThisPicked && !isThisCorrect)
                          Icon(Icons.cancel_rounded, color: c.no, size: 22)
                        else
                          Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: c.muted, width: 1.6),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              }),
            ] else if (_answerMode == 1) ...[
              if (tfStatement.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.primarySoft.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: c.primary.withValues(alpha: 0.3)),
                  ),
                  child: Text(
                    'هل الإجابة الصحيحة هي: «$tfStatement»؟',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: c.text),
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: (!answered && !ctrl.checking)
                          ? () {
                              setState(() => _tfPicked = true);
                              ctrl.submitSoloTrueFalse(
                                q,
                                pickedTrue: true,
                                statementIsTrue: tfIsTrueStatement,
                                statementText: tfStatement,
                              );
                            }
                          : null,
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        decoration: BoxDecoration(
                          color: answered && _tfPicked == true
                              ? (isCorrect ? c.okBg : c.noBg)
                              : c.okBg.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: answered && _tfPicked == true
                                ? (isCorrect ? c.ok : c.no)
                                : c.ok.withValues(alpha: 0.5),
                            width: 1.6,
                          ),
                        ),
                        child: Column(
                          children: [
                            Icon(Icons.check_circle_rounded,
                                color: c.ok, size: 28),
                            const SizedBox(height: 4),
                            Text('صح',
                                style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: c.text)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      onTap: (!answered && !ctrl.checking)
                          ? () {
                              setState(() => _tfPicked = false);
                              ctrl.submitSoloTrueFalse(
                                q,
                                pickedTrue: false,
                                statementIsTrue: tfIsTrueStatement,
                                statementText: tfStatement,
                              );
                            }
                          : null,
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        decoration: BoxDecoration(
                          color: answered && _tfPicked == false
                              ? (isCorrect ? c.okBg : c.noBg)
                              : c.noBg.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: answered && _tfPicked == false
                                ? (isCorrect ? c.ok : c.no)
                                : c.no.withValues(alpha: 0.5),
                            width: 1.6,
                          ),
                        ),
                        child: Column(
                          children: [
                            Icon(Icons.cancel_rounded, color: c.no, size: 28),
                            const SizedBox(height: 4),
                            Text('خطأ',
                                style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: c.text)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ] else if (_answerMode == 3) ...[
              if (!answered) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _listening
                        ? c.noBg.withValues(alpha: 0.5)
                        : c.primarySoft.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: (_listening ? c.no : c.primary)
                            .withValues(alpha: 0.45)),
                  ),
                  child: Column(
                    children: [
                      ElevatedButton.icon(
                        onPressed: ctrl.checking ? null : _toggleVoiceRecite,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _listening ? c.no : c.primary,
                          minimumSize: const Size(double.infinity, 48),
                        ),
                        icon: Icon(
                            _listening ? Icons.stop_rounded : Icons.mic_rounded),
                        label: Text(_listening
                            ? 'إيقاف التسجيل الصوتي'
                            : 'اضغط للتسميع بصوتك 🎤'),
                      ),
                      if (_voiceStatus != null) ...[
                        const SizedBox(height: 8),
                        Text(_voiceStatus!,
                            style: TextStyle(
                                fontSize: 12,
                                color: c.muted,
                                fontWeight: FontWeight.w600),
                            textAlign: TextAlign.center),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _writtenCtrl,
                  maxLines: 3,
                  enabled: !ctrl.checking,
                  decoration: const InputDecoration(
                    labelText: 'نص التسميع الصوتي (يمكنك التعديل قبل التصحيح)',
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
                            : const Icon(Icons.fact_check_rounded, size: 18),
                        label: Text(
                            ctrl.checking ? 'جارٍ التصحيح…' : 'تصحيح التسميع'),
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
            ] else ...[
              if (!answered) ...[
                TextField(
                  controller: _writtenCtrl,
                  maxLines: 3,
                  enabled: !ctrl.checking,
                  decoration: const InputDecoration(
                    labelText: 'اكتب إجابتك بالكيبورد هنا للتصحيح الفوري…',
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
                            : const Icon(Icons.fact_check_rounded, size: 18),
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
            if (ctrl.checking && (_answerMode == 0 || _answerMode == 1))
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
                          : 'تحتاج مراجعة · أُضيفت لقائمة المراجعة (قارن إجابتك بالحل)',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: isCorrect ? c.ok : c.no,
                      ),
                    ),
                    if (feedback.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      MathRichText(
                        feedback,
                        style: TextStyle(
                            fontSize: 13.5, color: c.text, height: 1.5),
                      ),
                    ],
                    if (_answerMode == 0 || _answerMode == 1) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          if (!isCorrect)
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => ctrl.overrideSoloResult(q,
                                    markCorrect: true),
                                icon: Icon(Icons.check_circle_outline_rounded,
                                    size: 17, color: c.ok),
                                label: Text(
                                  'إجابتي مطابقة للمعنى ✓',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: c.ok),
                                ),
                              ),
                            )
                          else
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => ctrl.overrideSoloResult(q,
                                    markCorrect: false),
                                icon: Icon(Icons.replay_rounded,
                                    size: 17, color: c.no),
                                label: Text(
                                  'أحتاج مراجعتها ↺',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: c.no),
                                ),
                              ),
                            ),
                        ],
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
                    label: Text(ctrl.loadingMore
                        ? 'جارٍ التحميل…'
                        : (hasNext ? 'السؤال التالي' : 'انتهت الأسئلة')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
        IgnorePointer(
          child: ConfettiWidget(
            confettiController: _confetti,
            blastDirectionality: BlastDirectionality.explosive,
            numberOfParticles: 14,
            emissionFrequency: 0.05,
            gravity: 0.25,
            colors: [
              c.primary,
              c.ok,
              const Color(0xFF81A69B),
              const Color(0xFFD4AF37),
            ],
          ),
        ),
      ],
    );
  }
}
