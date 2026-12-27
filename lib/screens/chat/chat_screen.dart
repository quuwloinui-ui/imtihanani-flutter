import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/navigation/app_nav.dart';
import '../../core/theme/theme_provider.dart';
import '../../models/chat_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/chat_provider.dart';
import '../../widgets/fullscreen_viewer.dart';
import '../../widgets/status_tag.dart';
import 'chat_screen_controller.dart';
import 'widgets/chat_actions.dart';
import 'widgets/chat_colors.dart';
import 'widgets/chat_screen_view.dart';

class ChatScreen extends StatefulWidget {
  final String? initialRoomId;
  const ChatScreen({super.key, this.initialRoomId});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final ImagePicker _picker = ImagePicker();
  late final ChatScreenController _controller;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().user!;
    _controller = ChatScreenController(
      role: user.role,
      initialRoomId: widget.initialRoomId,
      chatProvider: context.read<ChatProvider>(),
      onError: _showError,
      onScrollToBottom: _scrollToBottom,
    );
    unawaited(_controller.loadRooms());
  }

  @override
  void dispose() {
    _controller.dispose();
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _showError(String message) {
    if (mounted) showAppToast(context, message, isError: true);
  }

  void _scrollToBottom() {
    if (_scrollCtrl.hasClients) {
      _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
    }
  }

  Future<void> _sendText() async {
    final text = _inputCtrl.text;
    final wasEditing = _controller.editingId.isNotEmpty;
    _inputCtrl.clear();
    final sent = await _controller.sendText(text);
    if (!sent && !wasEditing && mounted) _inputCtrl.text = text.trim();
  }

  Future<void> _sendImage() async {
    final roomId = _controller.roomId;
    final file = await _picker.pickImage(source: ImageSource.gallery);
    if (file == null || !mounted) return;
    final caption = _inputCtrl.text.trim();
    showAppToast(context, 'جارٍ إرسال الصورة…');
    final sent =
        await _controller.sendImage(file, roomId: roomId, caption: caption);
    if (sent && mounted) _inputCtrl.clear();
  }

  Future<void> _openRoomPicker() => openChatRoomPicker(
        context: context,
        rooms: _controller.rooms,
        selectedRoomId: _controller.roomId,
        chatProvider: context.read<ChatProvider>(),
        onSelected: (room) {
          _inputCtrl.clear();
          unawaited(_controller.selectRoom(room));
        },
      );

  Future<void> _openMsgActions(ChatMessage message) {
    if (_controller.roomId == 'news') return Future.value();
    final user = context.read<AuthProvider>().user!;
    final roomId = _controller.roomId;
    final room = _controller.currentRoom;
    return openChatMessageActions(
      context: context,
      message: message,
      roomId: roomId,
      userCode: user.code,
      userRole: user.role,
      canWrite: (roomId == 'news' && AppConstants.isAdmin(user.role)) ||
          (roomId != 'news' && (room?.writable ?? true)),
      onReact: (reaction) => _controller.react(message, reaction),
      onEdit: () => _controller.editMessage(message, (text) {
        _inputCtrl.text = text;
      }),
      onHistory: () async {
        final history = await _controller.editHistory(message.id);
        if (mounted && history != null) {
          unawaited(showChatHistory(context: context, history: history));
        }
      },
      onDelete: () async {
        await _controller.deleteMessage(message);
      },
    );
  }

  Future<void> _clearRoom() => clearChatRoom(
        context: context,
        roomId: _controller.roomId,
        clearOperation: () => _controller.clearRoom(_controller.roomId),
        onCleared: () => _controller.refreshMessages(),
      );

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final theme = context.watch<ThemeProvider>().colors(context);
          final user = context.watch<AuthProvider>().user;
    if (user == null) return const SizedBox.shrink();
          final chatProvider = context.watch<ChatProvider>();
          final roomId = _controller.roomId;
          final isNews = roomId == 'news';
          final currentRoom = _controller.currentRoom;
          final writable = (isNews && AppConstants.isAdmin(user.role)) ||
              (!isNews && (currentRoom?.writable ?? true));
          final canClear = user.role != 'student' &&
              !isNews &&
              (roomId != 'staff' || AppConstants.isFullAdmin(user.role));
          if (_controller.loadingRooms) {
            return const Center(child: CircularProgressIndicator());
          }
          return ChatScreenView(
            roomName: currentRoom?.name ?? 'اختر المحادثة',
            roomId: roomId,
            unreadCount: chatProvider.dmUnreadTotal,
            canClear: canClear,
            isNews: isNews,
            writable: writable,
            userCode: user.code,
            userRole: user.role,
            messages: _controller.messages,
            colors: AppThemeColorsAdapter(
              primary: theme.primary,
              surface: theme.surface,
              border: theme.border,
              onPrimary: theme.onPrimary,
              muted: theme.muted,
              text: theme.text,
              background: theme.bg,
              warning: theme.warn,
              error: theme.error,
            ),
            inputController: _inputCtrl,
            scrollController: _scrollCtrl,
            editing: _controller.editingId.isNotEmpty,
            onRoomTap: _openRoomPicker,
            onClear: _clearRoom,
            onMessageTap: _openMsgActions,
            onDeleteNews: _controller.deleteNews,
            onOpenImage: (id) => AppNav.push(
              context,
              FullscreenViewer(items: [
                ViewerPageItem(apiPath: 'cpic?id=${Uri.encodeComponent(id)}')
              ]),
              fullscreenDialog: true,
            ),
            onSend: _sendText,
            onSendImage: _sendImage,
            onCancelEdit: () {
              _inputCtrl.clear();
              _controller.cancelEditing();
            },
          );
        },
      );
}
