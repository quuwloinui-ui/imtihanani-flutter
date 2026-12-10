import 'dart:io' show File;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/data/ministerial_questions_2027.dart';
import '../../core/theme/theme_provider.dart';
import '../../providers/auth_provider.dart';
import '../../repositories/quiz_repository.dart';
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

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final role = context.watch<AuthProvider>().user?.role ?? 'student';
    final isMgr = AppConstants.isManager(role);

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
                    'الأسئلة الوزارية — مركز الفحص (2027)',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                  ),
                  subtitle: Text(
                    '${kMinisterialQuestions2027.length} سؤال وجواب نموذجي رسمي للسادس الإعدادي',
                    style: TextStyle(fontSize: 12, color: c.muted),
                  ),
                  children: kMinisterialQuestions2027
                      .map((mq) => Padding(
                            padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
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
                                    '${mq.subject} · ${mq.chapter}',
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
                          ))
                      .toList(),
                ),
              ),
              const SizedBox(height: 6),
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
                        FilterChip(
                          selected: _ctrl.selfQuizMode,
                          label: Text(_ctrl.selfQuizMode
                              ? 'اختبار ذاتي'
                              : 'مراجعة س&ج'),
                          onSelected: _ctrl.setSelfQuizMode,
                        ),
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
                    )),
            ],
          ),
        );
      },
    );
  }
}
