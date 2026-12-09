import 'base_repository.dart';

/// تفضيلات المستخدم المحفوظة على الخادم (الثيم والعبارات السريعة)
class PrefsRepository extends BaseRepository {
  PrefsRepository([super.gateway]);
  static final PrefsRepository instance = PrefsRepository();

  Future<Map<String, dynamic>> load() => api.get('prefs');
  Future<Map<String, dynamic>> save(Map<String, dynamic> body) =>
      api.post('prefs', body);
}
