import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../widgets/status_tag.dart';
import '../../core/storage/prefs_storage.dart';
import '../../core/utils/app_log.dart';
import '../../models/exam_model.dart';
import '../../models/stats_model.dart';
import '../../models/submission_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/upload_queue_provider.dart';
import '../../repositories/grading_repository.dart';
import '../../services/notification_service.dart';

class StudentExamDetailController extends ChangeNotifier {
  StudentExamDetailController({
    required this.exam,
    required this.authProvider,
    required this.uploadQueueProvider,
    required this.onMessage,
    required this.onCelebrate,
    GradingRepository? repository,
  }) : _repository = repository ?? GradingRepository.instance;

  final ExamModel exam;
  final AuthProvider authProvider;
  final UploadQueueProvider uploadQueueProvider;
  final void Function(String message, {bool isError}) onMessage;
  final VoidCallback onCelebrate;
  final GradingRepository _repository;

  SubmissionModel sub = const SubmissionModel();
  ObjectionModel? obj;
  RankResult? rank;
  String _sv = '';
  bool loading = true;
  bool finishing = false;
  bool _warned5 = false;
  bool _warned1 = false;
  bool _celebrated = false;

  Timer? _clockTimer;
  Timer? _pollTimer;
  int _pollIdle = 0;
  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void start() {
    uploadQueueProvider.onBatchCompleted = () => pollOnce(force: true);
    loadInitial();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) => onTick());
  }

  void pausePolling() {
    _pollTimer?.cancel();
  }

  void resumePolling() {
    pollOnce(force: true);
  }

  void onTick() {
    if (_disposed) return;
    final nowMs = authProvider.nowMs();
    final st = exam.statusAt(nowMs);
    if (st == ExamStatus.open) {
      final left = exam.start + exam.mins * 60000 - nowMs;
      if (left <= 300000 && !_warned5) {
        _warned5 = true;
        HapticFeedback.heavyImpact();
        onMessage('اقترب انتهاء الوقت — بقي أقل من 5 دقائق', isError: true);
      }
      if (left <= 60000 && !_warned1) {
        _warned1 = true;
        HapticFeedback.heavyImpact();
        onMessage('بقيت أقل من دقيقة! أنهِ رفع صفحاتك', isError: true);
      }
    }
    _notify();
  }

  Future<void> loadInitial() async {
    try {
      final res = await _repository.mySubmission(exam.id);
      if (_disposed) return;
      _applySubResponse(res);
      if (exam.pub) {
        unawaited(
          _repository
              .ranking(exam.id)
              .then((r) {
                if (!_disposed) {
                  rank = RankResult.fromJson(r);
                  _notify();
                }
              })
              .catchError((_) {}),
        );
      }
      loading = false;
      _notify();
      _scheduleNextPoll();
    } catch (e) {
      if (_disposed) return;
      loading = false;
      _notify();
      onMessage(e.toString(), isError: true);
    }
  }

  void _applySubResponse(Map<String, dynamic> res) {
    _sv = (res['v'] ?? '').toString();
    sub = res['sub'] is Map
        ? SubmissionModel.fromJson(Map<String, dynamic>.from(res['sub']))
        : const SubmissionModel();
    obj = res['obj'] is Map
        ? ObjectionModel.fromJson(Map<String, dynamic>.from(res['obj']))
        : null;

    if (sub.graded) {
      NotificationService.instance.syncExamNotifications(
        exams: [exam],
        submissions: {exam.id: sub},
        nowMs: authProvider.nowMs(),
      );
    }
    if (sub.graded && !_celebrated) {
      _celebrated = true;
      final mx = exam.maxScore;
      final code = authProvider.user?.code ?? '';
      if (mx > 0 &&
          sub.total / mx >= 0.8 &&
          !PrefsStorage.hasCelebrated(code, exam.id)) {
        PrefsStorage.markCelebrated(code, exam.id);
        Future.delayed(const Duration(milliseconds: 500), () {
          if (!_disposed) onCelebrate();
        });
      }
    }
  }

  void _scheduleNextPoll() {
    _pollTimer?.cancel();
    final nowMs = authProvider.nowMs();
    final st = exam.statusAt(nowMs);
    if (sub.graded && st != ExamStatus.open) return;

    final delays = st == ExamStatus.open
        ? [20, 30, 45, 60, 90]
        : [30, 45, 60, 90];
    final sec = delays[_pollIdle.clamp(0, delays.length - 1)];
    _pollTimer = Timer(Duration(seconds: sec), () => pollOnce());
  }

  Future<void> pollOnce({bool force = false}) async {
    if (_disposed) return;
    if (force) _pollIdle = 0;
    try {
      final res = await _repository.mySubmissionIfChanged(exam.id, _sv);
      if (_disposed) return;
      if (res['same'] == true) {
        _pollIdle++;
      } else {
        _pollIdle = 0;
        _applySubResponse(res);
        _notify();
      }
    } catch (e, st) {
      AppLog.error('student_exam_detail_controller', e, st);
      _pollIdle++;
    }
    _scheduleNextPoll();
  }

  Future<void> enqueueFiles(List<XFile> files) async {
    if (files.isEmpty) return;
    try {
      final dups = await uploadQueueProvider.enqueueFiles(exam.id, files);
      if (!_disposed && dups > 0) {
        onMessage('تم تجاهل $dups صورة مكررة', isError: true);
      }
    } catch (e, st) {
      AppLog.error('submission.enqueue', e, st);
      if (!_disposed) {
        onMessage(
          'تعذّر حفظ الصورة، تحقق من المساحة وأعد اختيارها',
          isError: true,
        );
      }
    }
  }

  Future<void> replacePage(int pageIndex, XFile file) async {
    onMessage('جارٍ استبدال الصورة…');
    try {
      await uploadQueueProvider.replacePage(exam.id, pageIndex, file);
      AuthImageCache.invalidate('img?e=${exam.id}');
      if (!_disposed) {
        onMessage('تم استبدال الصورة');
        await pollOnce(force: true);
      }
    } catch (e) {
      if (!_disposed) onMessage(e.toString(), isError: true);
    }
  }

  Future<void> finishSubmission() async {
    if (_disposed || finishing || sub.done) return;
    if (uploadQueueProvider.isBusy) {
      onMessage('انتظر انتهاء رفع الصور', isError: true);
      return;
    }
    finishing = true;
    _notify();
    try {
      await _repository.finish(exam.id);
      if (!_disposed) {
        onMessage('تم إنهاء التسليم');
        await pollOnce(force: true);
      }
    } catch (e) {
      if (!_disposed) onMessage(e.toString(), isError: true);
    } finally {
      if (!_disposed) {
        finishing = false;
        _notify();
      }
    }
  }

  Future<void> submitObjection(int selectedQ, String text) async {
    await _repository.objection({
      'exam': exam.id,
      'q': selectedQ,
      'text': text.trim(),
    });
  }

  @override
  void dispose() {
    _disposed = true;
    uploadQueueProvider.onBatchCompleted = null;
    _clockTimer?.cancel();
    _pollTimer?.cancel();
    super.dispose();
  }
}
