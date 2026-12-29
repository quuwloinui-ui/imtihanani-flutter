import 'package:confetti/confetti.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../models/submission_model.dart';
import '../../widgets/status_tag.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/navigation/app_nav.dart';
import '../../core/theme/theme_provider.dart';
import '../../models/exam_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/upload_queue_provider.dart';
import '../../repositories/grading_repository.dart';
import '../../widgets/app_header.dart';
import '../../widgets/fullscreen_viewer.dart';
import 'student_exam_detail_controller.dart';
import 'widgets/exam_detail_sections.dart';
import 'widgets/exam_info_card.dart';
import 'widgets/exam_question_sheet_card.dart';
import 'widgets/objection_card.dart';

class StudentExamDetailScreen extends StatefulWidget {
  final ExamModel exam;
  final GradingRepository? repository;
  const StudentExamDetailScreen({
    super.key,
    required this.exam,
    this.repository,
  });

  @override
  State<StudentExamDetailScreen> createState() =>
      _StudentExamDetailScreenState();
}

class _StudentExamDetailScreenState extends State<StudentExamDetailScreen>
    with WidgetsBindingObserver {
  final ImagePicker _picker = ImagePicker();
  late final ConfettiController _confetti;
  late final StudentExamDetailController _ctrl;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _confetti = ConfettiController(duration: const Duration(seconds: 3));
    _ctrl = StudentExamDetailController(
      exam: widget.exam,
      authProvider: context.read<AuthProvider>(),
      uploadQueueProvider: context.read<UploadQueueProvider>(),
      repository: widget.repository,
      onMessage: (msg, {isError = false}) {
        if (mounted) showAppToast(context, msg, isError: isError);
      },
      onCelebrate: () {
        if (mounted) _confetti.play();
      },
    )..start();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _ctrl.pausePolling();
    } else if (state == AppLifecycleState.resumed) {
      _ctrl.resumePolling();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ctrl.dispose();
    _confetti.dispose();
    super.dispose();
  }

  Future<void> _captureAndUpload() async {
    final file = await _picker.pickImage(source: ImageSource.camera);
    if (file == null || !mounted) return;
    await _ctrl.enqueueFiles([file]);
  }

  Future<void> _pickAndUpload() async {
    final files = await _picker.pickMultiImage();
    if (files.isEmpty || !mounted) return;
    await _ctrl.enqueueFiles(files);
  }

  Future<void> _removePage(SubmissionPage page) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('حذف الصورة رقم ${page.i + 1}؟'),
        content: const Text('ستُحذف هذه الصورة فقط من ورقة إجابتك.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف الصورة'),
          ),
        ],
      ),
    );
    if (mounted && ok == true) await _ctrl.removePage(page);
  }

  Future<void> _replacePage(int pageIndex) async {
    final expected = _ctrl.sub.pages
        .firstWhere((p) => p.i == pageIndex)
        .uploadKey;
    final file = await _picker.pickImage(source: ImageSource.gallery);
    if (file == null || !mounted) return;
    await _ctrl.replacePage(pageIndex, file, expected: expected);
  }

  Future<void> _orderPages() async {
    final pages = List.of(_ctrl.sub.pages);
    final save = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => StatefulBuilder(
        builder: (_, redraw) => FractionallySizedBox(
          heightFactor: .85,
          child: Column(
            children: [
              const ListTile(
                title: Text('ترتيب صور الإجابة'),
                subtitle: Text('اسحب من المقبض ثم احفظ الترتيب'),
              ),
              Expanded(
                child: ReorderableListView.builder(
                  buildDefaultDragHandles: false,
                  itemCount: pages.length,
                  onReorderItem: (from, to) => redraw(() {
                    pages.insert(to, pages.removeAt(from));
                  }),
                  itemBuilder: (_, i) {
                    final p = pages[i];
                    return ListTile(
                      key: ValueKey(p.uploadKey),
                      leading: AuthImage(
                        apiPath:
                            'img?e=${widget.exam.id}&c=${context.read<AuthProvider>().user?.code}&i=${p.i}&v=${p.v}',
                        width: 48,
                        height: 56,
                        fit: BoxFit.contain,
                      ),
                      title: Text('الصفحة ${i + 1}'),
                      subtitle: Text('الصورة الأصلية ${p.i + 1}'),
                      trailing: ReorderableDragStartListener(
                        index: i,
                        child: const Padding(
                          padding: EdgeInsets.all(12),
                          child: Icon(Icons.drag_handle),
                        ),
                      ),
                    );
                  },
                ),
              ),
              SafeArea(
                top: false,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(sheet, false),
                      child: const Text('إلغاء'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(sheet, true),
                      child: const Text('حفظ الترتيب'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (mounted && save == true) await _ctrl.reorder(pages);
  }

  Future<void> _finishSubmission() async {
    final uq = context.read<UploadQueueProvider>();
    if (uq.isBusy) {
      showAppToast(context, AppStrings.waitForUploads, isError: true);
      return;
    }
    final failed = uq.hasFailedForExam(widget.exam.id);
    if (failed || _ctrl.sub.pages.isNotEmpty) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('تأكيد'),
          content: Text(
            failed
                ? 'بعض الصور لم تُرفع بعد. إنهاء التسليم بدونها؟'
                : 'استلم الخادم ${_ctrl.sub.n} صفحة. تأكد من عددها وترتيبها، فلن تستطيع تعديلها بعد التسليم.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text(AppStrings.cancel),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text(AppStrings.continueLabel),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    await _ctrl.finishSubmission();
  }

  Future<void> _openObjectionDialog() async {
    int selectedQ = -1;
    final textCtrl = TextEditingController();
    final sent = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('طلب مراجعة الدرجة'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'السؤال',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<int>(
                  initialValue: selectedQ,
                  items: [
                    const DropdownMenuItem(
                      value: -1,
                      child: Text(AppStrings.overallGrade),
                    ),
                    for (int i = 0; i < widget.exam.qs.length; i++)
                      DropdownMenuItem(
                        value: i,
                        child: Text(widget.exam.qs[i].n),
                      ),
                  ],
                  onChanged: (v) => setS(() => selectedQ = v ?? -1),
                ),
                const SizedBox(height: 12),
                const Text(
                  'سبب الطلب',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: textCtrl,
                  maxLines: 4,
                  maxLength: 500,
                  decoration: const InputDecoration(
                    hintText: 'اشرح بإيجاز سبب طلبك',
                  ),
                ),
                const Text(
                  'طلب واحد في كل مرة، وبحد أقصى 3 طلبات لكل امتحان.',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text(AppStrings.cancel),
            ),
            ElevatedButton(
              onPressed: () async {
                if (textCtrl.text.trim().isEmpty) {
                  showAppToast(ctx, 'اكتب سبب الطلب', isError: true);
                  return;
                }
                try {
                  await _ctrl.submitObjection(selectedQ, textCtrl.text);
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } catch (e) {
                  if (ctx.mounted) {
                    showAppToast(ctx, e.toString(), isError: true);
                  }
                }
              },
              child: const Text('إرسال الطلب'),
            ),
          ],
        ),
      ),
    );
    textCtrl.dispose();
    if (sent == true && mounted) {
      showAppToast(context, 'تم إرسال طلبك');
      await _ctrl.pollOnce(force: true);
    }
  }

  void _openPlainGallery(List<String> picIds, int index) {
    AppNav.push(
      context,
      FullscreenViewer(
        items: picIds
            .map((id) => ViewerPageItem(apiPath: 'pic?id=$id'))
            .toList(),
        initialIndex: index,
      ),
      fullscreenDialog: true,
    );
  }

  void _openGradedGallery(int index) {
    final code = context.read<AuthProvider>().user!.code;
    AppNav.push(
      context,
      FullscreenViewer(
        items: List.generate(_ctrl.sub.pages.length, (idx) {
          final p = _ctrl.sub.pages[idx];
          final st = idx < _ctrl.sub.annotations.length
              ? _ctrl.sub.annotations[idx]
              : <DrawStroke>[];
          return ViewerPageItem(
            apiPath: 'img?e=${widget.exam.id}&c=$code&i=${p.i}',
            strokes: st,
          );
        }),
        initialIndex: index,
      ),
      fullscreenDialog: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final auth = context.watch<AuthProvider>();
    final uq = context.watch<UploadQueueProvider>();
    final e = widget.exam;
    final queue = uq.itemsForExam(e.id);
    final userCode = auth.user?.code ?? '';

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: const SubPageHeader(title: 'الامتحان'),
        body: ListenableBuilder(
          listenable: _ctrl,
          builder: (context, _) {
            final nowMs = auth.nowMs();
            final st = e.statusAt(nowMs);
            return Stack(
              children: [
                _ctrl.loading
                    ? const Center(child: CircularProgressIndicator())
                    : RefreshIndicator(
                        onRefresh: () => _ctrl.pollOnce(force: true),
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
                          children: [
                            ValueListenableBuilder<int>(
                              valueListenable: _ctrl.clock,
                              builder: (_, __, child) => ExamInfoCard(
                                exam: e,
                                status: st,
                                nowMs: auth.nowMs(),
                              ),
                            ),
                            if (st != ExamStatus.up && e.qimgs.isNotEmpty)
                              ExamQuestionSheetCard(
                                images: e.qimgs,
                                onOpen: (i) => _openPlainGallery(e.qimgs, i),
                              ),
                            if (st == ExamStatus.open &&
                                !_ctrl.sub.done &&
                                !_ctrl.sub.graded)
                              ExamUploadSection(
                                colors: c,
                                queue: queue,
                                onPickMulti: _pickAndUpload,
                                onCapture: _captureAndUpload,
                                onRetry: uq.retryItem,
                              ),
                            if (st != ExamStatus.up)
                              ExamPagesSection(
                                colors: c,
                                exam: e,
                                sub: _ctrl.sub,
                                status: st,
                                userCode: userCode,
                                finishing: _ctrl.finishing,
                                removing: _ctrl.removing,
                                ordering: _ctrl.ordering,
                                onReorder: _orderPages,
                                onOpenGraded: _openGradedGallery,
                                onReplacePage: _replacePage,
                                onRemovePage: _removePage,
                                onFinish: _finishSubmission,
                              ),
                            if (_ctrl.sub.graded)
                              ExamResultSection(
                                colors: c,
                                exam: e,
                                sub: _ctrl.sub,
                              )
                            else if (st == ExamStatus.end)
                              Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Center(
                                    child: Text(
                                      'قيد التصحيح…',
                                      style: TextStyle(color: c.muted),
                                    ),
                                  ),
                                ),
                              ),
                            if (st == ExamStatus.end && e.aimgs.isNotEmpty)
                              ExamModelAnswerCard(
                                images: e.aimgs,
                                onOpen: (i) => _openPlainGallery(e.aimgs, i),
                              ),
                            if (_ctrl.sub.graded)
                              ObjectionCard(
                                objection: _ctrl.obj,
                                exam: e,
                                onRequest: _openObjectionDialog,
                              ),
                            if (_ctrl.rank != null)
                              ExamRankingCard(colors: c, rank: _ctrl.rank!),
                          ],
                        ),
                      ),
                Align(
                  alignment: Alignment.topCenter,
                  child: ConfettiWidget(
                    confettiController: _confetti,
                    blastDirectionality: BlastDirectionality.explosive,
                    shouldLoop: false,
                    numberOfParticles: 40,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
