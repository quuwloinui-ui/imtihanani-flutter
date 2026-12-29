import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/app_log.dart';
import '../../models/chat_model.dart';
import '../../providers/chat_provider.dart';
import '../../repositories/chat_repository.dart';

class ChatScreenController extends ChangeNotifier {
  ChatScreenController({
    required this.role,
    required this.userCode,
    required this.chatProvider,
    required this.onError,
    required this.onScrollToBottom,
    this.initialRoomId,
    ChatRepository? repository,
  }) : _repository = repository ?? ChatRepository.instance;

  final String role;
  final String userCode;
  final ChatProvider chatProvider;
  final void Function(String message) onError;
  final VoidCallback onScrollToBottom;
  final String? initialRoomId;
  final ChatRepository _repository;

  List<ChatRoom> rooms = [];
  String roomId = '';
  String _lastVersion = '';
  String _lastRoomId = '';
  List<ChatMessage> messages = [];
  String editingId = '';
  bool loadingRooms = true;
  bool loadingMessages = false;
  bool messageLoadFailed = false;
  bool sending = false;
  int _request = 0;

  bool get canWrite {
    if (roomId.isEmpty) return false;
    if (roomId == 'news') return AppConstants.isAdmin(role);
    if (role == 'student' &&
        roomId.toLowerCase() != 'd_${userCode.toLowerCase()}') {
      return false;
    }
    return currentRoom?.writable == true;
  }

  Timer? _pollTimer;
  int _idle = 0;
  bool _disposed = false;

  ChatRoom? get currentRoom => rooms.cast<ChatRoom?>().firstWhere(
    (room) => room?.id == roomId,
    orElse: () => null,
  );

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> loadRooms() async {
    if (_disposed) return;
    if (!loadingRooms) {
      loadingRooms = true;
      _notify();
    }
    try {
      final response = await _repository.rooms();
      if (_disposed) return;
      final newsRoom = ChatRoom(
        id: 'news',
        name: '📢 التبليغات',
        kind: 'news',
        writable: AppConstants.isAdmin(role),
      );
      final serverRooms = ((response['rooms'] as List?) ?? [])
          .whereType<Map>()
          .map((row) => ChatRoom.fromJson(Map<String, dynamic>.from(row)))
          .toList();
      rooms = [newsRoom, ...serverRooms];
      if (initialRoomId != null &&
          initialRoomId!.isNotEmpty &&
          rooms.any((room) => room.id == initialRoomId)) {
        roomId = initialRoomId!;
      } else if (chatProvider.newsUnread > 0) {
        roomId = 'news';
      } else if (roomId.isEmpty ||
          !rooms.any((room) => room.id == roomId) ||
          roomId == 'news') {
        roomId = (rooms.length > 1 ? rooms[1] : rooms[0]).id;
      }
      loadingRooms = false;
      loadingMessages = true;
      _notify();
      await loadMessages(scrollBottom: true);
      if (_disposed) return;
      _schedulePoll();
    } catch (error) {
      if (_disposed) return;
      loadingRooms = false;
      _notify();
      onError(error.toString());
    }
  }

  bool _visible = true;
  bool _checking = false;
  int _unseenNewsAt = 0;

  void setVisible(bool visible) {
    if (_disposed || _visible == visible) return;
    _visible = visible;
    // Let an already scheduled timer expire while covered. Its visibility
    // check skips the request. Brief menus keep the original poll deadline.
    if (!visible) return;
    _markLoadedRoomSeen();
    if (_pollTimer?.isActive == true) return;
    if (!loadingRooms && !loadingMessages && roomId.isNotEmpty && !_checking) {
      _idle = 0;
      unawaited(_pollTick());
    }
  }

  void _schedulePoll() {
    if (_disposed || !_visible) return;
    _pollTimer?.cancel();
    const delays = [5, 8, 15, 30, 60];
    _pollTimer = Timer(
      Duration(seconds: delays[_idle.clamp(0, delays.length - 1)]),
      _pollTick,
    );
  }

