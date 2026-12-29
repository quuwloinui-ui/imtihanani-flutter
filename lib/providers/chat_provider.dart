import '../repositories/chat_repository.dart';

import 'package:flutter/foundation.dart';

import '../core/constants/app_constants.dart';
import '../core/storage/prefs_storage.dart';
import '../models/chat_model.dart';
import '../core/utils/app_log.dart';

class ChatProvider extends ChangeNotifier {
  int _revision = 0;
  bool _disposed = false;

  @override
  void dispose() {
    _revision++;
    _disposed = true;
    super.dispose();
  }

  int _newsUnread = 0;
  Map<String, UnreadRoomInfo> _unreadRooms = {};
  int _dmUnreadTotal = 0;

  int get newsUnread => _newsUnread;
  int get dmUnreadTotal => _dmUnreadTotal;
  int get totalUnread => _newsUnread + _dmUnreadTotal;
  Map<String, UnreadRoomInfo> get unreadRooms => _unreadRooms;

  int unreadOfRoom(String roomId) {
    final info = _unreadRooms[roomId];
    if (info == null) return 0;
    final seen = PrefsStorage.getChatSeen()[roomId] ?? 0;
    final diff = info.n - seen;
    return diff > 0 ? diff : 0;
  }

  String unreadBadgeText(int count) => count >= 3 ? '+3' : count.toString();

  Future<void> markRoomSeen(String roomId) async {
    final info = _unreadRooms[roomId];
    if (info == null) return;
    final seen = PrefsStorage.getChatSeen();
    if ((seen[roomId] ?? 0) >= info.n) return;
    seen[roomId] = info.n;
    await PrefsStorage.setChatSeen(seen);
    _recomputeDmTotal();
    if (!_disposed) notifyListeners();
  }

  Map<String, int> unreadSnapshot() {
    final seen = PrefsStorage.getChatSeen();
    return {
      'news': _newsUnread,
      for (final item in _unreadRooms.entries)
        if (item.value.n > (seen[item.key] ?? 0))
          item.key: item.value.n - (seen[item.key] ?? 0),
    };
  }

  void _recomputeDmTotal() {
    final seen = PrefsStorage.getChatSeen();
    var sum = 0;
    for (final entry in _unreadRooms.entries) {
      final remaining = entry.value.n - (seen[entry.key] ?? 0);
      if (remaining > 0) sum += remaining;
    }
    _dmUnreadTotal = sum;
  }

  Future<void> refreshBadges(
    String role, {
    String? activeRoomId,
    bool inChatTab = false,
    bool loadingNewsFeed = false,
  }) async {
    final revision = ++_revision;
    final previous = _unreadRooms;
    final previousNews = _newsUnread;
    final previousTotal = _dmUnreadTotal;
    await Future.wait([
      if (!loadingNewsFeed) _loadNewsBadge(role),
      _loadUnreadDms(role, activeRoomId: activeRoomId, inChatTab: inChatTab),
    ]);
    if (_disposed || revision != _revision) return;
    if (previousNews != _newsUnread ||
        previousTotal != _dmUnreadTotal ||
        previous.length != _unreadRooms.length ||
        previous.entries.any(
          (entry) =>
              _unreadRooms[entry.key]?.n != entry.value.n ||
              _unreadRooms[entry.key]?.at != entry.value.at,
        )) {
      notifyListeners();
    }
  }

  Future<void> _loadNewsBadge(String role) async {
    if (AppConstants.isAdmin(role)) {
      _newsUnread = 0;
      return;
    }
    try {
      final revision = _revision;
      final res = await ChatRepository.instance.news();
      if (_disposed || revision != _revision) return;
      final seen = PrefsStorage.getNewsSeen();
      final list = (res['news'] as List?) ?? [];
      _newsUnread = list
          .whereType<Map>()
          .where((n) => ((n['at'] as num?)?.toInt() ?? 0) > seen)
          .length;
    } catch (e, st) {
      AppLog.error('chat_provider', e, st);
    }
  }

  Future<void> _loadUnreadDms(
    String role, {
    String? activeRoomId,
    bool inChatTab = false,
  }) async {
    if (role == 'student') {
      _unreadRooms = {};
      _dmUnreadTotal = 0;
      return;
    }
    try {
      final revision = _revision;
      final res = await ChatRepository.instance.unread();
      if (_disposed || revision != _revision) return;
      final u = res['u'];
      final map = <String, UnreadRoomInfo>{};
      if (u is Map) {
        u.forEach((k, v) {
          if (v is Map) {
            map[k.toString()] = UnreadRoomInfo.fromJson(
              Map<String, dynamic>.from(v),
            );
          }
        });
      }
      _unreadRooms = map;
      _recomputeDmTotal();
      if (inChatTab && activeRoomId != null && activeRoomId.startsWith('d_')) {
        await markRoomSeen(activeRoomId);
      }
    } catch (e, st) {
      AppLog.error('chat_provider', e, st);
    }
  }

  Future<void> markNewsSeen(int maxAt) async {
    final prev = PrefsStorage.getNewsSeen();
    if (maxAt > prev) {
      await PrefsStorage.setNewsSeen(maxAt);
    }
    if (_newsUnread == 0) return;
    _newsUnread = 0;
    if (!_disposed) notifyListeners();
  }

  void clear() {
    _revision++;
    _newsUnread = 0;
    _unreadRooms = {};
    _dmUnreadTotal = 0;
    if (!_disposed) notifyListeners();
  }
}
