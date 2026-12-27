import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../models/exam_model.dart';
import '../../../models/submission_model.dart';
import '../../../widgets/drawing_canvas.dart';

class GradingPaperViewData {
  const GradingPaperViewData({
    required this.exam,
    required this.code,
    required this.name,
    required this.role,
    required this.loading,
    required this.saving,
    required this.submission,
    required this.objection,
    required this.strokesPerPage,
    required this.undoStack,
    required this.tool,
    required this.inkColor,
    required this.zoom,
    required this.strokeWidth,
    required this.scoreControllers,
    required this.commentController,
    required this.objectionReplyController,
    required this.newPhraseController,
    required this.speechAvailable,
    required this.listening,
    required this.colors,
    required this.themeProvider,
  });

  final ExamModel exam;
  final String code;
  final String name;
  final String role;
  final bool loading;
  final bool saving;
  final SubmissionModel submission;
  final ObjectionModel? objection;
  final List<List<DrawStroke>> strokesPerPage;
  final List<UndoEntry> undoStack;
  final DrawTool tool;
  final Color inkColor;
  final double zoom;
  final double strokeWidth;
  final List<TextEditingController> scoreControllers;
  final TextEditingController commentController;
  final TextEditingController objectionReplyController;
  final TextEditingController newPhraseController;
  final bool speechAvailable;
  final bool listening;
  final AppThemeColors colors;
  final ThemeProvider themeProvider;
}

class GradingPaperViewCallbacks {
  const GradingPaperViewCallbacks({
    required this.onToolChanged,
    required this.onColorChanged,
    required this.onStrokeWidthChanged,
    required this.onZoomChanged,
    required this.onUndo,
    required this.onPushUndo,
    required this.onOpenFullscreen,
    required this.onReply,
    required this.onAppendComment,
    required this.onToggleDictation,
    required this.onAddPhrase,
    required this.onSave,
  });

  final ValueChanged<DrawTool> onToolChanged;
  final ValueChanged<Color> onColorChanged;
  final ValueChanged<double> onStrokeWidthChanged;
  final ValueChanged<double> onZoomChanged;
  final VoidCallback onUndo;
  final void Function(List<DrawStroke>, String) onPushUndo;
  final void Function(int index, bool canEdit) onOpenFullscreen;
  final VoidCallback onReply;
  final ValueChanged<String> onAppendComment;
  final VoidCallback onToggleDictation;
  final VoidCallback onAddPhrase;
  final ValueChanged<bool> onSave;
}
