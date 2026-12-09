import 'base_repository.dart';
import '../models/exam_model.dart';
import '../models/submission_model.dart';

/// مستودع الامتحانات والتسليمات مع تخزين مؤقت في الذاكرة لتسريع التنقل
class ExamRepository extends BaseRepository {
  ExamRepository([super.gateway]);
  static final ExamRepository instance = ExamRepository();

  List<ExamModel>? _cachedExams;
  DateTime? _examsFetchedAt;

  Future<({List<ExamModel> exams, int? serverNow})> getExams(
      {bool forceRefresh = false}) async {
    final now = DateTime.now();
    if (!forceRefresh &&
        _cachedExams != null &&
        _examsFetchedAt != null &&
        now.difference(_examsFetchedAt!).inSeconds < 20) {
      return (exams: _cachedExams!, serverNow: null);
    }

    final res = await api.get('exams${forceRefresh ? "?fresh=1" : ""}');
    final list = ((res['exams'] as List?) ?? [])
        .whereType<Map>()
        .map((e) => ExamModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    _cachedExams = list;
    _examsFetchedAt = now;
    final serverNow = res['now'] is num ? (res['now'] as num).toInt() : null;
    return (exams: list, serverNow: serverNow);
  }

  Future<List<SubmissionModel>> getMySubmissions() async {
    final res = await api.get('my');
    return ((res['subs'] as List?) ?? [])
        .whereType<Map>()
        .map((s) => SubmissionModel.fromJson(Map<String, dynamic>.from(s)))
        .toList();
  }

  void invalidateExams() {
    _cachedExams = null;
    _examsFetchedAt = null;
  }

  /// نسخة خام للشاشات التي تحتاج الحقول الإضافية في الرد.
  Future<Map<String, dynamic>> examsRaw({bool fresh = false}) =>
      api.get('exams${fresh ? "?fresh=1" : ""}');
  Future<Map<String, dynamic>> mySubmissionsRaw() => api.get('my');

  Future<Map<String, dynamic>> save(Map<String, dynamic> body) async {
    final res = await api.post('exam', body);
    invalidateExams();
    return res;
  }

  Future<Map<String, dynamic>> end(String id) async {
    final res = await api.post('exam/end', {'id': id});
    invalidateExams();
    return res;
  }

  Future<Map<String, dynamic>> remove(String id) async {
    final res = await api.post('exam/del', {'id': id});
    invalidateExams();
    return res;
  }

  Future<Map<String, dynamic>> setPublished(String id, dynamic value) async {
    final res = await api.post('exam/pub', {'id': id, 'v': value});
    invalidateExams();
    return res;
  }

  Future<Map<String, dynamic>> uploadImage(Map<String, dynamic> body) =>
      api.post('imgup', body);
  Future<Map<String, dynamic>> deleteImage(String examId, String picId) =>
      api.post('imgdel', {'exam': examId, 'id': picId});
}
