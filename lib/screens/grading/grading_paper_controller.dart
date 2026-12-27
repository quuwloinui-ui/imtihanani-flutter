import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../core/utils/app_log.dart';
import '../../core/utils/formatters.dart';
import '../../models/exam_model.dart';
import '../../models/submission_model.dart';
import '../../repositories/grading_repository.dart';
import '../../widgets/drawing_canvas.dart';

class GradingPaperController extends ChangeNotifier {
  GradingPaperController({
    required this.exam,
    required String studentCode,
    required String studentName,
    required this.allRows,
    required this.inkColor,
    required this.onFeedback,
    GradingRepository? repository,
    SpeechToText? speech,
  }) : code = studentCode,
       name = studentName,
       _repository = repository ?? GradingRepository.instance,
       _speech = speech ?? SpeechToText() {
    scoreControllers = exam.qs
        .map((_) => TextEditingController()..addListener(_notify))
        .toList();
    commentController = TextEditingController();
    objectionReplyController = TextEditingController();
    newPhraseController = TextEditingController();
  }

  final ExamModel exam;
  final List<StudentSubRow> allRows;
  final GradingRepository _repository;
  final SpeechToText _speech;
  final void Function(String message, {bool isError}) onFeedback;

  String code;
  String name;
  bool loading = true;
  bool saving = false;
  SubmissionModel submission = const SubmissionModel();
  ObjectionModel? objection;
  List<List<DrawStroke>> strokesPerPage = [];
  final List<UndoEntry> undoStack = [];
  DrawTool tool = DrawTool.hand;
  Color inkColor;
  double zoom = 1.0;
  double strokeWidth = 3.0;
  late final List<TextEditingController> scoreControllers;
  late final TextEditingController commentController;
  late final TextEditingController objectionReplyController;
  late final TextEditingController newPhraseController;
  bool speechAvailable = false;
  bool listening = false;
  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void initialize() {
    _initializeSpeech();
    loadPaper();
  }

  Future<void> _initializeSpeech() async {
    try {
      speechAvailable = await _speech.initialize();
      _notify();
    } catch (error, stack) {
      AppLog.error('grading_paper_screen', error, stack);
    }
  }

  final Set<String> _gradedCodes = {};
  int _loadSeq = 0;
  String? _revision;

  Future<void> loadPaper() async {
    if (_disposed) return;
    final seq = ++_loadSeq;
    _revision = null;
    submission = const SubmissionModel();
    objection = null;
    strokesPerPage = [];
    commentController.clear();
    objectionReplyController.clear();
    for (final input in scoreControllers) {
      input.clear();
    }
    loading = true;
    undoStack.clear();
    tool = DrawTool.hand;
    zoom = 1.0;
    _notify();
    try {
      final response = await _repository.studentSubmission(exam.id, code);
      if (_disposed || seq != _loadSeq) return;
      final loaded = response['sub'] is Map
          ? SubmissionModel.fromJson(Map<String, dynamic>.from(response['sub']))
          : const SubmissionModel();
      final loadedObjection = response['obj'] is Map
          ? ObjectionModel.fromJson(Map<String, dynamic>.from(response['obj']))
          : null;
      strokesPerPage = List.generate(loaded.pages.length, (index) {
        if (index < loaded.annotations.length) {
          return List<DrawStroke>.from(loaded.annotations[index]);
        }
        return <DrawStroke>[];
      });
      for (var index = 0; index < scoreControllers.length; index++) {
        scoreControllers[index].text =
            loaded.graded &&
                index < loaded.scores.length &&
                loaded.scores[index] != null
            ? Formatters.formatNum(loaded.scores[index])
            : '';
      }
      commentController.text = loaded.comment;
      objectionReplyController.clear();
      _revision = response['revision']?.toString();
      submission = loaded;
      objection = loadedObjection;
      loading = false;
      _notify();
    } catch (error) {
      if (_disposed || seq != _loadSeq) return;
      loading = false;
      _notify();
      if (!_disposed && seq == _loadSeq) {
        onFeedback(error.toString(), isError: true);
      }
    }
  }

  void setTool(DrawTool value) {
    tool = value;
    _notify();
  }

  void setInkColor(Color value) {
    inkColor = value;
    tool = DrawTool.pen;
    _notify();
  }

  void setStrokeWidth(double value) {
    strokeWidth = value;
    _notify();
  }

  void setZoom(double value) {
    zoom = value.clamp(0.5, 3.0);
    _notify();
  }

  void notifyViewChanged() => _notify();

