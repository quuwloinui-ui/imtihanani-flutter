import 'dart:convert';
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../widgets/status_tag.dart';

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
    this.graderCode = "",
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
        .map((_) => TextEditingController()..addListener(_edited))
        .toList();
    commentController = TextEditingController()..addListener(_edited);
    objectionReplyController = TextEditingController();
    newPhraseController = TextEditingController();
  }

  final ExamModel exam;
  final String graderCode;
  final redoStack = <UndoEntry>[];
  static const _store = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  static Future<void> _writes = Future.value();
  static String _key(List<String> parts) =>
      'paper_${base64Url.encode(utf8.encode(jsonEncode(parts)))}';
  static Future<String?> lastPaper(String grader, String exam) async {
    if (grader.isEmpty) return null;
    try {
      await _writes;
      return await _store.read(key: _key([grader, exam]));
    } catch (e, st) {
      AppLog.error('grading.resume', e, st);
      return null;
    }
  }

  String get _draftKey => _key([graderCode, exam.id, code]);
  String get _structure => jsonEncode(exam.qs.map((q) => q.toJson()).toList());
  bool dirty = false;
  bool loadError = false;
  String draftStatus = '';
  Timer? _timer;
  int _generation = 0;
  void _edited() {
    if (loading || _disposed) return;
    dirty = true;
    _generation++;
    _timer?.cancel();
    draftStatus = '';
    if (graderCode.isNotEmpty && _revision != null) {
      _timer = Timer(const Duration(milliseconds: 550), flush);
    }
    _notify();
  }

  void _queue(String key, String? value, {bool draft = false}) {
    final gen = _generation;
    final seq = _loadSeq;
    _writes = _writes.then((_) async {
      String message;
      try {
        if (value == null) {
          await _store.delete(key: key);
        } else {
          await _store.write(key: key, value: value);
        }
        message = 'حُفظت مسودة على الجهاز • لم تُرسل بعد';
      } catch (e, st) {
        AppLog.error('grading.storage', e, st);
        message = 'تعذّر حفظ المسودة على الجهاز';
      }
      if (draft &&
          !_disposed &&
          seq == _loadSeq &&
          gen == _generation &&
          dirty) {
        draftStatus = message;
        _notify();
      }
    });
  }

  void flush() {
    _timer?.cancel();
    if (!dirty ||
        loading ||
        graderCode.isEmpty ||
        _revision == null ||
        _disposed) {
      return;
    }
    _queue(
      _draftKey,
      jsonEncode({
        'when': DateTime.now().millisecondsSinceEpoch,
        'revision': _revision,
        'structure': _structure,
        'scores': scoreControllers.map((c) => c.text).toList(),
        'comment': commentController.text,
        'ann': strokesPerPage,
      }),
      draft: true,
    );
  }

  Future<void> _restore(int seq) async {
    if (graderCode.isEmpty || _revision == null || submission.pages.isEmpty) {
      return;
    }
    final key = _draftKey;
    _queue(_key([graderCode, exam.id]), code);
    try {
      await _writes;
      final raw = await _store.read(key: key);
      if (raw == null || _disposed || seq != _loadSeq) return;
      final saved = jsonDecode(raw) as Map;
      if (saved['revision'] != _revision ||
          saved['structure'] != _structure ||
          DateTime.now().millisecondsSinceEpoch - (saved['when'] as int) >
              const Duration(days: 7).inMilliseconds) {
        _queue(key, null);
        return;
      }
      final pages = (saved['ann'] as List)
          .map(
            (p) => (p as List)
                .map((s) => DrawStroke.fromJson(Map<String, dynamic>.from(s)))
                .toList(),
          )
          .toList();
      final grades = List<String>.from(saved['scores']);
      final comment = saved['comment'] as String;
      if (pages.length != strokesPerPage.length ||
          grades.length != scoreControllers.length) {
        return;
      }
      strokesPerPage = pages;
      for (int i = 0; i < grades.length; i++) {
        scoreControllers[i].text = grades[i];
      }
      commentController.text = comment;
      dirty = true;
      draftStatus = 'تم استرجاع مسودتك • لم تُرسل بعد';
    } catch (e, st) {
      AppLog.error('grading.restore', e, st);
    }
  }

  static double? parseScore(String text) {
    var s = text.trim().replaceAll(RegExp('[,،٫]'), '.');
    for (int i = 0; i < 10; i++) {
      s = s.replaceAll('٠١٢٣٤٥٦٧٨٩'[i], '$i').replaceAll('۰۱۲۳۴۵۶۷۸۹'[i], '$i');
    }
    if (!RegExp(r'^([0-9]+(\.[0-9]?)?|\.[0-9])$').hasMatch(s)) return null;
    final parsed = double.tryParse(s);
    return parsed != null && parsed.isFinite ? parsed : null;
  }

  int? _prefetchedIn;
  Uint8List? _firstPage;
  Uint8List? get firstPage =>
      _prefetchedIn == AuthImageCache.generation ? _firstPage : null;
  Uint8List? _nextPage;
  String? _nextCode;
  StudentSubRow? get pending {
    final ended =
        exam.statusAt(DateTime.now().millisecondsSinceEpoch) == ExamStatus.end;
    for (final row in allRows) {
      if (row.code != code &&
          row.n > 0 &&
          (row.done || ended) &&
          !row.graded &&
          !_gradedCodes.contains(row.code)) {
        return row;
      }
    }
    return null;
  }

  Future<void> _prepare(int seq) async {
    final row = pending;
    if (graderCode.isEmpty || row == null || !row.done) return;
    await Future<void>.delayed(const Duration(seconds: 1));
    if (_disposed || seq != _loadSeq) return;
    final session = AuthImageCache.generation;
    try {
      final bytes = await AuthImageCache.load(
        'img?e=${exam.id}&c=${row.code}&i=0',
      );
      if (!_disposed && seq == _loadSeq) {
        _nextPage = bytes;
        _nextCode = row.code;
        _prefetchedIn = session;
      }
    } catch (e, st) {
      AppLog.error('grading.prefetch', e, st);
    }
  }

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
    flush();
    dirty = false;
    draftStatus = '';
    loading = true;
    _firstPage = null;
    loadError = false;
    redoStack.clear();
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
      await _restore(seq);
      if (_disposed || seq != _loadSeq) return;
      if (_prefetchedIn == AuthImageCache.generation &&
          _nextCode == code &&
          loaded.done &&
          loaded.pages.isNotEmpty &&
          loaded.pages.first.i == 0) {
        _firstPage = _nextPage;
      }
      _nextPage = null;
      _nextCode = null;
      unawaited(_prepare(seq));
      loading = false;
      _notify();
    } catch (error) {
      if (_disposed || seq != _loadSeq) return;
      loading = false;
      loadError = true;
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

  void notifyViewChanged() => _edited();

  void pushUndo(List<DrawStroke> target, String snapshot) {
    redoStack.clear();
    undoStack.add(UndoEntry(target, snapshot));
    if (undoStack.length > 40) undoStack.removeAt(0);
  }

  void undo() => _move(undoStack, redoStack);
  void redo() => _move(redoStack, undoStack);
  void _move(List<UndoEntry> source, List<UndoEntry> target) {
    if (source.isEmpty) return;
    final entry = source.removeLast();
    target.add(UndoEntry(entry.targetList, jsonEncode(entry.targetList)));
    final decoded = jsonDecode(entry.snapshotJson) as List;
    entry.targetList
      ..clear()
      ..addAll(
        decoded.whereType<Map>().map(
          (row) => DrawStroke.fromJson(Map<String, dynamic>.from(row)),
        ),
      );
    _edited();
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
    if (saving || loading) return;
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
        if (_disposed || seq != _loadSeq || saving) return;
        if (result.finalResult && result.recognizedWords.trim().isNotEmpty) {
          appendToComment(result.recognizedWords.trim());
        }
      },
    );
  }

  void changeStudent(StudentSubRow row) {
    flush();
    dirty = false;
    if (listening) {
      unawaited(_speech.stop());
      listening = false;
    }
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
      final parsed = parseScore(scoreControllers[index].text);
      if (parsed == null || parsed < 0 || parsed > exam.qs[index].max) {
        onFeedback(
          'راجع درجة السؤال ${index + 1} • أدخل من 0 إلى ${Formatters.formatNum(exam.qs[index].max)} بمنزلة عشرية واحدة كحد أقصى',
          isError: true,
        );
        return false;
      }
      scores.add(parsed);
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
      if (result['ok'] != true) {
        onFeedback(
          'لم يصل تأكيد حفظ الدرجة. بقيت المسودة لديك.',
          isError: true,
        );
        return false;
      }
      _revision = result['revision']?.toString();
      _timer?.cancel();
      dirty = false;
      draftStatus = '';
      if (graderCode.isNotEmpty) _queue(_draftKey, null);
      onFeedback(
        result['sent'] == true
            ? 'تم حفظ الدرجة وإرسال إشعار للطالب'
            : 'تم حفظ الدرجة',
      );
      _gradedCodes.add(code);
      if (next) {
        final nextRow = pending;
        if (nextRow != null) {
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
    flush();
    _disposed = true;
    _nextPage = null;
    _firstPage = null;
    _speech.stop();
    for (final controller in scoreControllers) {
      controller
        ..removeListener(_edited)
        ..dispose();
    }
    commentController.dispose();
    objectionReplyController.dispose();
    newPhraseController.dispose();
    super.dispose();
  }
}
