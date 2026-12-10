import 'base_repository.dart';

class AiRepository extends BaseRepository {
  AiRepository([super.gateway]);
  static final AiRepository instance = AiRepository();

  Future<Map<String, dynamic>> ask(Map<String, dynamic> body) =>
      api.post('ai/ask', body);

  Future<Map<String, dynamic>> profile() => api.get('ai/profile');

  Future<Map<String, dynamic>> reciteCheck(Map<String, dynamic> body) =>
      api.post('ai/recite-check', body);

  Future<Map<String, dynamic>> generateSchedule(Map<String, dynamic> body) =>
      api.post('ai/schedule', body);
}
