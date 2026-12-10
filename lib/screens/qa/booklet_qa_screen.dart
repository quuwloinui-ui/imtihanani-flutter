import 'dart:io' show File;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/data/ministerial_questions_2027.dart';
import '../../core/theme/theme_provider.dart';
import '../../providers/auth_provider.dart';
import '../../repositories/ai_repository.dart';
import '../../repositories/quiz_repository.dart';
import '../../core/theme/app_theme.dart';
import '../../models/quiz_model.dart';
import '../../widgets/status_tag.dart';
import 'booklet_qa_controller.dart';
import 'widgets/booklet_qa_widgets.dart';

class BookletQaScreen extends StatefulWidget {
  final QuizRepository? repository;
  const BookletQaScreen({super.key, this.repository});

  @override
  State<BookletQaScreen> createState() => _BookletQaScreenState();
}

class _BookletQaScreenState extends State<BookletQaScreen> {
  final _chapterCtrl = TextEditingController();
  final _textCtrl = TextEditingController();
  String _wizariYear = 'الكل';
  String _wizariRound = 'الكل';
  bool _loadingWizari = false;
  String? _wizariError;
  final List<MinisterialQaItem> _extraWizari = [];

  Future<void> _fetchFromExamCenter() async {
    if (_loadingWizari) return;
    final subj = _ctrl.selectedSubject == 'الكل' ? 'الكيمياء' : _ctrl.selectedSubject;
    final yr = _wizariYear == 'الكل' ? '2025' : _wizariYear;
    final rnd = _wizariRound == 'الكل' ? 'الدور الأول' : _wizariRound;
    setState(() {
      _loadingWizari = true;
      _wizariError = null;
    });
    try {
      final res = await AiRepository.instance.ask({
        'subject': subj,
        'chapter': 'الأسئلة الوزارية — مركز الفحص ($yr $rnd)',
        'message':
            'أعطني 3 أسئلة وزارية حقيقية ومطابقة لأسئلة مركز الفحص التابع لوزارة التربية العراقية للصف السادس الإعدادي العلمي في مادة ($subj) لسنة ($yr) ($rnd) مع الأجوبة النموذجية المعتمدة في مركز الفحص حصراً.\n'
            'التزم بالتنسيق التالي لكل سؤال بدون أي مقدمات:\n'
            'سؤال: [نص السؤال الوزاري]\n'
            'الفصل: [اسم الفصل]\n'
            'جواب: [الجواب النموذجي الكامل لمركز الفحص]\n'
            '---',
      });
      final reply = (res['reply'] ?? res['answer'] ?? res['text'] ?? '').toString().trim();
      final parsed = <MinisterialQaItem>[];
      for (final block in reply.split(RegExp(r'-{3,}'))) {
        final b = block.trim();
        if (b.isEmpty) continue;
        final qMatch = RegExp(r'سؤال\s*:\s*(.+?)(?=\n(?:الفصل|جواب)\s*:|$)', dotAll: true).firstMatch(b);
        final cMatch = RegExp(r'الفصل\s*:\s*(.+?)(?=\n(?:جواب)\s*:|$)', dotAll: true).firstMatch(b);
        final aMatch = RegExp(r'جواب\s*:\s*(.+)', dotAll: true).firstMatch(b);
        final qText = qMatch?.group(1)?.trim() ?? '';
        final aText = aMatch?.group(1)?.trim() ?? '';
        if (qText.isNotEmpty && aText.isNotEmpty) {
          parsed.add(MinisterialQaItem(
            subject: subj,
            chapter: cMatch?.group(1)?.trim().isNotEmpty == true ? cMatch!.group(1)!.trim() : 'مركز الفحص',
            year: yr,
            round: rnd,
            question: qText,
            answer: aText,
          ));
        }
      }
      if (!mounted) return;
      if (parsed.isEmpty && reply.isNotEmpty) {
        parsed.add(MinisterialQaItem(
          subject: subj,
          chapter: 'مركز الفحص الرسمي',
          year: yr,
          round: rnd,
          question: 'أسئلة وزارية ($subj — $yr $rnd)',
          answer: reply,
        ));
      }
      setState(() {
        _extraWizari.insertAll(0, parsed);
        _loadingWizari = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingWizari = false;
        _wizariError = 'تعذّر جلب أسئلة مركز الفحص حالياً: $e';
      });
    }
  }

