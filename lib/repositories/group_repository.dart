import 'base_repository.dart';

class GroupRepository extends BaseRepository {
  GroupRepository([super.gateway]);
  static final GroupRepository instance = GroupRepository();

  Future<Map<String, dynamic>> groups() => api.get('groups');
  Future<Map<String, dynamic>> classes() => api.get('classes');
  Future<Map<String, dynamic>> subjects() => api.get('subjects');
  Future<Map<String, dynamic>> assignments(String groupId) =>
      api.get('assignments?group=${BaseRepository.q(groupId)}');

  Future<Map<String, dynamic>> saveGroup(Map<String, dynamic> body) =>
      api.post('group', body);
  Future<Map<String, dynamic>> deleteGroup(Map<String, dynamic> body) =>
      api.post('group/del', body);
  Future<Map<String, dynamic>> saveAssignment(Map<String, dynamic> body) =>
      api.post('assignment', body);

  /// [isClass] true للصف، false للمادة
  Future<Map<String, dynamic>> saveMeta(
          bool isClass, Map<String, dynamic> body) =>
      api.post(isClass ? 'class' : 'subject', body);
  Future<Map<String, dynamic>> deleteMeta(
          bool isClass, Map<String, dynamic> body) =>
      api.post(isClass ? 'class/del' : 'subject/del', body);
}