  Future<void> _pollTick() async {
    if (_disposed || !_visible || _checking) return;
    _checking = true;
    final target = roomId;
    try {
      final badges = chatProvider.refreshBadges(
        role,
        loadingNewsFeed: target == 'news',
      );
      final changed = await loadMessages();
      await badges;
      if (_disposed || target != roomId || !_visible) return;
      _markLoadedRoomSeen();
      _idle = changed ? 0 : _idle + 1;
    } finally {
      _checking = false;
      if (!loadingMessages) _schedulePoll();
    }
  }

  void _markLoadedRoomSeen() {
    if (_visible && roomId == 'news' && _unseenNewsAt > 0) {
      unawaited(chatProvider.markNewsSeen(_unseenNewsAt));
      _unseenNewsAt = 0;
    }
    if (_visible &&
        role != 'student' &&
        roomId.startsWith('d_') &&
        !loadingMessages &&
        !messageLoadFailed &&
        chatProvider.unreadOfRoom(roomId) > 0) {
      unawaited(chatProvider.markRoomSeen(roomId));
    }
  }

  Future<bool> loadMessages({bool scrollBottom = false}) async {
    final targetRoomId = roomId;
    if (_disposed || targetRoomId.isEmpty) return false;
    final request = ++_request;
    try {
      final isNews = roomId == 'news';
      final versionQuery = _lastRoomId == roomId && _lastVersion.isNotEmpty
          ? '&v=${Uri.encodeComponent(_lastVersion)}'
          : '';
      final response = isNews
          ? await _repository.newsFeed(versionQuery)
          : await _repository.roomMessages(targetRoomId, versionQuery);
      if (_disposed || roomId != targetRoomId || request != _request) {
        return false;
      }
      final recovering = loadingMessages || messageLoadFailed;
      loadingMessages = false;
      messageLoadFailed = false;
      if (response['same'] == true) {
        _markLoadedRoomSeen();
        if (recovering) _notify();
        return false;
      }
      _lastRoomId = roomId;
      _lastVersion = (response['v'] ?? '').toString();
      if (isNews) {
        final rawNews = ((response['news'] as List?) ?? [])
            .whereType<Map>()
            .toList()
            .reversed;
        messages = rawNews
            .map(
              (row) => ChatMessage(
                id: (row['id'] ?? '').toString(),
                senderName: (row['by'] ?? '').toString(),
                senderRole: 'admin',
                senderCode: '',
                text: (row['t'] ?? '').toString(),
                at: (row['at'] as num?)?.toInt() ?? 0,
              ),
            )
            .toList();
        final maxAt = messages.fold<int>(
          0,
          (latest, message) => message.at > latest ? message.at : latest,
        );
        _unseenNewsAt = maxAt;
      } else {
        messages = ((response['msgs'] as List?) ?? [])
            .whereType<Map>()
            .map((row) => ChatMessage.fromJson(Map<String, dynamic>.from(row)))
            .toList();
        final selected = currentRoom;
        if (response['w'] is bool && selected != null) {
          selected.writable = response['w'] == true;
        }
      }
      _markLoadedRoomSeen();
      _notify();
      if (scrollBottom) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!_disposed && roomId == targetRoomId) onScrollToBottom();
        });
      }
      return true;
    } catch (error, stack) {
      if (_disposed || roomId != targetRoomId || request != _request) {
        return false;
      }
      AppLog.error('chat_screen', error, stack);
      loadingMessages = false;
      messageLoadFailed = true;
      _notify();
      return false;
    }
  }

  Future<bool> acknowledgeVisible(
    String room,
    List<ChatMessage> visible,
  ) async {
    if (_disposed || room != roomId || room == 'news' || messageLoadFailed) {
      return false;
    }
    final items = [
      for (final m in visible)
        if (m.canAck &&
            m.senderCode.toLowerCase() != userCode.toLowerCase() &&
            messages.contains(m))
          <String, Object>{'id': m.id, 'ed': m.ed ?? 0},
    ];
    if (items.isEmpty || items.length != visible.length) return false;
    try {
      final result = await _repository.markRead(room, items);
      return result['ok'] == true;
    } catch (_) {
      // A transient receipt failure must not interrupt sending or reading.
      // The viewport retries only while this revision is still visible.
      return false;
    }
  }

  Future<void> selectRoom(ChatRoom room) async {
    if (_disposed || sending || roomId == room.id || !rooms.contains(room)) {
      return;
    }
    _pollTimer?.cancel();
    _idle = 0;
    loadingMessages = true;
    messageLoadFailed = false;
    roomId = room.id;
    editingId = '';
    _lastVersion = '';
    messages = [];
    _notify();
    await loadMessages(scrollBottom: true);
    _schedulePoll();
  }

  void cancelEditing() {
    editingId = '';
    _notify();
  }

  Future<bool> sendText(
    String text, {
    String replyTo = '',
    String image = '',
  }) async {
    final trimmed = text.trim();
    final room = roomId;
    final id = editingId;
    if (_disposed || sending || !canWrite) return false;
    if (trimmed.isEmpty &&
        image.isEmpty &&
        (id.isEmpty || !messages.any((m) => m.id == id && m.img.isNotEmpty))) {
      if (id.isNotEmpty) onError('لا يمكن حفظ رسالة فارغة.');
      return false;
    }
    if (room == 'news' && (replyTo.isNotEmpty || image.isNotEmpty)) {
      return false;
    }
    if (replyTo.isNotEmpty && !messages.any((m) => m.id == replyTo)) {
      onError('الرسالة الأصلية غير متاحة. ألغِ الرد وأعد الإرسال.');
      return false;
    }
    sending = true;
    _notify();
    try {
      if (id.isNotEmpty) {
        await _repository.edit({'id': id, 't': trimmed});
        editingId = '';
      } else if (room == 'news') {
        await _repository.addNews({'t': trimmed});
      } else {
        await _repository.send({
          'room': room,
          't': trimmed,
          if (replyTo.isNotEmpty) 'replyTo': replyTo,
          if (image.isNotEmpty) 'img': image,
        });
      }
      if (!_disposed && roomId == room) {
        _lastVersion = '';
        _idle = 0;
        await loadMessages(scrollBottom: id.isEmpty);
        _schedulePoll();
      }
      return true;
    } catch (error) {
      if (!_disposed) onError(error.toString());
      return false;
    } finally {
      sending = false;
      _notify();
    }
  }

  Future<void> deleteNews(ChatMessage message) async {
    try {
      await _repository.removeNews({'id': message.id});
      _lastVersion = '';
      await loadMessages();
    } catch (error) {
      onError(error.toString());
    }
  }

  Future<void> deleteMessage(ChatMessage message) async {
    try {
      await _repository.remove({'id': message.id});
      await refreshMessages();
    } catch (error) {
      onError(error.toString());
    }
  }

  Future<void> react(ChatMessage message, String reaction) async {
    try {
      await _repository.react({'id': message.id, 'k': reaction});
      await refreshMessages();
    } catch (error) {
      onError(error.toString());
    }
  }

  Future<List<Map<String, dynamic>>?> editHistory(String messageId) async {
    try {
      final response = await _repository.history(messageId);
      return ((response['h'] as List?) ?? [])
          .whereType<Map>()
          .map((row) => Map<String, dynamic>.from(row))
          .toList()
        ..add({'t': response['t'], 'at': response['ed'] ?? response['at']});
    } catch (error) {
      onError(error.toString());
      return null;
    }
  }

  Future<bool> clearRoom(String id) async {
    try {
      for (var count = 0; count < 20; count++) {
        final response = await _repository.clear({'room': id});
        if (response['more'] != true) break;
      }
      return true;
    } catch (error) {
      onError(error.toString());
      return false;
    }
  }

  Future<void> refreshMessages({bool scrollBottom = false}) async {
    _lastVersion = '';
    await loadMessages(scrollBottom: scrollBottom);
  }

  void editMessage(ChatMessage message, void Function(String text) setInput) {
    if (_disposed ||
        !canWrite ||
        sending ||
        roomId == 'news' ||
        message.senderCode.toLowerCase() != userCode.toLowerCase()) {
      return;
    }
    editingId = message.id;
    setInput(message.text);
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    _pollTimer?.cancel();
    super.dispose();
  }
}
