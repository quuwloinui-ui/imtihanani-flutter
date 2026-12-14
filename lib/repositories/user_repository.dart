import 'base_repository.dart';

class UserRepository extends BaseRepository {
  UserRepository([super.gateway]);
  static final UserRepository instance = UserRepository();

  /// role: student | grader | assistant | teacher | deputy | group_admin
  Future<Map<String, dynamic>> byRole(String role, {bool fresh = false}) =>
      api.get('users?role=$role${fresh ? "&fresh=1" : ""}');

  Future<Map<String, dynamic>> save(Map<String, dynamic> body) =>
      api.post('user', body);
  Future<Map<String, dynamic>> edit(Map<String, dynamic> body) =>
      api.post('user/edit', body);
  Future<Map<String, dynamic>> setGroups(Map<String, dynamic> body) =>
      api.post('user/groups', body);
  Future<Map<String, dynamic>> remove(Map<String, dynamic> body) =>
      api.post('user/del', body);
  Future<Map<String, dynamic>> bulkImport(Map<String, dynamic> body) =>
      api.post('users/bulk', body);
  Future<Map<String, dynamic>> autoAssign() =>
      api.post('assign/auto', <String, dynamic>{});

  Future<Map<String, dynamic>> findStudent(String query) =>
      api.get('student/find?q=${BaseRepository.q(query)}');

  Future<Map<String, dynamic>> registerPushToken(
    String token, {
    String platform = '',
  }) =>
      api.post('push/register', {'token': token, 'platform': platform});

  Future<Map<String, dynamic>> unregisterPushToken(String token) =>
      api.post('push/unregister', {'token': token});
}
