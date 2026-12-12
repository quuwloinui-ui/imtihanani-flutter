import 'dart:async';
import 'dart:io' show File;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/theme_provider.dart';
import '../../providers/auth_provider.dart';
import '../../repositories/quiz_repository.dart';
import '../../core/theme/app_theme.dart';
import '../../models/quiz_model.dart';
import '../../widgets/skeleton_loader.dart';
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

  late final BookletQaController _ctrl;
  Timer? _searchDebounce;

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
    _searchDebounce?.cancel();
    _ctrl.dispose();
    _chapterCtrl.dispose();
    _textCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPdf() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'txt'],
      withData: false,
    );
    if (res == null || res.files.isEmpty) return;
    final f = res.files.first;
    if (f.size > 500 * 1024 * 1024) {
      if (mounted) {
        showAppToast(context, 'الحد الأقصى لحجم الملزمة 500 ميجابايت', isError: true);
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
          'سيتم حذف هذا السؤال نهائياً من بنك ${q.subject}:\n"${q.text}"',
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
    final canManageBank = isOwner || isMgr;

    return ListenableBuilder(
      listenable: _ctrl,
      builder: (context, _) {
        final filtered = _ctrl.filteredQuestions;
        return RefreshIndicator(
          onRefresh: _ctrl.load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
            children: [
              BankInteractiveDashboard(
                colors: c,
                controller: _ctrl,
                isOwner: canManageBank,
                onAddQuestion: () => _openEditor(c),
              ),
              if (canManageBank)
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
                            'بنك الأسئلة والملازم (4 أنماط تلقائية)',
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15.5,
                                color: c.text),
                          ),
                        ),
                        if (canManageBank)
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
                      onChanged: (v) {
                        _searchDebounce?.cancel();
                        _searchDebounce = Timer(
                          const Duration(milliseconds: 280),
                          () {
                            if (mounted) _ctrl.setSearch(v);
                          },
                        );
                      },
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
                const Column(
                  children: [
                    SkeletonCard(lines: 4),
                    SkeletonCard(lines: 3),
                  ],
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
                  canManage: canManageBank,
                  onEdit: canManageBank ? (q) => _openEditor(c, existing: q) : null,
                  onDelete: canManageBank ? (q) => _confirmDelete(q) : null,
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
                      canManage: canManageBank,
                      onEdit: canManageBank
                          ? () => _openEditor(c, existing: entry.value)
                          : null,
                      onDelete: canManageBank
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
