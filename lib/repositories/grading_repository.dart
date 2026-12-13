import 'dart:typed_data';
import 'base_repository.dart';

/// التسليمات والتصحيح والاعتراضات والإحصائيات
class GradingRepository extends BaseRepository {
  GradingRepository([super.gateway]);
  static final GradingRepository instance = GradingRepository();

  Future<Map<String, dynamic>> mySubmission(String examId) =>
      api.get('sub?exam=${BaseRepository.q(examId)}');
  Future<Map<String, dynamic>> mySubmissionIfChanged(
          String examId, String version) =>
      api.get(
          'sub?exam=${BaseRepository.q(examId)}&v=${BaseRepository.q(version)}');
  Future<
      Map<String,
          dynamic>> studentSubmission(String examId, String code) => api.get(
      'sub?exam=${BaseRepository.q(examId)}&code=${BaseRepository.q(code)}');
  Future<Map<String, dynamic>> submissions(String examId) =>
      api.get('subs?exam=${BaseRepository.q(examId)}');
  Future<Map<String, dynamic>> submissionsIfChanged(
          String examId, String version) =>
      api.get(
          'subs?exam=${BaseRepository.q(examId)}&v=${BaseRepository.q(version)}');
  Future<Map<String, dynamic>> ranking(String examId) =>
      api.get('rank?exam=${BaseRepository.q(examId)}');
  Future<Map<String, dynamic>> stats(String examId) =>
      api.get('stats?exam=${BaseRepository.q(examId)}');
  Future<Map<String, dynamic>> monthly(String month) =>
      api.get('monthly?m=${BaseRepository.q(month)}');

  Future<Map<String, dynamic>> finish(String examId) =>
      api.post('finish', {'exam': examId});
  Future<Map<String, dynamic>> grade(Map<String, dynamic> body) =>
      api.post('grade', body);
  Future<Map<String, dynamic>> objection(Map<String, dynamic> body) =>
      api.post('obj', body);
  Future<Map<String, dynamic>> replyObjection(Map<String, dynamic> body) =>
      api.post('obj/reply', body);

  Future<Map<String, dynamic>> uploadPage(
          String examId, String key, Uint8List bytes) =>
      api.postBytes('upload?e=${BaseRepository.q(examId)}&k=${BaseRepository.q(key)}', bytes);
  Future<Map<String, dynamic>> replacePage(
          String examId, int index, String key, Uint8List bytes) =>
      api.postBytes(
          'replace?e=${BaseRepository.q(examId)}&i=$index&k=$key', bytes);
  Future<Map<String, dynamic>> sendAnnotatedPage(
          String examId, String code, int index, Uint8List bytes) =>
      api.postBytes(
        'sendimg?e=${BaseRepository.q(examId)}&c=${BaseRepository.q(code)}&i=$index',
        bytes,
      );
}