  late final BookletQaController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = BookletQaController(
      repository: widget.repository,
      onMessage: (msg, {isError = false}) {
        if (mounted) showAppToast(context, msg, isError: isError);
      },
    )..load();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _chapterCtrl.dispose();
    _textCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPdf() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
      withData: false,
    );
    if (res == null || res.files.isEmpty) return;
    final f = res.files.first;
    if (f.size > 500 * 1024 * 1024) {
      if (mounted) {
        showAppToast(context, 'الحد الأقصى لحجم الملزمة 500 ميجابايت (نصف غيغا)', isError: true);
      }
      return;
    }
    final bytes = f.bytes ?? (f.path != null ? await File(f.path!).readAsBytes() : null);
    if (bytes == null) return;
    _ctrl.setPickedPdf(f.name, bytes);
  }

  Future<void> _extractBooklet() async {
    final ok = await _ctrl.extractBooklet(
      chapter: _chapterCtrl.text,
      text: _textCtrl.text,
    );
    if (ok) {
      _textCtrl.clear();
      _chapterCtrl.clear();
    }
  }

  Future<void> _openEditor(AppThemeColors c, {BankQuestionModel? existing}) async {
    await BankQuestionEditorSheet.show(
      context,
      colors: c,
      initialSubject: _ctrl.selectedSubject,
      existing: existing,
      onSave: (payload) => existing == null
          ? _ctrl.addQuestion(payload)
          : _ctrl.updateQuestion(payload),
    );
  }

  Future<void> _confirmDelete(BankQuestionModel q) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف السؤال؟'),
        content: Text(
          'سيتم حذف هذا السؤال نهائياً من بنك ${q.subject}:\n\"${q.text}\"',
          maxLines: 4,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _ctrl.deleteQuestion(q.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final role = context.watch<AuthProvider>().user?.role ?? 'student';
    final isMgr = AppConstants.isManager(role);
    final isOwner = role == 'owner';

    return ListenableBuilder(
      listenable: _ctrl,
      builder: (context, _) {
        final filtered = _ctrl.filteredQuestions;
        return RefreshIndicator(
          onRefresh: _ctrl.load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
            children: [
              Card(
                child: ExpansionTile(
                  leading: Icon(Icons.verified_rounded, color: c.gold),
                  title: const Text(
                    'أرشيف الأسئلة الوزارية (2015 – 2026) · 0 قراءات',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                  ),
                  subtitle: Text(
                    'مصنّف حسب المادة والسنة والدور (الأول، الثاني، الثالث، التمهيدي)',
                    style: TextStyle(fontSize: 12, color: c.muted),
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _wizariYear,
                              isDense: true,
                              decoration: const InputDecoration(
                                  labelText: 'السنة', isDense: true),
                              items: kMinisterialYears
                                  .map((y) => DropdownMenuItem(
                                      value: y, child: Text(y)))
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _wizariYear = v ?? 'الكل'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _wizariRound,
                              isDense: true,
                              decoration: const InputDecoration(
                                  labelText: 'الدور', isDense: true),
                              items: kMinisterialRounds
                                  .map((r) => DropdownMenuItem(
                                      value: r, child: Text(r)))
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _wizariRound = v ?? 'الكل'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    ...[..._extraWizari, ...kMinisterialQuestions2027]
                        .where((mq) =>
                            (_ctrl.selectedSubject == 'الكل' ||
                                mq.subject == _ctrl.selectedSubject) &&
                            (_wizariYear == 'الكل' || mq.year == _wizariYear) &&
                            (_wizariRound == 'الكل' ||
                                mq.round == _wizariRound))
                        .map((mq) => Padding(
                              padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: c.bg,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: c.border),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${mq.subject} · ${mq.year} (${mq.round}) · ${mq.chapter}',
                                      style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: c.primary),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      mq.question,
                                      style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: c.text),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      mq.answer,
                                      style: TextStyle(
                                          fontSize: 13,
                                          color: c.muted,
                                          height: 1.55),
                                    ),
                                  ],
                                ),
                              ),
                            )),
                    if (_wizariError != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                        child: Text(
                          _wizariError!,
                          style: TextStyle(color: c.no, fontSize: 12.5),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
                      child: ElevatedButton.icon(
                        onPressed: _loadingWizari ? null : _fetchFromExamCenter,
                        icon: _loadingWizari
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.account_balance_rounded, size: 18),
                        label: Text(_loadingWizari
                            ? 'جارٍ الجلب من مركز الفحص…'
                            : 'جلب أسئلة إضافية وفق مركز الفحص (2015–2026)'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              BankInteractiveDashboard(
                colors: c,
                controller: _ctrl,
                isOwner: isOwner,
                onAddQuestion: () => _openEditor(c),
              ),
              if (isMgr)
                BookletManagerUploadCard(
                  colors: c,
                  controller: _ctrl,
                  chapterCtrl: _chapterCtrl,
                  textCtrl: _textCtrl,
                  onPickPdf: _pickPdf,
                  onExtract: _extractBooklet,
                ),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [c.primarySoft, c.surface],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: c.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.menu_book_rounded, color: c.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'بنك الملازم (سؤال وجواب نموذجي)',
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15.5,
                                color: c.text),
                          ),
                        ),
                        if (isOwner || isMgr)
                          FilterChip(
                            selected: _ctrl.soloMode,
                            label: Text(_ctrl.soloMode
                                ? 'تحدي فردي'
                                : 'قائمة الإدارة'),
                            onSelected: _ctrl.setSoloMode,
                          )
                        else
                          StatusTag('سؤال بسؤال ⚡', tone: TagTone.primary),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      onChanged: _ctrl.setSearch,
                      decoration: const InputDecoration(
                        hintText: 'ابحث في الأسئلة أو الفصول…',
                        prefixIcon: Icon(Icons.search_rounded),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: ['الكل', ...AppConstants.iraqi6thSubjects]
                            .map((subj) {
                          final active = _ctrl.selectedSubject == subj;
                          return Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: ChoiceChip(
                              label: Text(subj),
                              selected: active,
                              onSelected: (_) => _ctrl.setSubject(subj),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (_ctrl.loading)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (filtered.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Icon(Icons.auto_stories_outlined,
                            size: 42, color: c.muted),
                        const SizedBox(height: 8),
                        Text(
                          'لا توجد أسئلة ملازم في هذا القسم بعد',
                          style: TextStyle(
                              color: c.muted, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                )
              else if (_ctrl.soloMode)
                SoloChallengeQuestionCard(
                  colors: c,
                  controller: _ctrl,
                  canManage: isOwner,
                  onEdit: isOwner ? (q) => _openEditor(c, existing: q) : null,
                  onDelete: isOwner ? (q) => _confirmDelete(q) : null,
                )
              else
                ...filtered.asMap().entries.map((entry) => BookletQaCard(
                      colors: c,
                      index: entry.key + 1,
                      question: entry.value,
                      selfQuizMode: _ctrl.selfQuizMode,
                      revealed: _ctrl.revealed[entry.value.id] == true,
                      pickedOption: _ctrl.pickedOpt[entry.value.id],
                      onReveal: () => _ctrl.reveal(entry.value.id),
                      onPickOption: (i) => _ctrl.pickOption(entry.value.id, i),
                      canManage: isOwner,
                      onEdit: isOwner
                          ? () => _openEditor(c, existing: entry.value)
                          : null,
                      onDelete: isOwner
                          ? () => _confirmDelete(entry.value)
                          : null,
                    )),
            ],
          ),
        );
      },
    );
  }
}