  void pushUndo(List<DrawStroke> target, String snapshot) {
    undoStack.add(UndoEntry(target, snapshot));
    if (undoStack.length > 40) undoStack.removeAt(0);
  }

  void undo() {
    if (undoStack.isEmpty) return;
    final entry = undoStack.removeLast();
    final decoded = jsonDecode(entry.snapshotJson) as List;
    entry.targetList
      ..clear()
      ..addAll(
        decoded.whereType<Map>().map(
          (row) => DrawStroke.fromJson(Map<String, dynamic>.from(row)),
        ),
      );
    _notify();
  }

  void appendToComment(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    final current = commentController.text.trim();
    if (current.isEmpty) {
      commentController.text = trimmed;
    } else {
      final separator = RegExp(r'[.،!؟]$').hasMatch(current) ? ' ' : '، ';
      commentController.text = '$current$separator$trimmed';
    }
  }

  Future<void> toggleVoiceDictation() async {
    if (listening) {
      await _speech.stop();
      if (_disposed) return;
      listening = false;
      _notify();
      return;
    }
    listening = true;
    _notify();
    final seq = _loadSeq;
    await _speech.listen(
      listenOptions: SpeechListenOptions(localeId: 'ar-IQ'),
      onResult: (result) {
        if (_disposed || seq != _loadSeq) return;
        if (result.finalResult && result.recognizedWords.trim().isNotEmpty) {
          appendToComment(result.recognizedWords.trim());
        }
      },
    );
  }

  void changeStudent(StudentSubRow row) {
    code = row.code;
    name = row.name;
    loadPaper();
  }

  Future<bool> save({required bool next}) async {
    if (_disposed || saving || loading || submission.pages.isEmpty) {
      return false;
    }
    final seq = _loadSeq;
    final scores = <double>[];
    for (var index = 0; index < exam.qs.length; index++) {
      final parsed = double.tryParse(scoreControllers[index].text.trim());
      final raw = (parsed != null && parsed.isFinite) ? parsed : 0.0;
      scores.add(raw.clamp(0.0, exam.qs[index].max));
    }
    final annotations = strokesPerPage
        .map(
          (page) => jsonEncode(page.map((stroke) => stroke.toJson()).toList()),
        )
        .toList();
    saving = true;
    _notify();
    onFeedback('جارٍ الحفظ والإرسال…');
    try {
      final result = await _repository.grade({
        if (_revision != null) 'revision': _revision,
        'exam': exam.id,
        'code': code,
        'scores': scores,
        'comment': commentController.text,
        'ann': annotations,
      });
      if (_disposed || seq != _loadSeq) return false;
      _revision = result['revision']?.toString();
      onFeedback('تم حفظ الدرجة وإرسال إشعار للطالب');
      _gradedCodes.add(code);
      if (next) {
        final nextRow = allRows.firstWhere(
          (row) =>
              row.n > 0 &&
              !row.graded &&
              !_gradedCodes.contains(row.code) &&
              row.code != code,
          orElse: () => StudentSubRow(
            code: '',
            name: '',
            n: 0,
            graded: false,
            total: 0,
            obj: false,
          ),
        );
        if (nextRow.code.isNotEmpty) {
          changeStudent(nextRow);
          return false;
        }
      }
      return true;
    } catch (error) {
      if (!_disposed && seq == _loadSeq) {
        onFeedback(error.toString(), isError: true);
      }
      return false;
    } finally {
      saving = false;
      _notify();
    }
  }

  Future<void> sendObjectionReply() async {
    if (_disposed || loading || objection == null) return;
    final seq = _loadSeq;
    final reply = objectionReplyController.text.trim();
    if (reply.isEmpty) {
      onFeedback('اكتب الرد', isError: true);
      return;
    }
    try {
      final response = await _repository.replyObjection({
        'exam': exam.id,
        'code': code,
        'reply': reply,
      });
      if (_disposed || seq != _loadSeq) return;
      onFeedback(
        response['sent'] == true
            ? 'تم إرسال الرد للطالب'
            : 'تم حفظ الرد وإشعار الطالب',
      );
      await loadPaper();
    } catch (error) {
      if (!_disposed && seq == _loadSeq) {
        onFeedback(error.toString(), isError: true);
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _speech.stop();
    for (final controller in scoreControllers) {
      controller
        ..removeListener(_notify)
        ..dispose();
    }
    commentController.dispose();
    objectionReplyController.dispose();
    newPhraseController.dispose();
    super.dispose();
  }
}
