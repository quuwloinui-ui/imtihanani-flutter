import 'base_repository.dart';
import '../models/exam_model.dart';
import '../models/submission_model.dart';

/// مستودع الامتحانات والتسليمات مع تخزين مؤقت في الذاكرة لتسريع التنقل
class ExamRepository extends BaseRepository {
  ExamRepository([super.gateway]);
  static final ExamRepository instance = ExamRepository();

  List<ExamModel>? _cachedExams;
  int? _cachedServerNow;
  DateTime? _examsFetchedAt;

  Future<({List<ExamModel> exams, int? serverNow})> getExams({
    bool forceRefresh = false,
  }) async {
    final now = DateTime.now();
    if (!forceRefresh &&
        _cachedExams != null &&
        _examsFetchedAt != null &&
        now.difference(_examsFetchedAt!).inSeconds < 20) {
      final elapsedMs = now.difference(_examsFetchedAt!).inMilliseconds;
      return (
        exams: _cachedExams!,
        serverNow: _cachedServerNow != null
            ? _cachedServerNow! + elapsedMs
            : null,
      );
    }

    final res = await api.get('exams${forceRefresh ? "?fresh=1" : ""}');
    final rawExams = res['exams'];
    final list = (rawExams is List ? rawExams : const [])
        .whereType<Map>()
        .map((e) => ExamModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    final serverNow = res['now'] is num ? (res['now'] as num).toInt() : null;
    _cachedExams = list;
    _cachedServerNow = serverNow;
    _examsFetchedAt = now;
    return (exams: list, serverNow: serverNow);
  }

  Future<List<SubmissionModel>> getMySubmissions() async {
    final res = await api.get('my');
    final rawSubs = res['subs'];
    return (rawSubs is List ? rawSubs : const [])
        .whereType<Map>()
        .map((s) => SubmissionModel.fromJson(Map<String, dynamic>.from(s)))
        .toList();
  }

  void invalidateExams() {
    _cachedExams = null;
    _cachedServerNow = null;
    _examsFetchedAt = null;
  }

  /// نسخة خام للشاشات التي تحتاج الحقول الإضافية في الرد.
  Future<Map<String, dynamic>> examsRaw({bool fresh = false}) =>
      api.get('exams${fresh ? "?fresh=1" : ""}');
  Future<Map<String, dynamic>> mySubmissionsRaw() => api.get('my');

  // The server advertises this capability at login. Keep supporting older
  // Workers and mixed-version rollouts without caching any student results.
  Future<Map<String, dynamic>> studentOverview({
    required bool combined,
    bool averages = false,
  }) async {
    // Legacy exam payloads may include a placeholder map called "subs".
    // The authenticated /my endpoint owns both the rows and their averages.
    Map<String, dynamic> legacy(
      Map<String, dynamic> exams,
      Map<String, dynamic> mine,
    ) => {...exams, 'subs': mine['subs'], 'avg': mine['avg']};
    if (combined) {
      final result = await api.get('exams?mine=1${averages ? "&avg=1" : ""}');
      if (result['subs'] is List) return result;
      return legacy(result, await mySubmissionsRaw());
    }
    final data = await Future.wait([examsRaw(), mySubmissionsRaw()]);
    return legacy(data[0], data[1]);
  }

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

  Future<Map<String, dynamic>> uploadImage(Map<String, dynamic> body) async {
    final res = await api.post('imgup', body);
    invalidateExams();
    return res;
  }

  Future<Map<String, dynamic>> deleteImage(String examId, String picId) async {
    final res = await api.post('imgdel', {'exam': examId, 'id': picId});
    invalidateExams();
    return res;
  }
}
