import 'base_repository.dart';

class ChatRepository extends BaseRepository {
  ChatRepository([super.gateway]);
  static final ChatRepository instance = ChatRepository();

  Future<Map<String, dynamic>> news() => api.get('news');
  Future<Map<String, dynamic>> unread() => api.get('chat/unread');
  Future<Map<String, dynamic>> rooms() => api.get('rooms');

  /// [versionQuery] مثل `&v=abc` أو فارغ (يحدد الخادم إن كان لا جديد).
  Future<Map<String, dynamic>> newsFeed(String versionQuery) =>
      api.get('news?x=1$versionQuery');
  Future<Map<String, dynamic>> roomMessages(
          String roomId, String versionQuery) =>
      api.get('chat?room=${BaseRepository.q(roomId)}$versionQuery');
  Future<Map<String, dynamic>> markRead(
    String roomId,
    List<Map<String, Object>> items,
  ) => api.post('chat/read', {'room': roomId, 'items': items});

  Future<Map<String, dynamic>> history(String msgId) =>
      api.get('chat/hist?id=${BaseRepository.q(msgId)}');

  Future<Map<String, dynamic>> edit(Map<String, dynamic> body) =>
      api.post('chat/edit', body);
  Future<Map<String, dynamic>> send(Map<String, dynamic> body) =>
      api.post('chat/send', body);
  Future<Map<String, dynamic>> react(Map<String, dynamic> body) =>
      api.post('chat/react', body);
  Future<Map<String, dynamic>> remove(Map<String, dynamic> body) =>
      api.post('chat/del', body);
  Future<Map<String, dynamic>> clear(Map<String, dynamic> body) =>
      api.post('chat/clear', body);
  Future<Map<String, dynamic>> addNews(Map<String, dynamic> body) =>
      api.post('news/add', body);
  Future<Map<String, dynamic>> removeNews(Map<String, dynamic> body) =>
      api.post('news/del', body);
}
