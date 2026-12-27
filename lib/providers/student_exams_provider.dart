import 'dart:async' show unawaited;

import 'package:flutter/foundation.dart';

import '../models/exam_model.dart';
import '../models/submission_model.dart';
import '../repositories/exam_repository.dart';
import '../services/notification_service.dart';
import 'auth_provider.dart';

/// حالة شاشة امتحانات الطالب: التحميل والترتيب ومزامنة الإشعارات.
/// المنطق هنا (قابل للاختبار) والشاشة تعرض فقط.
class StudentExamsProvider extends ChangeNotifier {
  final ExamRepository _repo;
  StudentExamsProvider({ExamRepository? repo})
    : _repo = repo ?? ExamRepository.instance;

  bool _loading = true;
  String? _error;
  List<ExamModel> _exams = const [];
  Map<String, SubmissionModel> _mine = const {};
  bool _disposed = false;

  bool get loading => _loading;
  String? get error => _error;
  List<ExamModel> get exams => _exams;
  Map<String, SubmissionModel> get mine => _mine;

  /// المفتوحة أولاً، ثم القادمة (الأقرب أولاً)، ثم المنتهية (الأحدث أولاً)
  static List<ExamModel> sortForStudent(List<ExamModel> list, int nowMs) {
    int rankOf(ExamStatus st) =>
        st == ExamStatus.open ? 0 : (st == ExamStatus.up ? 1 : 2);
    final out = [...list];
    out.sort((a, b) {
      final sa = a.statusAt(nowMs);
      final sb = b.statusAt(nowMs);
      final cmp = rankOf(sa).compareTo(rankOf(sb));
      if (cmp != 0) return cmp;
      return sa == ExamStatus.end
          ? b.start.compareTo(a.start)
          : a.start.compareTo(b.start);
    });
    return out;
  }

  String? _owner;
  int _revision = 0;
  void bindAccount(String? code) {
    if (_owner == code) return;
    _owner = code;
    _revision++;
    _loading = true;
    _exams = const [];
    _mine = const {};
    _error = null;
    _notify();
  }

  Future<void> load(AuthProvider auth) async {
    bindAccount(auth.user?.code);
    final revision = ++_revision;
    _loading = true;
    _error = null;
    _notify();
    try {
      final results = await Future.wait([
        _repo.examsRaw(),
        _repo.mySubmissionsRaw(),
      ]);
      if (_disposed || revision != _revision || auth.user?.code != _owner) {
        return;
      }
      final eRes = results[0];
      final mRes = results[1];
      if (eRes['now'] is num) {
        auth.updateServerTime((eRes['now'] as num).toInt());
      }

      final examsList = ((eRes['exams'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => ExamModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      final subsList = ((mRes['subs'] as List?) ?? [])
          .whereType<Map>()
          .map((s) => SubmissionModel.fromJson(Map<String, dynamic>.from(s)))
          .toList();

      final mineMap = <String, SubmissionModel>{
        for (final s in subsList) s.exam: s,
      };
      final nowMs = auth.nowMs();
      final sorted = sortForStudent(examsList, nowMs);

      unawaited(
        NotificationService.instance.syncExamNotifications(
          exams: sorted,
          submissions: mineMap,
          nowMs: nowMs,
        ),
      );
      _exams = sorted;
      _mine = mineMap;
      _loading = false;
    } catch (e) {
      if (_disposed || revision != _revision || auth.user?.code != _owner) {
        return;
      }
      _error = e.toString();
      _loading = false;
    }
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
