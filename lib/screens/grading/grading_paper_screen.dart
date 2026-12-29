import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/navigation/app_nav.dart';
import '../../core/theme/theme_provider.dart';
import '../../models/exam_model.dart';
import '../../models/submission_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/fullscreen_viewer.dart';
import '../../widgets/status_tag.dart';
import 'grading_paper_controller.dart';
import 'widgets/grading_paper_view.dart';
import 'widgets/grading_paper_view_data.dart';

class GradingPaperScreen extends StatefulWidget {
  const GradingPaperScreen({
    super.key,
    required this.exam,
    required this.studentCode,
    required this.studentName,
    required this.allRows,
  });

  final ExamModel exam;
  final String studentCode;
  final String studentName;
  final List<StudentSubRow> allRows;

  @override
  State<GradingPaperScreen> createState() => _GradingPaperScreenState();
}

class _GradingPaperScreenState extends State<GradingPaperScreen>
    with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _controller.flush();
  }

  late final GradingPaperController _controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final user = context.read<AuthProvider>().user;
    _controller = GradingPaperController(
      graderCode: user?.role == 'grader' ? user!.code : '',
      exam: widget.exam,
      studentCode: widget.studentCode,
      studentName: widget.studentName,
      allRows: widget.allRows,
      inkColor: context.read<ThemeProvider>().inkColor,
      onFeedback: (message, {isError = false}) {
        if (mounted) showAppToast(context, message, isError: isError);
      },
    );
    _controller.initialize();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  Future<void> _openFullscreen(int index, bool canEdit) async {
    await AppNav.push(
      context,
      FullscreenViewer(
        items: List.generate(_controller.submission.pages.length, (page) {
          return ViewerPageItem(
            apiPath:
                'img?e=${widget.exam.id}&c=${_controller.code}&i=${_controller.submission.pages[page].i}',
            strokes: _controller.strokesPerPage[page],
          );
        }),
        initialIndex: index,
        editable: canEdit,
        initialTool: _controller.tool,
        strokeWidth: _controller.strokeWidth,
        initialInkColor: _controller.inkColor,
        onPushUndo: _controller.pushUndo,
        modelAnswerIds: canEdit ? widget.exam.aimgs : const [],
        onRedo: _controller.redo,
        onUndo: _controller.undo,
        onStrokesChanged: _controller.notifyViewChanged,
      ),
      fullscreenDialog: true,
    );
  }

  Future<void> _addQuickPhrase() async {
    final themeProvider = context.read<ThemeProvider>();
    final added = await themeProvider.addQuickPhrase(
      _controller.newPhraseController.text,
    );
    if (!mounted) return;
    if (!added) {
      showAppToast(context, 'الحد الأقصى 12 عبارة', isError: true);
    } else {
      _controller.newPhraseController.clear();
      showAppToast(context, 'تم حفظ العبارة');
    }
  }

  Future<void> _save(bool next) async {
    final shouldClose = await _controller.save(next: next);
    if (shouldClose && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) {
      final themeProvider = context.watch<ThemeProvider>();
      final colors = themeProvider.colors(context);
      final role = context.watch<AuthProvider>().user?.role ?? '';
      final data = GradingPaperViewData(
        exam: widget.exam,
        code: _controller.code,
        name: _controller.name,
        role: role,
        loading: _controller.loading,
        saving: _controller.saving,
        submission: _controller.submission,
        objection: _controller.objection,
        strokesPerPage: _controller.strokesPerPage,
        undoStack: _controller.undoStack,
        tool: _controller.tool,
        inkColor: _controller.inkColor,
        zoom: _controller.zoom,
        strokeWidth: _controller.strokeWidth,
        scoreControllers: _controller.scoreControllers,
        commentController: _controller.commentController,
        objectionReplyController: _controller.objectionReplyController,
        newPhraseController: _controller.newPhraseController,
        speechAvailable: _controller.speechAvailable,
        listening: _controller.listening,
        colors: colors,
        themeProvider: themeProvider,
      );
      final callbacks = GradingPaperViewCallbacks(
        onToolChanged: _controller.setTool,
        onColorChanged: _controller.setInkColor,
        onStrokeWidthChanged: _controller.setStrokeWidth,
        onZoomChanged: _controller.setZoom,
        onUndo: _controller.undo,
        onPushUndo: _controller.pushUndo,
        onOpenFullscreen: _openFullscreen,
        onReply: _controller.sendObjectionReply,
        onAppendComment: _controller.appendToComment,
        onToggleDictation: _controller.toggleVoiceDictation,
        onAddPhrase: _addQuickPhrase,
        onSave: _save,
      );
      return AbsorbPointer(
        absorbing: data.saving,
        child: GradingPaperView(
          controller: _controller,
          data: data,
          callbacks: callbacks,
        ),
      );
    },
  );
}
