import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/app_log.dart';
import '../../core/utils/image_helper.dart';
import '../../models/chat_model.dart';
import '../../providers/chat_provider.dart';
import '../../repositories/chat_repository.dart';

class ChatScreenController extends ChangeNotifier {
  ChatScreenController({
    required this.role,
    required this.chatProvider,
    required this.onError,
    required this.onScrollToBottom,
    this.initialRoomId,
    ChatRepository? repository,
  }) : _repository = repository ?? ChatRepository.instance;

  final String role;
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
  Timer? _pollTimer;
  int _idle = 0;
  bool _disposed = false;

  ChatRoom? get currentRoom => rooms
      .cast<ChatRoom?>()
      .firstWhere((room) => room?.id == roomId, orElse: () => null);

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> loadRooms() async {
    try {
      final response = await _repository.rooms();
      if (_disposed) return;
      final newsRoom = ChatRoom(
        id: 'news',
        name: '📢 التبليغات',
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

  void _schedulePoll() {
    if (_disposed) return;
    _pollTimer?.cancel();
    const delays = [5, 8, 15, 30, 60];
    _pollTimer = Timer(
        Duration(seconds: delays[_idle.clamp(0, delays.length - 1)]),
        _pollTick);
  }

  Future<void> _pollTick() async {
    if (_disposed) return;
    unawaited(chatProvider.refreshBadges(
      role,
      activeRoomId: roomId,
      inChatTab: true,
    ));
    final changed = await loadMessages();
    _idle = changed ? 0 : _idle + 1;
    if (!_disposed) _schedulePoll();
  }

  Future<bool> loadMessages({bool scrollBottom = false}) async {
    final targetRoomId = roomId;
    if (targetRoomId.isEmpty) return false;
    try {
      final isNews = roomId == 'news';
      final versionQuery = _lastRoomId == roomId && _lastVersion.isNotEmpty
          ? '&v=${Uri.encodeComponent(_lastVersion)}'
          : '';
      final response = isNews
          ? await _repository.newsFeed(versionQuery)
          : await _repository.roomMessages(targetRoomId, versionQuery);
      if (_disposed || roomId != targetRoomId || response['same'] == true) return false;
      _lastRoomId = roomId;
      _lastVersion = (response['v'] ?? '').toString();
      if (isNews) {
        final rawNews = ((response['news'] as List?) ?? [])
            .whereType<Map>()
            .toList()
            .reversed;
        messages = rawNews
            .map((row) => ChatMessage(
                  id: (row['id'] ?? '').toString(),
                  senderName: (row['by'] ?? '').toString(),
                  senderRole: 'admin',
                  senderCode: '',
                  text: (row['t'] ?? '').toString(),
                  at: (row['at'] as num?)?.toInt() ?? 0,
                ))
            .toList();
        final maxAt = messages.fold<int>(
            0, (latest, message) => message.at > latest ? message.at : latest);
        unawaited(chatProvider.markNewsSeen(maxAt));
      } else {
        messages = ((response['msgs'] as List?) ?? [])
            .whereType<Map>()
            .map((row) => ChatMessage.fromJson(Map<String, dynamic>.from(row)))
            .toList();
        if (response['w'] is bool && currentRoom != null) {
          currentRoom!.writable = response['w'] == true;
        }
      }
      _notify();
      if (scrollBottom) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!_disposed) onScrollToBottom();
        });
      }
      return true;
    } catch (error, stack) {
      AppLog.error('chat_screen', error, stack);
      return false;
    }
  }

  Future<void> selectRoom(ChatRoom room) async {
    roomId = room.id;
    editingId = '';
    _lastVersion = '';
    messages = [];
    _notify();
    if (room.id.startsWith('d_')) unawaited(chatProvider.markRoomSeen(room.id));
    await loadMessages(scrollBottom: true);
  }

  void cancelEditing() {
    editingId = '';
    _notify();
  }

  Future<bool> sendText(String text) async {
    final trimmed = text.trim();
    if (editingId.isNotEmpty) {
      final id = editingId;
      editingId = '';
      _notify();
      try {
        await _repository.edit({'id': id, 't': trimmed});
        await loadMessages();
        return true;
      } catch (error) {
        onError(error.toString());
        return false;
      }
    }
    if (trimmed.isEmpty) return true;
    try {
      if (roomId == 'news') {
        await _repository.addNews({'t': trimmed});
      } else {
        await _repository.send({'room': roomId, 't': trimmed});
      }
      _lastVersion = '';
      await loadMessages(scrollBottom: true);
      return true;
    } catch (error) {
      onError(error.toString());
      return false;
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

  Future<bool> sendImage(
    XFile file, {
    required String roomId,
    required String caption,
  }) async {
    try {
      final raw = await file.readAsBytes();
      final encoded = await compute(ImageHelper.compressChatImageBase64, raw);
      await _repository.send({'room': roomId, 't': caption, 'img': encoded});
      _lastVersion = '';
      await loadMessages(scrollBottom: true);
      return true;
    } catch (error) {
      onError(error.toString());
      return false;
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
